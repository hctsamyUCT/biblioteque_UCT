-- 007 • F-RES-01 à 04, F-NOT-07, F-STA-04/05, F-ADM-07 et RM-19.
-- Sauvegarder la base avant migration. Les fermetures existantes doivent être
-- validées par un ADMIN actif. Dans la même session, avant cette migration,
-- renseigner app.acteur_id via set_config avec le compte qui les valide.
-- Toute incohérence historique annule la transaction. Aucun arbitrage automatique.
BEGIN;

ALTER TABLE jour_fermeture ADD COLUMN modifie_par uuid REFERENCES utilisateur(id);
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM jour_fermeture) THEN
        IF NOT EXISTS (SELECT 1 FROM utilisateur WHERE id = fn_acteur_courant()
                       AND role = 'ADMIN' AND statut = 'ACTIF') THEN
            RAISE EXCEPTION 'Fermetures existantes. Renseigner app.acteur_id avec l’administrateur qui les valide.';
        END IF;
        UPDATE jour_fermeture SET modifie_par = fn_acteur_courant();
    END IF;
END $$;
ALTER TABLE jour_fermeture ALTER COLUMN modifie_par SET NOT NULL;

ALTER TABLE exemplaire ADD CONSTRAINT uq_exemplaire_notice UNIQUE (id, notice_id);
ALTER TABLE pret ADD CONSTRAINT uq_pret_adherent UNIQUE (id, adherent_id);
ALTER TABLE reservation
    DROP CONSTRAINT reservation_exemplaire_id_fkey,
    DROP CONSTRAINT ck_reservation_expiration,
    ADD CONSTRAINT fk_reservation_copie FOREIGN KEY (exemplaire_id, notice_id)
        REFERENCES exemplaire(id, notice_id),
    ADD CONSTRAINT ck_reservation_affectation CHECK (
        (exemplaire_id IS NULL) = (date_expiration IS NULL)
        AND (statut <> 'EN_ATTENTE' OR exemplaire_id IS NULL)
        AND (statut NOT IN ('PRETE', 'RETIREE', 'EXPIREE') OR exemplaire_id IS NOT NULL)
        AND (date_expiration IS NULL OR date_expiration > date_demande)
    );
ALTER TABLE sanction
    DROP CONSTRAINT sanction_pret_id_fkey,
    ADD CONSTRAINT fk_sanction_emprunteur FOREIGN KEY (pret_id, adherent_id)
        REFERENCES pret(id, adherent_id),
    ADD CONSTRAINT ck_sanction_retard CHECK (type <> 'RETARD' OR pret_id IS NOT NULL);

DO $$
BEGIN
    IF EXISTS (
        SELECT 1 FROM reservation r JOIN exemplaire e ON e.id = r.exemplaire_id
        WHERE r.statut = 'PRETE' AND (e.statut <> 'DISPONIBLE'
            OR EXISTS (SELECT 1 FROM pret WHERE exemplaire_id = e.id AND statut = 'EN_COURS'))
    ) THEN
        RAISE EXCEPTION 'Une réservation prête retient une copie indisponible. Vérifier les attributions.';
    END IF;
END $$;

-- Ne jamais compléter un message à partir du dossier d'un autre lecteur.
DO $$
BEGIN
    IF EXISTS (
        SELECT 1 FROM notification m
        LEFT JOIN pret p ON p.id = m.pret_id
        LEFT JOIN reservation r ON r.id = m.reservation_id
        WHERE p.adherent_id <> m.adherent_id OR r.adherent_id <> m.adherent_id
           OR (m.pret_id IS NOT NULL AND m.reservation_id IS NOT NULL)
    ) THEN
        RAISE EXCEPTION 'Vérifier les anciens destinataires et les messages liés à deux opérations.';
    END IF;
END $$;

-- Préserver le contenu des messages déjà envoyés et compléter la file en attente.
ALTER TABLE notification ADD COLUMN empreinte bytea;
UPDATE notification m
SET empreinte = sha256(uuid_send(p.id)),
    contenu = CASE WHEN m.statut_envoi = 'EN_ATTENTE' THEN
        concat_ws(' ', m.contenu, format('« %s » (échéance du %s).', n.titre,
                                         to_char(p.date_echeance, 'DD/MM/YYYY')))
        ELSE m.contenu END
