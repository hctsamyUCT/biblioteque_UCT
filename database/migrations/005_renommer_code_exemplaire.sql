-- F-CAT-03, F-CIR-01 et F-CIR-04 : nommer la valeur conservée dans la base.
BEGIN;

ALTER TABLE exemplaire RENAME COLUMN code_barre TO code_exemplaire;
ALTER TABLE exemplaire RENAME CONSTRAINT exemplaire_code_barre_key TO exemplaire_code_exemplaire_key;

ALTER VIEW vue_exemplaire RENAME COLUMN code_barre TO code_exemplaire;
ALTER VIEW vue_pret RENAME COLUMN code_barre TO code_exemplaire;
ALTER VIEW vue_retard RENAME COLUMN code_barre TO code_exemplaire;
ALTER VIEW vue_file_attente RENAME COLUMN code_barre TO code_exemplaire;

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
    IF NOT fn_exemplaire_disponible(p_exemplaire_id) AND NOT v_reserve_pour_lui THEN
        RAISE EXCEPTION 'Exemplaire % non disponible (statut %).', v_exemplaire.code_exemplaire, v_exemplaire.statut
            USING ERRCODE = 'P0001';
    END IF;
END $$;

-- PostgreSQL impose de recréer la fonction pour renommer un argument.
DROP FUNCTION fn_enregistrer_retour(varchar, uuid, date);

CREATE OR REPLACE FUNCTION fn_enregistrer_retour(
    p_code_exemplaire varchar,
    p_acteur_id       uuid DEFAULT NULL,
    p_date_retour date DEFAULT current_date
)
RETURNS pret
LANGUAGE plpgsql
AS $$
DECLARE
    v_pret pret;
BEGIN
    SELECT p.* INTO v_pret
    FROM pret p
    JOIN exemplaire e ON e.id = p.exemplaire_id
    WHERE e.code_exemplaire = p_code_exemplaire
      AND p.statut = 'EN_COURS'
    FOR UPDATE OF p;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Aucun prêt en cours pour l''exemplaire %.', p_code_exemplaire USING ERRCODE = 'P0001';
    END IF;

    IF p_acteur_id IS NOT NULL THEN
        PERFORM set_config('app.acteur_id', p_acteur_id::text, true);
    END IF;

    UPDATE pret
    SET date_retour = p_date_retour,
        statut = 'TERMINE'
    WHERE id = v_pret.id
    RETURNING * INTO v_pret;

    RETURN v_pret;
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
          AND NOT EXISTS (SELECT 1 FROM pret p WHERE p.exemplaire_id = e.id AND p.statut = 'EN_COURS')
          AND NOT EXISTS (SELECT 1 FROM reservation r WHERE r.exemplaire_id = e.id AND r.statut = 'PRETE')
        ORDER BY e.code_exemplaire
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

COMMIT;
