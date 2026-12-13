-- RM-17 et RM-18. Mise à niveau d’une base au schéma 001.
BEGIN;

ALTER TYPE statut_exemplaire RENAME VALUE 'EN_REPARATION' TO 'A_REMETTRE_EN_ETAT';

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
    SELECT * INTO v_adherent FROM adherent WHERE id = p_adherent_id;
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
    SELECT * INTO v_exemplaire FROM exemplaire WHERE id = p_exemplaire_id;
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
          AND (r.exemplaire_id IS NULL OR r.exemplaire_id = p_exemplaire_id)
    ) INTO v_reserve_pour_lui;

    IF v_exemplaire.statut IN ('PERDU', 'RETIRE') THEN
        RAISE EXCEPTION 'Exemplaire % hors fonds (statut %).', v_exemplaire.code_barre, v_exemplaire.statut
            USING ERRCODE = 'P0001';
    END IF;
    IF v_exemplaire.statut = 'A_REMETTRE_EN_ETAT' THEN
        RAISE EXCEPTION 'Exemplaire % à remettre en état : prêt indisponible (RM-18).', v_exemplaire.code_barre
            USING ERRCODE = 'P0001';
    END IF;
    IF EXISTS (SELECT 1 FROM pret p WHERE p.exemplaire_id = p_exemplaire_id AND p.statut = 'EN_COURS') THEN
        RAISE EXCEPTION 'Un prêt est déjà ouvert sur l''exemplaire %.', v_exemplaire.code_barre
            USING ERRCODE = 'P0001';
    END IF;
    IF NOT fn_exemplaire_disponible(p_exemplaire_id) AND NOT v_reserve_pour_lui THEN
        RAISE EXCEPTION 'Exemplaire % non disponible (statut %).', v_exemplaire.code_barre, v_exemplaire.statut
            USING ERRCODE = 'P0001';
    END IF;
END $$;

CREATE OR REPLACE FUNCTION fn_synchroniser_statuts_adherents()
RETURNS integer
LANGUAGE plpgsql
AS $$
DECLARE
    v_nb integer;
BEGIN
    WITH cible AS (
        SELECT a.id,
               CASE
                   WHEN EXISTS (
                       SELECT 1 FROM sanction s
                       WHERE s.adherent_id = a.id
                         AND current_date BETWEEN s.date_debut AND s.date_fin
                   ) THEN 'SUSPENDU'::statut_adherent
                   WHEN a.date_validite < current_date THEN 'EXPIRE'::statut_adherent
                   ELSE 'ACTIF'::statut_adherent
               END AS nouveau
        FROM adherent a
        WHERE a.statut <> 'INACTIF'
    )
    UPDATE adherent a
    SET statut = c.nouveau
    FROM cible c
    WHERE a.id = c.id AND a.statut <> c.nouveau;

    GET DIAGNOSTICS v_nb = ROW_COUNT;
    RETURN v_nb;
END $$;

DROP FUNCTION IF EXISTS fn_anonymiser_adherents(date);

-- Les dossiers déjà anonymisés restent fermés. Une identité déjà remplacée
-- ne peut pas être récupérée par cette migration.
UPDATE adherent
SET statut = 'INACTIF'
WHERE anonymise_le IS NOT NULL AND statut <> 'INACTIF';

ALTER TABLE adherent DROP COLUMN anonymise_le;

-- Il s’agit d’un réglage technique devenu inutilisé.
DELETE FROM parametre WHERE cle = 'conservation_pret_annees';

COMMIT;
