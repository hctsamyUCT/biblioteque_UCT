-- Depuis la version 007. Les dossiers existants restent sans consentement.
BEGIN;

ALTER TABLE adherent ADD COLUMN personnalisation_le timestamptz;

-- F-LEC-09. Un cœur porte sur la notice, indépendamment de la circulation.
CREATE TABLE IF NOT EXISTS favori (
    adherent_id uuid NOT NULL REFERENCES adherent(id),
    notice_id   uuid NOT NULL REFERENCES notice(id),
    ajoute_le   timestamptz NOT NULL DEFAULT now(),
    retire_le   timestamptz,
    PRIMARY KEY (adherent_id, notice_id),
    CONSTRAINT ck_favori_dates CHECK (retire_le IS NULL OR retire_le >= ajoute_le)
);
CREATE INDEX IF NOT EXISTS ix_favori_liste ON favori (adherent_id, ajoute_le DESC, notice_id)
    WHERE retire_le IS NULL;
CREATE INDEX IF NOT EXISTS ix_favori_notice ON favori (notice_id);

CREATE OR REPLACE FUNCTION fn_top_notices(
    p_debut date DEFAULT current_date - 30,
    p_fin   date DEFAULT current_date,
    p_limite integer DEFAULT 10
)
RETURNS TABLE (notice_id uuid, titre varchar, nb_prets bigint)
LANGUAGE sql STABLE
AS $$
    SELECT n.id, n.titre, count(p.id)
    FROM notice n
    JOIN exemplaire e ON e.notice_id = n.id
    JOIN pret p       ON p.exemplaire_id = e.id
    WHERE p.date_pret BETWEEN p_debut AND p_fin
    GROUP BY n.id, n.titre
    ORDER BY count(p.id) DESC, n.titre, n.id
    LIMIT p_limite;
$$;

-- 13. Espace lecteur. L'API établit app.acteur_id depuis la session authentifiée
-- dans la transaction. Aucune fonction du carnet ne reçoit d'identifiant de lecteur.
CREATE OR REPLACE FUNCTION fn_mon_dossier()
RETURNS uuid LANGUAGE plpgsql STABLE AS $$
DECLARE
    dossier uuid;
BEGIN
    SELECT a.id INTO dossier
    FROM utilisateur u JOIN adherent a ON a.utilisateur_id = u.id
    WHERE u.id = fn_acteur_courant() AND u.role = 'LECTEUR' AND u.statut = 'ACTIF'
      AND a.statut <> 'INACTIF';
    IF dossier IS NULL THEN
        RAISE EXCEPTION 'Accès au carnet refusé.' USING ERRCODE = '42501';
    END IF;
    RETURN dossier;
END $$;

-- Le rôle de connexion de l'API doit être non propriétaire et sans BYPASSRLS.
ALTER TABLE favori ENABLE ROW LEVEL SECURITY;
ALTER TABLE favori FORCE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS favori_personnel ON favori;
CREATE POLICY favori_personnel ON favori
    USING (adherent_id = (SELECT fn_mon_dossier()))
    WITH CHECK (adherent_id = (SELECT fn_mon_dossier()));

DROP TRIGGER IF EXISTS trg_30_favori_interdire_suppression ON favori;
CREATE TRIGGER trg_30_favori_interdire_suppression
    BEFORE DELETE ON favori FOR EACH ROW EXECUTE FUNCTION fn_interdire_suppression();

-- L'état demandé rend les doubles clics et les nouvelles tentatives idempotents.
CREATE OR REPLACE FUNCTION fn_definir_favori(p_notice_id uuid, p_actif boolean)
RETURNS boolean LANGUAGE plpgsql AS $$
DECLARE
    dossier uuid := fn_mon_dossier();
BEGIN
    IF p_actif IS NULL OR p_notice_id IS NULL THEN
        RAISE EXCEPTION 'Notice et état du cœur obligatoires.' USING ERRCODE = '22023';
    END IF;
    IF p_actif THEN
        PERFORM 1 FROM notice WHERE id = p_notice_id AND statut = 'ACTIVE' FOR SHARE;
        IF NOT FOUND THEN
            RAISE EXCEPTION 'Notice indisponible.' USING ERRCODE = 'P0002';
        END IF;
        INSERT INTO favori (adherent_id, notice_id, ajoute_le)
        VALUES (dossier, p_notice_id, clock_timestamp())
        ON CONFLICT (adherent_id, notice_id) DO UPDATE
            SET retire_le = NULL, ajoute_le = clock_timestamp()
            WHERE favori.retire_le IS NOT NULL;
    ELSE
        UPDATE favori SET retire_le = clock_timestamp()
        WHERE adherent_id = dossier AND notice_id = p_notice_id AND retire_le IS NULL;
    END IF;
    RETURN p_actif;
END $$;

CREATE OR REPLACE FUNCTION fn_mes_favoris(p_limite integer DEFAULT 20, p_decalage integer DEFAULT 0)
RETURNS TABLE (notice_id uuid, titre varchar, couverture_url varchar, ajoute_le timestamptz,
               archivee boolean, nb_disponibles bigint)