FROM pret p JOIN exemplaire e ON e.id = p.exemplaire_id JOIN notice n ON n.id = e.notice_id
WHERE m.pret_id = p.id AND m.adherent_id = p.adherent_id;
UPDATE notification m
SET contenu = concat_ws(' ', m.contenu, format('« %s ».', n.titre),
    to_char(r.date_expiration AT TIME ZONE 'Europe/Paris', 'DD/MM/YYYY HH24:MI'))
FROM reservation r JOIN notice n ON n.id = r.notice_id
WHERE m.reservation_id = r.id AND m.adherent_id = r.adherent_id AND m.statut_envoi = 'EN_ATTENTE';
DROP INDEX ux_notification_jour;
ALTER TABLE notification DROP COLUMN pret_id, DROP COLUMN reservation_id,
    ADD CONSTRAINT ck_notification_empreinte CHECK (
        type NOT IN ('ALERTE_J3','ALERTE_J1','RELANCE_J1','RELANCE_J7','RELANCE_J15')
        OR empreinte IS NOT NULL
    );
DROP INDEX ix_reservation_exemplaire_prete;
DROP FUNCTION fn_rafraichir_stat_jour(date);
DROP TABLE stat_jour;

CREATE UNIQUE INDEX IF NOT EXISTS ux_reservation_exemplaire_prete ON reservation (exemplaire_id)
    WHERE statut = 'PRETE' AND exemplaire_id IS NOT NULL;
CREATE UNIQUE INDEX IF NOT EXISTS ux_sanction_retard ON sanction (pret_id) WHERE type = 'RETARD';
CREATE UNIQUE INDEX IF NOT EXISTS ux_notification_jour
    ON notification (empreinte, type, jour_envoi)
    WHERE empreinte IS NOT NULL;
CREATE INDEX IF NOT EXISTS ix_pret_depart ON pret (date_pret);
CREATE INDEX IF NOT EXISTS ix_pret_retour ON pret (date_retour) WHERE statut = 'TERMINE';
CREATE INDEX IF NOT EXISTS ix_reservation_demande ON reservation (date_demande);

CREATE OR REPLACE FUNCTION fn_verifier_eligibilite(p_adherent_id uuid, p_exemplaire_id uuid)
RETURNS void
LANGUAGE plpgsql
AS $$
DECLARE
    v_adherent  adherent%ROWTYPE;
    v_exemplaire exemplaire%ROWTYPE;
    v_quota     integer;
    v_en_cours  integer;
    v_reserve_pour_lui boolean;
