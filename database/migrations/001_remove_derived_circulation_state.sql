BEGIN;

DROP VIEW IF EXISTS vue_file_attente;
DROP VIEW IF EXISTS vue_notice_disponibilite;
DROP VIEW IF EXISTS vue_exemplaire;
DROP VIEW IF EXISTS vue_kpi;

DROP TRIGGER IF EXISTS trg_30_reservation_apres_update ON reservation;
DROP FUNCTION IF EXISTS fn_reservation_apres_update();
DROP FUNCTION IF EXISTS fn_renumeroter_file(uuid);

ALTER TABLE reservation DROP CONSTRAINT IF EXISTS ck_reservation_rang;
DROP INDEX IF EXISTS ix_reservation_file;
ALTER TABLE reservation DROP COLUMN IF EXISTS rang;

CREATE INDEX ix_reservation_file ON reservation (notice_id, date_demande, id)
    WHERE statut IN ('EN_ATTENTE', 'PRETE');
CREATE INDEX ix_reservation_exemplaire_prete ON reservation (exemplaire_id)
    WHERE statut = 'PRETE' AND exemplaire_id IS NOT NULL;
CREATE INDEX ix_notice_recherche ON notice USING GIN (recherche);

ALTER TABLE exemplaire ALTER COLUMN statut DROP DEFAULT;
ALTER TYPE statut_exemplaire RENAME TO statut_exemplaire_ancienne;
CREATE TYPE statut_exemplaire AS ENUM (
    'DISPONIBLE', 'EN_REPARATION', 'EN_TRANSFERT', 'PERDU', 'RETIRE'
);
ALTER TABLE exemplaire
    ALTER COLUMN statut TYPE statut_exemplaire
    USING (
        CASE
            WHEN statut::text IN ('EMPRUNTE', 'RESERVE') THEN 'DISPONIBLE'
            ELSE statut::text
        END
    )::statut_exemplaire;
ALTER TABLE exemplaire ALTER COLUMN statut SET DEFAULT 'DISPONIBLE';
DROP TYPE statut_exemplaire_ancienne;

COMMENT ON COLUMN exemplaire.statut IS 'État physique uniquement. Les prêts et réservations affectées sont lus dans leurs propres tables pour calculer la disponibilité.';
COMMENT ON TABLE reservation IS 'File FIFO par notice, ordonnée par date_demande puis id. Le rang affiché est calculé dans vue_file_attente.';

CREATE OR REPLACE FUNCTION fn_exemplaire_disponible(p_exemplaire_id uuid)
RETURNS boolean
LANGUAGE sql STABLE
AS $$
    SELECT EXISTS (
        SELECT 1
        FROM exemplaire e
        WHERE e.id = p_exemplaire_id
          AND e.statut = 'DISPONIBLE'
          AND NOT EXISTS (
              SELECT 1 FROM pret p
              WHERE p.exemplaire_id = e.id AND p.statut = 'EN_COURS'
          )
          AND NOT EXISTS (
              SELECT 1 FROM reservation r
              WHERE r.exemplaire_id = e.id AND r.statut = 'PRETE'
          )
    );
$$;

CREATE OR REPLACE FUNCTION fn_pret_apres_insert()
RETURNS trigger
LANGUAGE plpgsql
AS $$
DECLARE
    v_notice uuid;
    v_res    reservation%ROWTYPE;
BEGIN
    SELECT notice_id INTO v_notice FROM exemplaire WHERE id = NEW.exemplaire_id;

    SELECT * INTO v_res
    FROM reservation
    WHERE notice_id = v_notice
      AND adherent_id = NEW.adherent_id
      AND statut IN ('EN_ATTENTE', 'PRETE')
    ORDER BY date_demande, id
    LIMIT 1;

    IF FOUND THEN
        UPDATE reservation SET statut = 'RETIREE' WHERE id = v_res.id;
    END IF;

    PERFORM fn_servir_reservations(v_notice);
    RETURN NULL;
END $$;

CREATE OR REPLACE FUNCTION fn_pret_apres_update()
RETURNS trigger
LANGUAGE plpgsql
AS $$
DECLARE
    v_notice uuid;
    v_retard integer;