LANGUAGE plpgsql STABLE AS $$
DECLARE
    dossier uuid := fn_mon_dossier();
BEGIN
    RETURN QUERY
    SELECT n.id, n.titre, n.couverture_url, f.ajoute_le, n.statut = 'ARCHIVE',
           CASE WHEN n.statut = 'ACTIVE' THEN v.nb_disponibles ELSE 0 END
    FROM favori f JOIN notice n ON n.id = f.notice_id
    JOIN vue_notice_disponibilite v ON v.id = n.id
    WHERE f.adherent_id = dossier AND f.retire_le IS NULL
    ORDER BY f.ajoute_le DESC, f.notice_id
    LIMIT greatest(0, p_limite) OFFSET greatest(0, p_decalage);
END $$;

-- NF-RGPD-04. Consentement distinct du cœur et de tout envoi par e-mail.
CREATE OR REPLACE FUNCTION fn_personnaliser_carnet(p_accord boolean)
RETURNS void LANGUAGE plpgsql AS $$
DECLARE
    dossier uuid := fn_mon_dossier();
BEGIN
    IF p_accord IS NULL THEN
        RAISE EXCEPTION 'Choix obligatoire.' USING ERRCODE = '22023';
    END IF;
    UPDATE adherent SET personnalisation_le = CASE WHEN p_accord THEN now() END
    WHERE id = dossier AND (personnalisation_le IS NOT NULL) <> p_accord;
END $$;

-- F-STA-02. Mois civil du jour fourni, toutes copies confondues.
CREATE OR REPLACE FUNCTION fn_top_mensuel(p_mois date DEFAULT current_date)
RETURNS TABLE (notice_id uuid, titre varchar, nb_prets bigint)
LANGUAGE sql STABLE STRICT AS $$
    SELECT t.* FROM fn_top_notices(
        date_trunc('month', p_mois::timestamp)::date,
        (date_trunc('month', p_mois::timestamp) + interval '1 month')::date - 1, 10
    ) t ORDER BY t.nb_prets DESC, t.titre, t.notice_id;
$$;

-- F-LEC-08 et F-INN-10. Chaque titre source compte une fois, même si le
-- lecteur l'a aimé, réservé puis emprunté. Un auteur ou genre commun suffit.
CREATE OR REPLACE FUNCTION fn_recommandations_lecteur(
    p_limite integer DEFAULT 10, p_decalage integer DEFAULT 0
)
RETURNS TABLE (notice_id uuid, titre varchar, couverture_url varchar,
               motif text, nb_disponibles bigint)
LANGUAGE plpgsql STABLE AS $$
DECLARE
    dossier uuid := fn_mon_dossier();
BEGIN
    IF NOT EXISTS (SELECT 1 FROM adherent WHERE id = dossier AND personnalisation_le IS NOT NULL) THEN
        RETURN;
    END IF;
    RETURN QUERY
    WITH sources AS (
        SELECT f.notice_id AS id FROM favori f
        WHERE f.adherent_id = dossier AND f.retire_le IS NULL
        UNION
        SELECT e.notice_id FROM pret p JOIN exemplaire e ON e.id = p.exemplaire_id
        WHERE p.adherent_id = dossier
        UNION
        SELECT r.notice_id FROM reservation r
        WHERE r.adherent_id = dossier AND r.statut <> 'ANNULEE'
    ), rapprochements AS (
        SELECT s.id AS origine, b.notice_id AS cible, true AS auteur_commun
        FROM sources s JOIN notice_auteur a ON a.notice_id = s.id
        JOIN notice_auteur b ON b.auteur_id = a.auteur_id
        UNION ALL
        SELECT s.id, b.notice_id, false
        FROM sources s JOIN notice_genre g ON g.notice_id = s.id
        JOIN notice_genre b ON b.genre_id = g.genre_id
    ), scores AS (
        SELECT r.cible, count(DISTINCT r.origine) AS affinite,
               bool_or(r.auteur_commun) AS auteur, bool_or(NOT r.auteur_commun) AS genre
        FROM rapprochements r
        WHERE NOT EXISTS (SELECT 1 FROM sources s WHERE s.id = r.cible)
        GROUP BY r.cible
    )
    SELECT n.id, n.titre, n.couverture_url,
           CASE WHEN s.auteur AND s.genre THEN 'Auteur et genre en commun'
                WHEN s.auteur THEN 'Auteur en commun' ELSE 'Genre en commun' END,
           v.nb_disponibles
    FROM scores s JOIN notice n ON n.id = s.cible
    JOIN vue_notice_disponibilite v ON v.id = n.id
    WHERE n.statut = 'ACTIVE' AND v.nb_exemplaires > 0
    ORDER BY s.affinite DESC, (s.auteur AND s.genre) DESC,
             (v.nb_disponibles > 0) DESC, n.titre, n.id
    LIMIT greatest(0, p_limite) OFFSET greatest(0, p_decalage);
END $$;

COMMIT;