BEGIN
    -- 1. Le dossier existe et est actif.
    SELECT * INTO v_adherent FROM adherent WHERE id = p_adherent_id FOR UPDATE;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Adhérent introuvable (%).', p_adherent_id USING ERRCODE = 'P0001';
    END IF;
    IF v_adherent.statut = 'INACTIF' THEN
        RAISE EXCEPTION 'Dossier % désactivé : aucun prêt possible.', v_adherent.numero_carte
            USING ERRCODE = 'P0001';
    END IF;
    IF v_adherent.statut = 'EXPIRE' OR v_adherent.date_validite < current_date THEN
        RAISE EXCEPTION 'Adhésion expirée le % : renouvelez le dossier avant de prêter.',
            to_char(v_adherent.date_validite, 'DD/MM/YYYY') USING ERRCODE = 'P0001';
    END IF;
    IF v_adherent.statut <> 'ACTIF' THEN
        RAISE EXCEPTION 'Dossier % au statut % : prêt refusé.', v_adherent.numero_carte, v_adherent.statut
            USING ERRCODE = 'P0001';
    END IF;

    -- 3. Aucune suspension en cours (2 est couvert par la validité ci-dessus).
    IF fn_suspension_jusqu_au(p_adherent_id) IS NOT NULL THEN
        RAISE EXCEPTION 'Suspension en cours jusqu''au %.', to_char(fn_suspension_jusqu_au(p_adherent_id), 'DD/MM/YYYY')
            USING ERRCODE = 'P0001';
    END IF;

    -- 4. Quota non atteint.
    v_quota    := fn_quota(p_adherent_id);
    v_en_cours := fn_prets_en_cours(p_adherent_id);
    IF v_en_cours >= v_quota THEN
        RAISE EXCEPTION 'Quota atteint : % prêt(s) en cours sur %.', v_en_cours, v_quota
            USING ERRCODE = 'P0001';
    END IF;

    -- 5. Aucun prêt en retard (RM-08, débrayable par paramètre).
    IF fn_param_bool('blocage_si_retard') AND fn_prets_en_retard(p_adherent_id) > 0 THEN
        RAISE EXCEPTION 'Prêt(s) en retard : nouveaux prêts bloqués jusqu''au retour.'
            USING ERRCODE = 'P0001';
    END IF;

    -- 6 et 7. L'exemplaire est prêtable et n'a pas déjà un prêt ouvert.
    PERFORM 1 FROM notice WHERE id = (SELECT notice_id FROM exemplaire WHERE id = p_exemplaire_id) FOR UPDATE;
    SELECT * INTO v_exemplaire FROM exemplaire WHERE id = p_exemplaire_id FOR UPDATE;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Exemplaire introuvable (%).', p_exemplaire_id USING ERRCODE = 'P0001';
    END IF;

    -- Un exemplaire mis de côté pour CE lecteur reste prêtable.
    SELECT EXISTS (
        SELECT 1
        FROM reservation r
        WHERE r.adherent_id = p_adherent_id
          AND r.statut = 'PRETE'
          AND r.notice_id = v_exemplaire.notice_id
          AND r.exemplaire_id = p_exemplaire_id
          AND r.date_expiration > now()
        FOR UPDATE
    ) INTO v_reserve_pour_lui;

    IF v_exemplaire.statut IN ('PERDU', 'RETIRE') THEN
        RAISE EXCEPTION 'Exemplaire % hors fonds (statut %).', v_exemplaire.code_exemplaire, v_exemplaire.statut
            USING ERRCODE = 'P0001';
    END IF;
    IF v_exemplaire.statut = 'A_REMETTRE_EN_ETAT' THEN
        RAISE EXCEPTION 'Exemplaire % à remettre en état : prêt indisponible (RM-18).', v_exemplaire.code_exemplaire
            USING ERRCODE = 'P0001';
    END IF;
    IF EXISTS (SELECT 1 FROM pret p WHERE p.exemplaire_id = p_exemplaire_id AND p.statut = 'EN_COURS') THEN
        RAISE EXCEPTION 'Un prêt est déjà ouvert sur l''exemplaire %.', v_exemplaire.code_exemplaire
            USING ERRCODE = 'P0001';
    END IF;
    IF NOT v_reserve_pour_lui AND EXISTS (
        SELECT 1 FROM reservation WHERE notice_id = v_exemplaire.notice_id
        AND (statut = 'EN_ATTENTE' OR (statut = 'PRETE' AND adherent_id = p_adherent_id))
    ) THEN
        RAISE EXCEPTION 'Servir la file et scanner la copie attribuée avant le prêt.';
    END IF;
    IF v_exemplaire.statut <> 'DISPONIBLE'
       OR (NOT fn_exemplaire_disponible(p_exemplaire_id) AND NOT v_reserve_pour_lui) THEN
        RAISE EXCEPTION 'Exemplaire % non disponible (statut %).', v_exemplaire.code_exemplaire, v_exemplaire.statut
            USING ERRCODE = 'P0001';
    END IF;
END $$;

CREATE OR REPLACE FUNCTION fn_pret_apres_insert()
RETURNS trigger
LANGUAGE plpgsql
AS $$
DECLARE
    v_notice   uuid;