BEGIN
    IF OLD.statut <> 'EN_COURS' OR NEW.statut = 'EN_COURS' THEN
        RETURN NULL;
    END IF;

    SELECT notice_id INTO v_notice FROM exemplaire WHERE id = NEW.exemplaire_id;

    IF NEW.statut = 'PERDU' THEN
        UPDATE exemplaire SET statut = 'PERDU' WHERE id = NEW.exemplaire_id;
        INSERT INTO notification (adherent_id, pret_id, type, contenu)
        VALUES (NEW.adherent_id, NEW.id, 'DOCUMENT_PERDU',
                'Exemplaire déclaré perdu. Le fonds est mis à jour, l''historique conservé.');
        RETURN NULL;
    END IF;

    v_retard := NEW.date_retour - NEW.date_echeance;
    IF v_retard > 0 THEN
        PERFORM fn_creer_sanction_retard(NEW.id, v_retard);
    END IF;

    PERFORM fn_servir_reservations(v_notice);
    RETURN NULL;
END $$;

CREATE OR REPLACE FUNCTION fn_reservation_avant_insert()
RETURNS trigger
LANGUAGE plpgsql
AS $$
DECLARE
    v_adherent adherent%ROWTYPE;
    v_actives integer;
BEGIN
    SELECT * INTO v_adherent FROM adherent WHERE id = NEW.adherent_id;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Adhérent introuvable.' USING ERRCODE = 'P0002';
    END IF;
    IF v_adherent.statut = 'INACTIF' OR v_adherent.statut = 'EXPIRE'
       OR v_adherent.date_validite < current_date THEN
        RAISE EXCEPTION 'Dossier non valide : réservation refusée.' USING ERRCODE = 'P0001';
    END IF;
    IF fn_suspension_jusqu_au(NEW.adherent_id) IS NOT NULL THEN
        RAISE EXCEPTION 'Suspension en cours jusqu''au % : réservation refusée.',
            to_char(fn_suspension_jusqu_au(NEW.adherent_id), 'DD/MM/YYYY') USING ERRCODE = 'P0001';
    END IF;

    v_actives := fn_reservations_actives(NEW.adherent_id);
    IF v_actives >= fn_param_int('reservations_max') THEN
        RAISE EXCEPTION 'Maximum % réservations simultanées (RM-10).', fn_param_int('reservations_max')
            USING ERRCODE = 'P0001';
    END IF;

    IF EXISTS (
        SELECT 1 FROM pret p
        JOIN exemplaire e ON e.id = p.exemplaire_id
        WHERE p.adherent_id = NEW.adherent_id
          AND p.statut = 'EN_COURS'
          AND e.notice_id = NEW.notice_id
    ) THEN
        RAISE EXCEPTION 'Ce lecteur a déjà un exemplaire de ce titre en prêt.' USING ERRCODE = 'P0001';
    END IF;

    NEW.statut := 'EN_ATTENTE';
    NEW.date_demande := coalesce(NEW.date_demande, now());
    RETURN NEW;
END $$;

CREATE OR REPLACE FUNCTION fn_servir_reservations(p_notice_id uuid)
RETURNS integer
LANGUAGE plpgsql
AS $$
DECLARE
    v_res reservation%ROWTYPE;
    v_ex uuid;
    v_nb integer := 0;
    v_delai_h integer;
BEGIN
    v_delai_h := fn_param_int('reservation_delai_retrait_heures');

    LOOP
        SELECT * INTO v_res
        FROM reservation
        WHERE notice_id = p_notice_id AND statut = 'EN_ATTENTE'
        ORDER BY date_demande, id
        LIMIT 1;
        EXIT WHEN NOT FOUND;

        SELECT e.id INTO v_ex
        FROM exemplaire e
        WHERE e.notice_id = p_notice_id
          AND e.statut = 'DISPONIBLE'
          AND NOT EXISTS (
              SELECT 1 FROM pret p
              WHERE p.exemplaire_id = e.id AND p.statut = 'EN_COURS'
          )
          AND NOT EXISTS (
              SELECT 1 FROM reservation r
              WHERE r.exemplaire_id = e.id AND r.statut = 'PRETE'
          )
        ORDER BY e.code_barre
        LIMIT 1;
        EXIT WHEN v_ex IS NULL;

        UPDATE reservation
        SET statut = 'PRETE',
            exemplaire_id = v_ex,
            date_expiration = now() + make_interval(hours => v_delai_h)
        WHERE id = v_res.id;

        INSERT INTO notification (adherent_id, reservation_id, type, contenu)
        VALUES (v_res.adherent_id, v_res.id, 'RESERVATION_DISPONIBLE',
                format('Votre réservation est disponible au comptoir sous %s heures.', v_delai_h));

        v_nb := v_nb + 1;
    END LOOP;

    RETURN v_nb;