BEGIN
    SELECT notice_id INTO v_notice FROM exemplaire WHERE id = NEW.exemplaire_id;
    UPDATE reservation SET statut = 'RETIREE'
    WHERE statut = 'PRETE' AND adherent_id = NEW.adherent_id
      AND exemplaire_id = NEW.exemplaire_id AND date_expiration > now();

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
        RETURN NULL;                       -- simple prolongation ou bruit
    END IF;

    SELECT notice_id INTO v_notice FROM exemplaire WHERE id = NEW.exemplaire_id;

    IF NEW.statut = 'PERDU' THEN
        UPDATE exemplaire SET statut = 'PERDU' WHERE id = NEW.exemplaire_id;
        INSERT INTO notification (adherent_id, type, contenu)
        SELECT NEW.adherent_id, 'DOCUMENT_PERDU',
               format('L’exemplaire de « %s » a été déclaré perdu.', titre)
        FROM notice WHERE id = v_notice;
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
    v_actives  integer;
BEGIN
    SELECT * INTO v_adherent FROM adherent WHERE id = NEW.adherent_id FOR UPDATE;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Adhérent introuvable.' USING ERRCODE = 'P0002';
    END IF;
    IF v_adherent.statut <> 'ACTIF'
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

    IF NEW.statut <> 'EN_ATTENTE' OR NEW.exemplaire_id IS NOT NULL OR NEW.date_expiration IS NOT NULL THEN
        RAISE EXCEPTION 'Une demande commence en attente, sans copie ni échéance.';
    END IF;
    PERFORM 1 FROM notice WHERE id = NEW.notice_id AND statut = 'ACTIVE' FOR UPDATE;
    IF NOT FOUND OR EXISTS (SELECT 1 FROM exemplaire WHERE notice_id = NEW.notice_id
                            AND fn_exemplaire_disponible(id)) THEN
        RAISE EXCEPTION 'La réservation exige une notice active sans copie libre.';
    END IF;
    NEW.date_demande := coalesce(NEW.date_demande, now());

    RETURN NEW;
END $$;

CREATE OR REPLACE FUNCTION fn_reservation_avant_update()
RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
    IF (NEW.id, NEW.notice_id, NEW.adherent_id, NEW.date_demande)
       IS DISTINCT FROM (OLD.id, OLD.notice_id, OLD.adherent_id, OLD.date_demande)
       OR OLD.statut IN ('RETIREE', 'EXPIREE', 'ANNULEE') THEN
        RAISE EXCEPTION 'Impossible de réécrire la demande ou une réservation clôturée.';
    END IF;
    IF OLD.statut = 'EN_ATTENTE' AND NEW.statut = 'PRETE' THEN
        PERFORM 1 FROM exemplaire WHERE id = NEW.exemplaire_id FOR UPDATE;
        IF NOT fn_exemplaire_disponible(NEW.exemplaire_id) OR NEW.date_expiration <= now()
           OR EXISTS (SELECT 1 FROM reservation WHERE notice_id = OLD.notice_id
                      AND statut = 'EN_ATTENTE' AND (date_demande, id) < (OLD.date_demande, OLD.id)) THEN
            RAISE EXCEPTION 'Attribution impossible. Vérifier la file, la copie et le délai.';
        END IF;
    ELSIF (NEW.exemplaire_id, NEW.date_expiration) IS DISTINCT FROM (OLD.exemplaire_id, OLD.date_expiration)
       OR NOT (NEW.statut = 'ANNULEE'
           OR (OLD.statut = 'PRETE' AND NEW.statut = 'EXPIREE' AND OLD.date_expiration <= now())
           OR (OLD.statut = 'PRETE' AND NEW.statut = 'RETIREE' AND OLD.date_expiration > now()
               AND EXISTS (SELECT 1 FROM pret WHERE exemplaire_id = OLD.exemplaire_id
                           AND adherent_id = OLD.adherent_id AND statut = 'EN_COURS'))) THEN
        RAISE EXCEPTION 'Transition de réservation incompatible avec le prêt ou le délai.';
    END IF;
    RETURN NEW;
END $$;

CREATE OR REPLACE FUNCTION fn_servir_reservations(p_notice_id uuid)
RETURNS integer
LANGUAGE plpgsql
AS $$
DECLARE
    v_res       reservation%ROWTYPE;
    v_ex        uuid;
    v_nb        integer := 0;
    v_delai_h   integer;
BEGIN
    PERFORM 1 FROM notice WHERE id = p_notice_id FOR UPDATE;
    v_delai_h := fn_param_int('reservation_delai_retrait_heures');

    LOOP
        SELECT * INTO v_res
        FROM reservation
        WHERE notice_id = p_notice_id AND statut = 'EN_ATTENTE'
        ORDER BY date_demande, id
        LIMIT 1 FOR UPDATE;
        EXIT WHEN NOT FOUND;

        SELECT e.id INTO v_ex
        FROM exemplaire e
        WHERE e.notice_id = p_notice_id
          AND e.statut = 'DISPONIBLE'
          AND NOT EXISTS (SELECT 1 FROM pret p WHERE p.exemplaire_id = e.id AND p.statut = 'EN_COURS')
          AND NOT EXISTS (SELECT 1 FROM reservation r WHERE r.exemplaire_id = e.id AND r.statut = 'PRETE')
        ORDER BY e.code_exemplaire
        LIMIT 1 FOR UPDATE;
        EXIT WHEN v_ex IS NULL;

        UPDATE reservation
        SET statut = 'PRETE',
            exemplaire_id = v_ex,
            date_expiration = now() + make_interval(hours => v_delai_h)
        WHERE id = v_res.id
        RETURNING * INTO v_res;

        INSERT INTO notification (adherent_id, type, contenu)
        SELECT v_res.adherent_id, 'RESERVATION_DISPONIBLE',
               format('« %s » est disponible au comptoir jusqu’au %s (heure de Paris).',
                      titre, to_char(v_res.date_expiration AT TIME ZONE 'Europe/Paris', 'DD/MM/YYYY à HH24:MI'))
        FROM notice WHERE id = p_notice_id;

        v_nb := v_nb + 1;
    END LOOP;

    RETURN v_nb;
END $$;

CREATE OR REPLACE FUNCTION fn_apres_annulation()
RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
    PERFORM fn_servir_reservations(NEW.notice_id);
    RETURN NULL;
END $$;

CREATE OR REPLACE FUNCTION fn_proteger_copie()
RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
    IF NEW.notice_id <> OLD.notice_id AND EXISTS (SELECT 1 FROM pret WHERE exemplaire_id = OLD.id) THEN
        RAISE EXCEPTION 'Une copie déjà prêtée conserve sa notice.';
    END IF;
    IF NEW.statut <> 'DISPONIBLE' AND (
        EXISTS (SELECT 1 FROM reservation WHERE exemplaire_id = OLD.id AND statut = 'PRETE')
        OR EXISTS (SELECT 1 FROM pret WHERE exemplaire_id = OLD.id AND statut = 'EN_COURS')
    ) THEN
        RAISE EXCEPTION 'Clôturer le prêt ou libérer la réservation avant de changer le statut.';
    END IF;
    RETURN NEW;
END $$;

CREATE OR REPLACE FUNCTION fn_creer_sanction_retard(p_pret_id uuid, p_jours_retard integer)
RETURNS void
LANGUAGE plpgsql
AS $$
DECLARE
    v_pret    pret;
    v_jours   integer;
BEGIN
    IF p_jours_retard IS NULL OR p_jours_retard <= 0 THEN
        RETURN;
    END IF;
    IF EXISTS (SELECT 1 FROM sanction WHERE pret_id = p_pret_id AND type = 'RETARD') THEN
        RETURN;
    END IF;

    SELECT * INTO v_pret FROM pret WHERE id = p_pret_id;
    IF NOT FOUND THEN
        RETURN;
    END IF;

    v_jours := least(
        p_jours_retard * fn_param_int('suspension_jours_par_retard'),
        fn_param_int('suspension_max_jours')
    );

    INSERT INTO sanction (adherent_id, pret_id, type, motif, date_debut, date_fin)
    VALUES (
        v_pret.adherent_id,
        p_pret_id,
        'RETARD',
        format('Retard de %s jour(s) sur le prêt du %s.', p_jours_retard, to_char(v_pret.date_pret, 'DD/MM/YYYY')),
        current_date,
        current_date + v_jours
    );

    INSERT INTO notification (adherent_id, type, contenu)
    SELECT v_pret.adherent_id, 'SANCTION_RETARD',
           format('« %s » a été rendu avec %s jour(s) de retard. Suspension de %s jour(s).',
                  n.titre, p_jours_retard, v_jours)
    FROM exemplaire e JOIN notice n ON n.id = e.notice_id
    WHERE e.id = v_pret.exemplaire_id;