END $$;

CREATE OR REPLACE FUNCTION fn_expirer_reservations()
RETURNS integer
LANGUAGE plpgsql
AS $$
DECLARE
    v_res reservation%ROWTYPE;
    v_nb integer := 0;
BEGIN
    FOR v_res IN
        SELECT * FROM reservation
        WHERE statut = 'PRETE' AND date_expiration < now()
        FOR UPDATE
    LOOP
        UPDATE reservation SET statut = 'EXPIREE' WHERE id = v_res.id;
        PERFORM fn_servir_reservations(v_res.notice_id);
        v_nb := v_nb + 1;
    END LOOP;

    RETURN v_nb;
END $$;

CREATE VIEW vue_exemplaire AS
SELECT e.id,
       e.code_barre,
       e.notice_id,
       e.statut,
       e.etat,
       e.localisation,
       e.date_acquisition,
       e.prix,
       fn_exemplaire_disponible(e.id) AS disponible,
       (SELECT count(*) FROM pret p
        WHERE p.exemplaire_id = e.id AND p.statut = 'EN_COURS') AS nb_prets_en_cours,
       (SELECT count(*) FROM pret p WHERE p.exemplaire_id = e.id) AS nb_prets_historiques,
       e.cree_le,
       e.modifie_le
FROM exemplaire e;

COMMENT ON VIEW vue_exemplaire IS 'Disponibilité calculée, jamais stockée. C''est la seule vérité pour « puis-je prêter cet objet ?».';

CREATE VIEW vue_notice_disponibilite AS
SELECT n.id,
       n.titre,
       n.isbn,
       n.cote,
       n.statut,
       count(e.id) FILTER (WHERE e.statut NOT IN ('PERDU', 'RETIRE')) AS nb_exemplaires,
       count(e.id) FILTER (WHERE fn_exemplaire_disponible(e.id)) AS nb_disponibles,
       count(e.id) FILTER (WHERE EXISTS (
           SELECT 1 FROM pret p
           WHERE p.exemplaire_id = e.id AND p.statut = 'EN_COURS'
       )) AS nb_empruntes,
       count(e.id) FILTER (WHERE EXISTS (
           SELECT 1 FROM reservation r
           WHERE r.exemplaire_id = e.id AND r.statut = 'PRETE'
       )) AS nb_reserves,
       (SELECT count(*) FROM reservation r
        WHERE r.notice_id = n.id AND r.statut IN ('EN_ATTENTE', 'PRETE')) AS nb_reservations
FROM notice n
LEFT JOIN exemplaire e ON e.notice_id = n.id
GROUP BY n.id;

CREATE VIEW vue_file_attente AS
WITH file_active AS (
    SELECT id,
           row_number() OVER (PARTITION BY notice_id ORDER BY date_demande, id) AS rang
    FROM reservation
    WHERE statut IN ('EN_ATTENTE', 'PRETE')
)
SELECT r.id,
       r.notice_id,
       n.titre,
       r.adherent_id,
       a.numero_carte,
       a.nom,
       a.prenom,
       f.rang,
       r.statut,
       r.date_demande,
       r.date_expiration,
       r.exemplaire_id,
       e.code_barre,
       CASE WHEN r.statut = 'PRETE'
            THEN greatest(0, extract(epoch FROM (r.date_expiration - now())) / 3600)::integer
            ELSE NULL END AS heures_restantes
FROM reservation r
LEFT JOIN file_active f ON f.id = r.id
JOIN notice n ON n.id = r.notice_id
JOIN adherent a ON a.id = r.adherent_id
LEFT JOIN exemplaire e ON e.id = r.exemplaire_id;

CREATE VIEW vue_kpi AS
SELECT
    (SELECT count(*) FROM notice WHERE statut = 'ACTIVE') AS notices_actives,
    (SELECT count(*) FROM exemplaire WHERE statut NOT IN ('PERDU', 'RETIRE')) AS exemplaires_fonds,
    (SELECT count(*) FROM adherent WHERE statut = 'ACTIF') AS adherents_actifs,
    (SELECT count(*) FROM pret WHERE statut = 'EN_COURS') AS prets_en_cours,
    (SELECT count(*) FROM pret WHERE statut = 'EN_COURS' AND date_echeance < current_date) AS prets_en_retard,
    (SELECT count(*) FROM reservation WHERE statut IN ('EN_ATTENTE', 'PRETE')) AS reservations_actives;

COMMIT;