END $$;

CREATE OR REPLACE FUNCTION fn_expirer_reservations()
RETURNS integer
LANGUAGE plpgsql
AS $$
DECLARE
    v_res reservation%ROWTYPE;
    v_nb  integer := 0;
BEGIN
    FOR v_res IN
        SELECT * FROM reservation
        WHERE statut = 'PRETE' AND date_expiration <= now()
        FOR UPDATE
    LOOP
        UPDATE reservation SET statut = 'EXPIREE' WHERE id = v_res.id;

        PERFORM fn_servir_reservations(v_res.notice_id);
        v_nb := v_nb + 1;
    END LOOP;

    RETURN v_nb;
END $$;

CREATE OR REPLACE FUNCTION fn_alertes_echeances(p_jour date DEFAULT current_date)
RETURNS integer
LANGUAGE plpgsql
AS $$
DECLARE
    v_nb integer := 0;
    v_ajout integer;
BEGIN
    WITH cibles AS (
        SELECT p.id, p.adherent_id, p.exemplaire_id, p.date_echeance,
               CASE
                   WHEN p.date_echeance = p_jour + 3 THEN 'ALERTE_J3'::type_notification
                   WHEN p.date_echeance = p_jour + 1 THEN 'ALERTE_J1'::type_notification
               END AS type
        FROM pret p
        WHERE p.statut = 'EN_COURS'
          AND p.date_echeance IN (p_jour + 1, p_jour + 3)
    )
    INSERT INTO notification (adherent_id, empreinte, type, contenu)
    SELECT c.adherent_id, sha256(uuid_send(c.id)), c.type,
           format('« %s » est à rendre le %s. Pensez à le rendre ou à le prolonger.',
                  n.titre, to_char(c.date_echeance, 'DD/MM/YYYY'))
    FROM cibles c
    JOIN exemplaire e ON e.id = c.exemplaire_id
    JOIN notice n ON n.id = e.notice_id
    WHERE c.type IS NOT NULL
    ON CONFLICT DO NOTHING;
    GET DIAGNOSTICS v_ajout = ROW_COUNT;
    v_nb := v_nb + v_ajout;

    WITH cibles AS (
        SELECT p.id, p.adherent_id, p.exemplaire_id, p.date_echeance, (p_jour - p.date_echeance) AS retard,
               CASE
                   WHEN (p_jour - p.date_echeance) = 1  THEN 'RELANCE_J1'::type_notification
                   WHEN (p_jour - p.date_echeance) = 7  THEN 'RELANCE_J7'::type_notification
                   WHEN (p_jour - p.date_echeance) = 15 THEN 'RELANCE_J15'::type_notification
               END AS type
        FROM pret p
        WHERE p.statut = 'EN_COURS'
          AND p.date_echeance < p_jour
    )
    INSERT INTO notification (adherent_id, empreinte, type, contenu)
    SELECT c.adherent_id, sha256(uuid_send(c.id)), c.type,
           format('« %s » est en retard de %s jour(s). Merci de le rapporter.', n.titre, c.retard)
    FROM cibles c
    JOIN exemplaire e ON e.id = c.exemplaire_id
    JOIN notice n ON n.id = e.notice_id
    WHERE c.type IS NOT NULL
    ON CONFLICT DO NOTHING;
    GET DIAGNOSTICS v_ajout = ROW_COUNT;
    v_nb := v_nb + v_ajout;

    RETURN v_nb;
END $$;

CREATE OR REPLACE FUNCTION fn_fermeture_admin()
RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
    NEW.modifie_par := fn_acteur_courant();
    IF NOT EXISTS (SELECT 1 FROM utilisateur WHERE id = NEW.modifie_par
                   AND role = 'ADMIN' AND statut = 'ACTIF') THEN
        RAISE EXCEPTION 'La gestion des fermetures exige un administrateur actif.' USING ERRCODE = '42501';
    END IF;
    RETURN NEW;
END $$;

CREATE OR REPLACE FUNCTION fn_statistiques_periode(p_debut date, p_fin date)
RETURNS TABLE (jour date, nb_prets bigint, cumul_prets bigint, nb_retours bigint,
               nb_reservations bigint, nb_retards bigint, nb_adherents_actifs bigint)
LANGUAGE sql STABLE AS $$
    WITH jours AS (
        SELECT p_debut + i AS j FROM generate_series(0, p_fin - p_debut) AS i
    ), departs AS (
        SELECT date_pret AS j, count(*) AS nb FROM pret
        WHERE date_pret BETWEEN p_debut AND p_fin GROUP BY date_pret
    ), retours AS (
        SELECT date_retour AS j, count(*) AS nb FROM pret
        WHERE statut = 'TERMINE' AND date_retour BETWEEN p_debut AND p_fin GROUP BY date_retour
    ), demandes AS (
        SELECT (date_demande AT TIME ZONE 'Europe/Paris')::date AS j, count(*) AS nb
        FROM reservation
        WHERE date_demande >= (p_debut::timestamp AT TIME ZONE 'Europe/Paris')
          AND date_demande < ((p_fin + 1)::timestamp AT TIME ZONE 'Europe/Paris')
        GROUP BY 1
    )
    SELECT j, coalesce(d.nb, 0), sum(coalesce(d.nb, 0)) OVER (ORDER BY j)::bigint,
           coalesce(r.nb, 0), coalesce(a.nb, 0),
           (SELECT count(*) FROM pret WHERE date_echeance < j AND (date_retour IS NULL OR date_retour > j)),
           (SELECT count(DISTINCT adherent_id) FROM pret
            WHERE date_pret > j - interval '12 months' AND date_pret <= j)
    FROM jours LEFT JOIN departs d USING (j) LEFT JOIN retours r USING (j)
               LEFT JOIN demandes a USING (j)
    ORDER BY j;
$$;

DROP TRIGGER IF EXISTS trg_15_reservation_avant_update ON reservation;
CREATE TRIGGER trg_15_reservation_avant_update
    BEFORE UPDATE ON reservation FOR EACH ROW EXECUTE FUNCTION fn_reservation_avant_update();

DROP TRIGGER IF EXISTS trg_10_fermeture_admin ON jour_fermeture;
CREATE TRIGGER trg_10_fermeture_admin
    BEFORE INSERT OR UPDATE ON jour_fermeture FOR EACH ROW EXECUTE FUNCTION fn_fermeture_admin();

DROP TRIGGER IF EXISTS trg_40_fermeture_audit ON jour_fermeture;
CREATE TRIGGER trg_40_fermeture_audit
    AFTER INSERT OR UPDATE ON jour_fermeture FOR EACH ROW EXECUTE FUNCTION fn_audit_generique();

DROP TRIGGER IF EXISTS trg_30_fermeture_interdire_suppression ON jour_fermeture;
CREATE TRIGGER trg_30_fermeture_interdire_suppression
    BEFORE DELETE ON jour_fermeture FOR EACH ROW EXECUTE FUNCTION fn_interdire_suppression();

DROP TRIGGER IF EXISTS trg_30_reservation_interdire_suppression ON reservation;
CREATE TRIGGER trg_30_reservation_interdire_suppression
    BEFORE DELETE ON reservation FOR EACH ROW EXECUTE FUNCTION fn_interdire_suppression();

DROP TRIGGER IF EXISTS trg_30_apres_annulation ON reservation;
CREATE TRIGGER trg_30_apres_annulation
    AFTER UPDATE ON reservation FOR EACH ROW WHEN (NEW.statut = 'ANNULEE')
    EXECUTE FUNCTION fn_apres_annulation();

DROP TRIGGER IF EXISTS trg_15_proteger_copie ON exemplaire;
CREATE TRIGGER trg_15_proteger_copie
    BEFORE UPDATE OF statut, notice_id ON exemplaire FOR EACH ROW EXECUTE FUNCTION fn_proteger_copie();

COMMIT;
