-- =============================================================================
--  Bibliothèque UCT — script d'initialisation PostgreSQL
--  Projet BUT 2 SD — IUT d'Aurillac
--  Référence : CAHIER_DES_CHARGES.md §12 (dictionnaire de données) et MCD.md
--
--  Exécution :
--      createdb bibliotheque_uct
--      psql -v ON_ERROR_STOP=1 -d bibliotheque_uct -f database/schema.sql
--
--  Cible : PostgreSQL 14 et suivants (testé sur PostgreSQL 17 / PGlite).
--
--  PRINCIPE CENTRAL
--  ----------------
--  Aucune disponibilité n'est stockée. Il n'existe ni `notice.nombre_disponible`
--  ni `exemplaire.disponible`. La disponibilité est toujours CALCULÉE à partir
--  des prêts ouverts et réservations affectées (voir fn_exemplaire_disponible
--  et vue_notice_disponibilite). `exemplaire.statut` décrit l'état PHYSIQUE
--  de l'objet (en rayon, à remettre en état, perdu…), jamais un compteur. C'est ce qui rend le modèle
--  impossible à désynchroniser, contrairement à `Quantidade_Disponivel` dans
--  library-manager-app/backend/database/init.sql.
--
--  Aucun DELETE sur les entités historiques : archiver, jamais supprimer.
-- =============================================================================

BEGIN;

-- =============================================================================
--  1. TYPES ÉNUMÉRÉS
--     Un ENUM plutôt qu'une table de référence : les valeurs sont fermées,
--     validées par le moteur et lisibles dans le schéma. Chaque bloc est
--     idempotent pour permettre de rejouer le script.
-- =============================================================================

DO $$ BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_type WHERE typname = 'type_adherent') THEN
        CREATE TYPE type_adherent AS ENUM ('ETUDIANT', 'ENSEIGNANT', 'EXTERNE');
    END IF;
END $$;

DO $$ BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_type WHERE typname = 'statut_adherent') THEN
        CREATE TYPE statut_adherent AS ENUM ('ACTIF', 'SUSPENDU', 'INACTIF', 'EXPIRE');
    END IF;
END $$;

DO $$ BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_type WHERE typname = 'role_utilisateur') THEN
        CREATE TYPE role_utilisateur AS ENUM ('LECTEUR', 'BIBLIOTHECAIRE', 'ADMIN');
    END IF;
END $$;

DO $$ BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_type WHERE typname = 'statut_utilisateur') THEN
        CREATE TYPE statut_utilisateur AS ENUM ('ACTIF', 'INACTIF', 'VERROUILLE');
    END IF;
END $$;

DO $$ BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_type WHERE typname = 'statut_notice') THEN
        CREATE TYPE statut_notice AS ENUM ('ACTIVE', 'ARCHIVE');
    END IF;
END $$;

DO $$ BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_type WHERE typname = 'statut_exemplaire') THEN
        CREATE TYPE statut_exemplaire AS ENUM (
            'DISPONIBLE', 'A_REMETTRE_EN_ETAT', 'EN_TRANSFERT', 'PERDU', 'RETIRE'
        );
    END IF;
END $$;

DO $$ BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_type WHERE typname = 'etat_exemplaire') THEN
        CREATE TYPE etat_exemplaire AS ENUM ('NEUF', 'BON', 'USE', 'DEGRADE');
    END IF;
END $$;

DO $$ BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_type WHERE typname = 'statut_pret') THEN
        CREATE TYPE statut_pret AS ENUM ('EN_COURS', 'TERMINE', 'PERDU');
    END IF;
END $$;

DO $$ BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_type WHERE typname = 'statut_reservation') THEN
        CREATE TYPE statut_reservation AS ENUM ('EN_ATTENTE', 'PRETE', 'RETIREE', 'EXPIREE', 'ANNULEE');
    END IF;
END $$;

DO $$ BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_type WHERE typname = 'type_sanction') THEN
        CREATE TYPE type_sanction AS ENUM ('RETARD', 'ABUS', 'PERTE', 'AUTRE');
    END IF;
END $$;

DO $$ BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_type WHERE typname = 'canal_notification') THEN
        CREATE TYPE canal_notification AS ENUM ('EMAIL', 'IN_APP');
    END IF;
END $$;

DO $$ BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_type WHERE typname = 'type_notification') THEN
        CREATE TYPE type_notification AS ENUM (
            'ALERTE_J3', 'ALERTE_J1',
            'RELANCE_J1', 'RELANCE_J7', 'RELANCE_J15',
            'RESERVATION_DISPONIBLE', 'RESERVATION_RAPPEL',
            'ADHESION_J30', 'ADHESION_J7',
            'SANCTION_RETARD', 'DOCUMENT_PERDU', 'BIENVENUE'
        );
    END IF;
END $$;

DO $$ BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_type WHERE typname = 'statut_envoi') THEN
        CREATE TYPE statut_envoi AS ENUM ('EN_ATTENTE', 'ENVOYE', 'ECHEC', 'ANNULE');
    END IF;
END $$;

DO $$ BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_type WHERE typname = 'type_parametre') THEN
        CREATE TYPE type_parametre AS ENUM ('ENTIER', 'DUREE_JOURS', 'BOOLEEN', 'TEXTE');
    END IF;
END $$;

DO $$ BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_type WHERE typname = 'statut_suggestion') THEN
        CREATE TYPE statut_suggestion AS ENUM ('NOUVELLE', 'VALIDEE', 'COMMANDEE', 'REJETEE');
    END IF;
END $$;

-- =============================================================================
--  2. TABLES
-- =============================================================================

-- -----------------------------------------------------------------------------
--  2.1 utilisateur — les comptes de connexion (personnel et lecteurs)
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS utilisateur (
    id                 uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    email              varchar(180) NOT NULL,
    mot_de_passe_hash  varchar(255) NOT NULL,         -- Argon2id, jamais en clair
    role               role_utilisateur NOT NULL DEFAULT 'LECTEUR',
    statut             statut_utilisateur NOT NULL DEFAULT 'ACTIF',
    derniere_connexion timestamptz,
    cree_le            timestamptz NOT NULL DEFAULT now(),
    modifie_le         timestamptz NOT NULL DEFAULT now()
);

COMMENT ON TABLE  utilisateur IS 'Comptes de connexion. Un compte n''est pas un adhérent : le personnel n''emprunte pas forcément.';
COMMENT ON COLUMN utilisateur.mot_de_passe_hash IS 'Empreinte Argon2id. Aucun mot de passe en clair ne doit jamais atteindre cette colonne.';

-- -----------------------------------------------------------------------------
--  2.2 adherent — le dossier d'emprunt (identité + droits)
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS adherent (
    id              uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    numero_carte    varchar(20) NOT NULL,
    nom             varchar(80) NOT NULL,
    prenom          varchar(80) NOT NULL,
    type            type_adherent NOT NULL,
    email           varchar(180) NOT NULL,
    telephone       varchar(20),
    filiere         varchar(120),
    date_inscription date NOT NULL DEFAULT current_date,
    date_validite   date NOT NULL,
    statut          statut_adherent NOT NULL DEFAULT 'ACTIF',
    utilisateur_id  uuid UNIQUE REFERENCES utilisateur(id) ON DELETE SET NULL,
    cree_le         timestamptz NOT NULL DEFAULT now(),
    modifie_le      timestamptz NOT NULL DEFAULT now(),
    personnalisation_le timestamptz,  -- consentement au carnet personnalisé
    CONSTRAINT ck_adherent_validite CHECK (date_validite > date_inscription)
);

COMMENT ON TABLE  adherent IS 'Dossier d''emprunt. Aucun compteur d''emprunts ni de quota n''est stocké : tout se calcule (fn_quota, fn_prets_en_cours).';
COMMENT ON COLUMN adherent.statut IS 'Droit d''emprunter. Les suspensions réelles vivent dans `sanction` : fn_synchroniser_statuts_adherents() recale ce champ pour l''affichage.';

-- -----------------------------------------------------------------------------
--  2.3 notice — l'œuvre (le titre), indépendamment des objets physiques
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS notice (
    id             uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    isbn           varchar(17),
    titre          varchar(255) NOT NULL,
    sous_titre     varchar(255),
    editeur        varchar(120),
    annee          smallint,
    langue         varchar(5) NOT NULL DEFAULT 'fr',
    resume         text,
    cote           varchar(30),
    couverture_url varchar(500),
    statut         statut_notice NOT NULL DEFAULT 'ACTIVE',
    recherche      tsvector,
    cree_le        timestamptz NOT NULL DEFAULT now(),
    modifie_le     timestamptz NOT NULL DEFAULT now(),
    CONSTRAINT ck_notice_annee CHECK (annee IS NULL OR annee BETWEEN 1500 AND 2100)
);

COMMENT ON TABLE  notice IS 'L''œuvre bibliographique. Une notice sans exemplaire est autorisée (notice en préparation).';
COMMENT ON COLUMN notice.recherche IS 'Vecteur plein texte pondéré, alimenté par trigger (titre A, sous-titre B, résumé C, cote D).';

-- -----------------------------------------------------------------------------
--  2.4 auteur / genre — référentiels normalisés
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS auteur (
    id          uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    nom         varchar(120) NOT NULL,
    prenom      varchar(120),
    cree_le     timestamptz NOT NULL DEFAULT now(),
    CONSTRAINT ux_auteur_identite UNIQUE (nom, prenom)
);

CREATE TABLE IF NOT EXISTS genre (
    id          uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    libelle     varchar(80) NOT NULL UNIQUE,
    cree_le     timestamptz NOT NULL DEFAULT now()
);

-- -----------------------------------------------------------------------------
--  2.5 notice_auteur / notice_genre — associations N-N
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS notice_auteur (
    notice_id uuid NOT NULL REFERENCES notice(id) ON DELETE CASCADE,
    auteur_id uuid NOT NULL REFERENCES auteur(id) ON DELETE CASCADE,
    ordre     smallint NOT NULL DEFAULT 1,
    PRIMARY KEY (notice_id, auteur_id),
    CONSTRAINT ck_notice_auteur_ordre CHECK (ordre >= 1)
);

CREATE TABLE IF NOT EXISTS notice_genre (
    notice_id uuid NOT NULL REFERENCES notice(id) ON DELETE CASCADE,
    genre_id  uuid NOT NULL REFERENCES genre(id) ON DELETE CASCADE,
    PRIMARY KEY (notice_id, genre_id)
);

-- -----------------------------------------------------------------------------
--  2.6 exemplaire — l'objet physique
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS exemplaire (
    id              uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    code_exemplaire  varchar(30) NOT NULL UNIQUE,
    notice_id       uuid NOT NULL REFERENCES notice(id),
    statut          statut_exemplaire NOT NULL DEFAULT 'DISPONIBLE',
    etat            etat_exemplaire NOT NULL DEFAULT 'BON',
    localisation    varchar(60),
    date_acquisition date,
    prix            numeric(8,2),
    cree_le         timestamptz NOT NULL DEFAULT now(),
    modifie_le      timestamptz NOT NULL DEFAULT now(),
    CONSTRAINT uq_exemplaire_notice UNIQUE (id, notice_id),
    CONSTRAINT ck_exemplaire_prix CHECK (prix IS NULL OR prix >= 0)
);

COMMENT ON TABLE  exemplaire IS 'Objet physique. Le statut décrit l''état réel de l''objet ; la disponibilité au prêt se calcule (fn_exemplaire_disponible).';
COMMENT ON COLUMN exemplaire.statut IS 'État physique uniquement. Les prêts et réservations affectées sont lus dans leurs propres tables pour calculer la disponibilité.';

-- -----------------------------------------------------------------------------
--  2.7 pret — le cœur du système
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS pret (
    id               uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    exemplaire_id    uuid NOT NULL REFERENCES exemplaire(id),
    adherent_id      uuid NOT NULL REFERENCES adherent(id),
    date_pret        date NOT NULL DEFAULT current_date,
    date_echeance    date NOT NULL,
    date_retour      date,
    nb_prolongations smallint NOT NULL DEFAULT 0,
    agent_id         uuid REFERENCES utilisateur(id),
    statut           statut_pret NOT NULL DEFAULT 'EN_COURS',
    notes            text,
    cree_le          timestamptz NOT NULL DEFAULT now(),
    modifie_le       timestamptz NOT NULL DEFAULT now(),
    CONSTRAINT uq_pret_adherent UNIQUE (id, adherent_id),
    CONSTRAINT ck_pret_dates CHECK (date_echeance > date_pret),
    CONSTRAINT ck_pret_retour CHECK (date_retour IS NULL OR date_retour >= date_pret),
    CONSTRAINT ck_pret_cloture CHECK (statut = 'EN_COURS' OR date_retour IS NOT NULL),
    CONSTRAINT ck_pret_prolongations CHECK (nb_prolongations >= 0)
);

COMMENT ON TABLE  pret IS 'Un prêt = une ligne, jamais supprimée. Le retard n''est pas un statut stocké : il se calcule (vue_pret.en_retard).';
COMMENT ON COLUMN pret.date_echeance IS 'Calculée par fn_echeance() si elle n''est pas fournie : durée du type d''adhérent + jours ouvrés (RM-01 à RM-03, RM-13).';

-- -----------------------------------------------------------------------------
--  2.8 reservation — la file d'attente (on réserve un TITRE, pas un objet)
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS reservation (
    id              uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    notice_id       uuid NOT NULL REFERENCES notice(id),
    adherent_id     uuid NOT NULL REFERENCES adherent(id),
    date_demande    timestamptz NOT NULL DEFAULT now(),
    statut          statut_reservation NOT NULL DEFAULT 'EN_ATTENTE',
    date_expiration timestamptz,
    exemplaire_id   uuid,
    cree_le         timestamptz NOT NULL DEFAULT now(),
    modifie_le      timestamptz NOT NULL DEFAULT now(),
    CONSTRAINT fk_reservation_copie FOREIGN KEY (exemplaire_id, notice_id)
        REFERENCES exemplaire(id, notice_id),
    CONSTRAINT ck_reservation_affectation CHECK (
        (exemplaire_id IS NULL) = (date_expiration IS NULL)
        AND (statut <> 'EN_ATTENTE' OR exemplaire_id IS NULL)
        AND (statut NOT IN ('PRETE', 'RETIREE', 'EXPIREE') OR exemplaire_id IS NOT NULL)
        AND (date_expiration IS NULL OR date_expiration > date_demande)
    )
);

COMMENT ON TABLE  reservation IS 'File FIFO par notice, ordonnée par date_demande puis id. Le rang affiché est calculé dans vue_file_attente.';

-- -----------------------------------------------------------------------------
--  2.9 sanction — suspensions calculées ou manuelles
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS sanction (
    id          uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    adherent_id uuid NOT NULL REFERENCES adherent(id),
    pret_id     uuid,
    type        type_sanction NOT NULL,
    motif       varchar(255) NOT NULL,
    date_debut  date NOT NULL DEFAULT current_date,
    date_fin    date NOT NULL,
    levee_par   uuid REFERENCES utilisateur(id),
    cree_le     timestamptz NOT NULL DEFAULT now(),
    CONSTRAINT fk_sanction_emprunteur FOREIGN KEY (pret_id, adherent_id)
        REFERENCES pret(id, adherent_id),
    CONSTRAINT ck_sanction_retard CHECK (type <> 'RETARD' OR pret_id IS NOT NULL),
    CONSTRAINT ck_sanction_dates CHECK (date_fin >= date_debut)
);

COMMENT ON TABLE  sanction IS 'Source de vérité de la suspension. RM-09 : 1 jour par jour de retard, plafonné par `suspension_max_jours`.';

-- -----------------------------------------------------------------------------
--  2.10 notification — trace d'envoi, anti-doublon RM-19
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS notification (
    id             uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    adherent_id    uuid NOT NULL REFERENCES adherent(id),
    empreinte      bytea,  -- dédoublonnage des alertes, sans relation vers une opération
    type           type_notification NOT NULL,
    canal          canal_notification NOT NULL DEFAULT 'EMAIL',
    statut_envoi   statut_envoi NOT NULL DEFAULT 'EN_ATTENTE',
    date_envoi     timestamptz NOT NULL DEFAULT now(),
    jour_envoi     date GENERATED ALWAYS AS ((date_envoi AT TIME ZONE 'Europe/Paris')::date) STORED,
    contenu        text,
    CONSTRAINT ck_notification_empreinte CHECK (
        type NOT IN ('ALERTE_J3','ALERTE_J1','RELANCE_J1','RELANCE_J7','RELANCE_J15')
        OR empreinte IS NOT NULL
    ),
    cree_le        timestamptz NOT NULL DEFAULT now()
);

COMMENT ON TABLE  notification IS 'Chaque envoi est tracé. date_envoi = date de mise en file ; statut_envoi suit l''envoi réel.';

-- -----------------------------------------------------------------------------
--  2.11 parametre — les 19 règles métier, éditables sans redéploiement
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS parametre (
    cle         varchar(50) PRIMARY KEY,
    valeur      varchar(100) NOT NULL,
    type        type_parametre NOT NULL,
    description varchar(255) NOT NULL,
    modifie_par uuid REFERENCES utilisateur(id),
    modifie_le  timestamptz NOT NULL DEFAULT now()
);

COMMENT ON TABLE  parametre IS 'RM-01 à RM-19. Toute règle chiffrée lue par le moteur vient d''ici : aucune durée ni aucun quota n''est codé en dur.';

-- -----------------------------------------------------------------------------
--  2.12 journal_audit — mémoire du système, en ajout seul
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS journal_audit (
    id            bigserial PRIMARY KEY,
    acteur_id     uuid REFERENCES utilisateur(id),
    action        varchar(50) NOT NULL,
    entite        varchar(50) NOT NULL,
    entite_id     uuid,
    valeur_avant  jsonb,
    valeur_apres  jsonb,
    ip            inet,
    horodatage    timestamptz NOT NULL DEFAULT now()
);

COMMENT ON TABLE  journal_audit IS 'Ajout seul : aucun UPDATE ni DELETE n''est autorisé, même pour un administrateur (trigger + privilèges).';

-- -----------------------------------------------------------------------------
--  2.13 jour_fermeture — calendrier d'ouverture (RM-13)
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS jour_fermeture (
    jour    date PRIMARY KEY,
    libelle varchar(120) NOT NULL,
    modifie_par uuid NOT NULL REFERENCES utilisateur(id)
);

-- -----------------------------------------------------------------------------
--  2.14 suggestion_acquisition — sentinelle de rupture (F-INN-03)
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS suggestion_acquisition (
    id              uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    notice_id       uuid NOT NULL REFERENCES notice(id),
    motif           varchar(255) NOT NULL,
    nb_reservations integer NOT NULL DEFAULT 0,
    statut          statut_suggestion NOT NULL DEFAULT 'NOUVELLE',
    traite_par      uuid REFERENCES utilisateur(id),
    traite_le       timestamptz,
    cree_le         timestamptz NOT NULL DEFAULT now()
);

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

-- =============================================================================
--  3. INDEX
-- =============================================================================

-- Identité et connexion
CREATE UNIQUE INDEX IF NOT EXISTS ux_utilisateur_email ON utilisateur (lower(email));
CREATE UNIQUE INDEX IF NOT EXISTS ux_adherent_carte   ON adherent (numero_carte);
CREATE UNIQUE INDEX IF NOT EXISTS ux_adherent_email   ON adherent (lower(email));
CREATE INDEX IF NOT EXISTS ix_adherent_nom            ON adherent (nom, prenom);

-- Recherche documentaire
CREATE UNIQUE INDEX IF NOT EXISTS ux_notice_isbn ON notice (isbn) WHERE isbn IS NOT NULL;
CREATE INDEX IF NOT EXISTS ix_notice_titre   ON notice (lower(titre));
CREATE INDEX IF NOT EXISTS ix_notice_recherche ON notice USING GIN (recherche);
CREATE INDEX IF NOT EXISTS ix_notice_genre   ON notice_genre (genre_id);
CREATE INDEX IF NOT EXISTS ix_notice_auteur  ON notice_auteur (auteur_id);
CREATE INDEX IF NOT EXISTS ix_exemplaire_notice ON exemplaire (notice_id);

-- Circulation : les trois index qui font la différence au comptoir
CREATE UNIQUE INDEX IF NOT EXISTS ux_pret_actif_par_exemplaire
    ON pret (exemplaire_id) WHERE statut = 'EN_COURS';
CREATE INDEX IF NOT EXISTS ix_pret_adherent ON pret (adherent_id, statut);
CREATE INDEX IF NOT EXISTS ix_pret_echeance ON pret (date_echeance) WHERE statut = 'EN_COURS';
CREATE INDEX IF NOT EXISTS ix_pret_notice    ON pret (cree_le);

-- File d'attente : une seule réservation active par (notice, adhérent)
CREATE UNIQUE INDEX IF NOT EXISTS ux_reservation_active
    ON reservation (notice_id, adherent_id)
    WHERE statut IN ('EN_ATTENTE', 'PRETE');
CREATE INDEX IF NOT EXISTS ix_reservation_file ON reservation (notice_id, date_demande, id)
    WHERE statut IN ('EN_ATTENTE', 'PRETE');
CREATE UNIQUE INDEX IF NOT EXISTS ux_reservation_exemplaire_prete ON reservation (exemplaire_id)
    WHERE statut = 'PRETE' AND exemplaire_id IS NOT NULL;
CREATE INDEX IF NOT EXISTS ix_reservation_adherent ON reservation (adherent_id, statut);

-- Sanctions et notifications
CREATE UNIQUE INDEX IF NOT EXISTS ux_sanction_retard ON sanction (pret_id) WHERE type = 'RETARD';
CREATE INDEX IF NOT EXISTS ix_sanction_adherent ON sanction (adherent_id, date_fin);
CREATE UNIQUE INDEX IF NOT EXISTS ux_notification_jour
    ON notification (empreinte, type, jour_envoi)
    WHERE empreinte IS NOT NULL;
CREATE INDEX IF NOT EXISTS ix_notification_adherent ON notification (adherent_id, date_envoi DESC);

-- Journal
CREATE INDEX IF NOT EXISTS ix_journal_entite ON journal_audit (entite, entite_id, horodatage DESC);
CREATE INDEX IF NOT EXISTS ix_journal_acteur ON journal_audit (acteur_id, horodatage DESC);

-- Pilotage
CREATE INDEX IF NOT EXISTS ix_pret_depart ON pret (date_pret);
CREATE INDEX IF NOT EXISTS ix_pret_retour ON pret (date_retour) WHERE statut = 'TERMINE';
CREATE INDEX IF NOT EXISTS ix_reservation_demande ON reservation (date_demande);
CREATE INDEX IF NOT EXISTS ix_suggestion_statut ON suggestion_acquisition (statut, cree_le DESC);

-- =============================================================================
--  4. FONCTIONS UTILITAIRES
-- =============================================================================

-- 4.1 Normalisation des textes : casse et accents (F-CAT-04).
--     Pas d'extension `unaccent` : translate/replace suffisent, ce qui rend le
--     script portable et testable sans contrib.
CREATE OR REPLACE FUNCTION fn_normaliser(p_texte text)
RETURNS text
LANGUAGE sql IMMUTABLE
AS $$
    SELECT lower(translate(
        replace(replace(coalesce(p_texte, ''), 'œ', 'oe'), 'æ', 'ae'),
        'àáâãäåçèéêëìíîïñòóôõöùúûüýÿ',
        'aaaaaaceeeeiiiinooooouuuuyy'
    ));
$$;

-- 4.2 Validation de la clé ISBN-10 / ISBN-13 (F-CAT-02).
CREATE OR REPLACE FUNCTION isbn_valide(p_isbn text)
RETURNS boolean
LANGUAGE plpgsql IMMUTABLE
AS $$
DECLARE
    v       text := upper(regexp_replace(coalesce(p_isbn, ''), '[^0-9X]', '', 'g'));
    v_somme integer := 0;
    v_chiffre integer;
    i       integer;
BEGIN
    IF v = '' THEN
        RETURN true;                     -- ISBN facultatif (fonds ancien)
    END IF;

    IF length(v) = 10 THEN
        IF position('X' IN substr(v, 1, 9)) > 0 THEN
            RETURN false;                -- X uniquement en dernière position
        END IF;
        FOR i IN 1..10 LOOP
            v_chiffre := CASE WHEN substr(v, i, 1) = 'X' THEN 10
                              ELSE substr(v, i, 1)::integer END;
            v_somme := v_somme + v_chiffre * (11 - i);
        END LOOP;
        RETURN v_somme % 11 = 0;

    ELSIF length(v) = 13 THEN
        IF position('X' IN v) > 0 THEN
            RETURN false;
        END IF;
        FOR i IN 1..13 LOOP
            v_chiffre := substr(v, i, 1)::integer;
            v_somme := v_somme + v_chiffre * CASE WHEN i % 2 = 1 THEN 1 ELSE 3 END;
        END LOOP;
        RETURN v_somme % 10 = 0;
    END IF;

    RETURN false;
END $$;

-- 4.3 Lecture typée des paramètres.
CREATE OR REPLACE FUNCTION fn_param_texte(p_cle varchar)
RETURNS text
LANGUAGE sql STABLE
AS $$
    SELECT valeur FROM parametre WHERE cle = p_cle;
$$;

CREATE OR REPLACE FUNCTION fn_param_int(p_cle varchar)
RETURNS integer
LANGUAGE plpgsql STABLE
AS $$
DECLARE
    v text := fn_param_texte(p_cle);
BEGIN
    IF v IS NULL THEN
        RAISE EXCEPTION 'Paramètre « % » introuvable. Rejouez les INSERT de la section 11.', p_cle
            USING ERRCODE = 'P0002';
    END IF;
    RETURN v::integer;
EXCEPTION
    WHEN invalid_text_representation THEN
        RAISE EXCEPTION 'Paramètre « % » = « % » n''est pas un entier.', p_cle, v
            USING ERRCODE = '22023';
END $$;

CREATE OR REPLACE FUNCTION fn_param_bool(p_cle varchar)
RETURNS boolean
LANGUAGE plpgsql STABLE
AS $$
DECLARE
    v text := lower(coalesce(fn_param_texte(p_cle), ''));
BEGIN
    IF v = '' THEN
        RAISE EXCEPTION 'Paramètre booléen « % » introuvable.', p_cle USING ERRCODE = 'P0002';
    END IF;
    RETURN v IN ('true', 't', '1', 'oui', 'yes', 'on');
END $$;

-- 4.4 Calendrier d'ouverture (RM-13).
CREATE OR REPLACE FUNCTION fn_jour_ouvre(p_jour date)
RETURNS boolean
LANGUAGE plpgsql STABLE
AS $$
DECLARE
    v_fermes text := replace(coalesce(fn_param_texte('jours_fermeture_hebdomadaire'), ''), ' ', '');
BEGIN
    IF p_jour IS NULL THEN
        RETURN false;
    END IF;
    IF EXISTS (SELECT 1 FROM jour_fermeture jf WHERE jf.jour = p_jour) THEN
        RETURN false;                    -- férié ou fermeture exceptionnelle
    END IF;
    IF v_fermes <> ''
       AND extract(isodow FROM p_jour)::integer = ANY (string_to_array(v_fermes, ',')::integer[]) THEN
        RETURN false;
    END IF;
    RETURN true;
END $$;

CREATE OR REPLACE FUNCTION fn_prochain_jour_ouvre(p_jour date)
RETURNS date
LANGUAGE plpgsql STABLE
AS $$
DECLARE
    v_date date := p_jour;
    v_garde integer := 0;
BEGIN
    WHILE NOT fn_jour_ouvre(v_date) LOOP
        v_date := v_date + 1;
        v_garde := v_garde + 1;
        IF v_garde > 366 THEN
            RAISE EXCEPTION 'Calendrier incohérent : aucun jour ouvré trouvé après %.', p_jour
                USING ERRCODE = '22023';
        END IF;
    END LOOP;
    RETURN v_date;
END $$;

CREATE OR REPLACE FUNCTION fn_ajouter_jours_ouvres(p_base date, p_nb integer)
RETURNS date
LANGUAGE plpgsql STABLE
AS $$
DECLARE
    v_date    date := p_base;
    v_restant integer := greatest(p_nb, 0);
    v_garde   integer := 0;
BEGIN
    WHILE v_restant > 0 LOOP
        v_date := v_date + 1;
        IF fn_jour_ouvre(v_date) THEN
            v_restant := v_restant - 1;
        END IF;
        v_garde := v_garde + 1;
        IF v_garde > 1000 THEN
            RAISE EXCEPTION 'Calcul d''échéance impossible depuis % (+% jours).', p_base, p_nb
                USING ERRCODE = '22023';
        END IF;
    END LOOP;
    RETURN fn_prochain_jour_ouvre(v_date);
END $$;

-- 4.5 Durée et quota lus dans `parametre`, selon le type d'adhérent.
CREATE OR REPLACE FUNCTION fn_duree_pret(p_adherent_id uuid)
RETURNS integer
LANGUAGE plpgsql STABLE
AS $$
DECLARE
    v_type type_adherent;
BEGIN
    SELECT type INTO v_type FROM adherent WHERE id = p_adherent_id;
    IF v_type IS NULL THEN
        RAISE EXCEPTION 'Adhérent % introuvable.', p_adherent_id USING ERRCODE = 'P0002';
    END IF;
    RETURN fn_param_int(CASE v_type
        WHEN 'ETUDIANT'   THEN 'duree_pret_etudiant'
        WHEN 'ENSEIGNANT' THEN 'duree_pret_enseignant'
        ELSE                   'duree_pret_externe'
    END);
END $$;

CREATE OR REPLACE FUNCTION fn_quota(p_adherent_id uuid)
RETURNS integer
LANGUAGE plpgsql STABLE
AS $$
DECLARE
    v_type type_adherent;
BEGIN
    SELECT type INTO v_type FROM adherent WHERE id = p_adherent_id;
    IF v_type IS NULL THEN
        RAISE EXCEPTION 'Adhérent % introuvable.', p_adherent_id USING ERRCODE = 'P0002';
    END IF;
    RETURN fn_param_int(CASE v_type
        WHEN 'ETUDIANT'   THEN 'quota_pret_etudiant'
        WHEN 'ENSEIGNANT' THEN 'quota_pret_enseignant'
        ELSE                   'quota_pret_externe'
    END);
END $$;

CREATE OR REPLACE FUNCTION fn_echeance(p_adherent_id uuid, p_date_pret date DEFAULT current_date)
RETURNS date
LANGUAGE plpgsql STABLE
AS $$
BEGIN
    RETURN fn_ajouter_jours_ouvres(
        fn_prochain_jour_ouvre(p_date_pret),
        fn_duree_pret(p_adherent_id)
    );
END $$;

-- =============================================================================
--  5. DISPONIBILITÉ CALCULÉE
--     C'est le remplacement direct de `Quantidade_Disponivel`.
-- =============================================================================

CREATE OR REPLACE FUNCTION fn_prets_en_cours(p_adherent_id uuid)
RETURNS integer
LANGUAGE sql STABLE
AS $$
    SELECT count(*)::integer
    FROM pret
    WHERE adherent_id = p_adherent_id AND statut = 'EN_COURS';
$$;

CREATE OR REPLACE FUNCTION fn_prets_en_retard(p_adherent_id uuid)
RETURNS integer
LANGUAGE sql STABLE
AS $$
    SELECT count(*)::integer
    FROM pret
    WHERE adherent_id = p_adherent_id
      AND statut = 'EN_COURS'
      AND date_echeance < current_date;
$$;

CREATE OR REPLACE FUNCTION fn_reservations_actives(p_adherent_id uuid)
RETURNS integer
LANGUAGE sql STABLE
AS $$
    SELECT count(*)::integer
    FROM reservation
    WHERE adherent_id = p_adherent_id
      AND statut IN ('EN_ATTENTE', 'PRETE');
$$;

-- Date de fin de la suspension en cours, NULL s'il n'y en a pas.
CREATE OR REPLACE FUNCTION fn_suspension_jusqu_au(p_adherent_id uuid)
RETURNS date
LANGUAGE sql STABLE
AS $$
    SELECT max(s.date_fin)
    FROM sanction s
    WHERE s.adherent_id = p_adherent_id
      AND current_date BETWEEN s.date_debut AND s.date_fin;
$$;

-- La disponibilité combine l'état physique, les prêts ouverts et les copies
-- déjà affectées à une réservation.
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

-- =============================================================================
--  6. MOTEUR DE CIRCULATION
-- =============================================================================

-- 6.1 Les sept contrôles d'éligibilité, dans l'ordre du §7.3.
--     L'ordre détermine le message : c'est une exigence d'ergonomie au comptoir.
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

-- 6.2 Création d'un prêt : contrôles avant écriture.
CREATE OR REPLACE FUNCTION fn_pret_avant_insert()
RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
    IF NEW.statut <> 'EN_COURS' THEN
        RAISE EXCEPTION 'Un prêt se crée avec le statut EN_COURS (reçu : %).', NEW.statut
            USING ERRCODE = '22023';
    END IF;
    IF NEW.date_retour IS NOT NULL THEN
        RAISE EXCEPTION 'Un prêt qui commence n''a pas de date de retour.' USING ERRCODE = '22023';
    END IF;

    IF NEW.date_pret IS NULL THEN
        NEW.date_pret := current_date;
    END IF;
    IF NEW.date_echeance IS NULL THEN
        NEW.date_echeance := fn_echeance(NEW.adherent_id, NEW.date_pret);
    END IF;

    PERFORM fn_verifier_eligibilite(NEW.adherent_id, NEW.exemplaire_id);
    RETURN NEW;
END $$;

-- 6.3 Effets d'un prêt : la réservation du lecteur est honorée et la file avance.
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

-- 6.4 Modification : on ne réécrit pas le passé.
CREATE OR REPLACE FUNCTION fn_pret_avant_update()
RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
    IF NEW.exemplaire_id <> OLD.exemplaire_id OR NEW.adherent_id <> OLD.adherent_id
       OR NEW.date_pret <> OLD.date_pret THEN
        RAISE EXCEPTION 'Un prêt ne change ni d''exemplaire, ni d''adhérent, ni de date de départ.'
            USING ERRCODE = '42501', HINT = 'Clôturez ce prêt et créez-en un nouveau.';
    END IF;

    IF OLD.statut <> 'EN_COURS'
       AND (NEW.statut <> OLD.statut OR NEW.date_retour IS DISTINCT FROM OLD.date_retour) THEN
        RAISE EXCEPTION 'Le prêt est clôturé (%) : son statut ne peut plus changer.', OLD.statut
            USING ERRCODE = '42501';
    END IF;

    IF NEW.nb_prolongations < OLD.nb_prolongations THEN
        RAISE EXCEPTION 'Le nombre de prolongations ne peut pas diminuer.' USING ERRCODE = '22023';
    END IF;

    IF NEW.statut = 'EN_COURS' THEN
        IF NEW.date_retour IS NOT NULL THEN
            RAISE EXCEPTION 'Un prêt en cours ne peut pas avoir de date de retour.' USING ERRCODE = '22023';
        END IF;
        IF NEW.nb_prolongations > fn_param_int('prolongations_max') THEN
            RAISE EXCEPTION 'Prolongation refusée : maximum % par prêt (RM-07).',
                fn_param_int('prolongations_max') USING ERRCODE = 'P0001';
        END IF;
    ELSE
        IF NEW.date_retour IS NULL THEN
            RAISE EXCEPTION 'Un prêt clôturé doit porter une date de retour.' USING ERRCODE = '22023';
        END IF;
    END IF;

    RETURN NEW;
END $$;

-- 6.5 Clôture d'un prêt : sanction éventuelle, puis remise en circulation.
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

-- 6.6 Retour au comptoir : un seul scan, pas de carte.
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

-- 6.7 Prolongation : RM-07 (+7 jours) et RM-12 (réservation en attente).
CREATE OR REPLACE FUNCTION fn_prolonger_pret(
    p_pret_id  uuid,
    p_acteur_id uuid DEFAULT NULL
)
RETURNS pret
LANGUAGE plpgsql
AS $$
DECLARE
    v_pret    pret;
    v_notice  uuid;
BEGIN
    SELECT * INTO v_pret FROM pret WHERE id = p_pret_id FOR UPDATE;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Prêt % introuvable.', p_pret_id USING ERRCODE = 'P0002';
    END IF;
    IF v_pret.statut <> 'EN_COURS' THEN
        RAISE EXCEPTION 'Ce prêt est clôturé : aucune prolongation possible.' USING ERRCODE = 'P0001';
    END IF;
    IF v_pret.date_echeance < current_date THEN
        RAISE EXCEPTION 'Prêt en retard : la prolongation est refusée, l''ouvrage doit être rendu.'
            USING ERRCODE = 'P0001';
    END IF;
    IF v_pret.nb_prolongations >= fn_param_int('prolongations_max') THEN
        RAISE EXCEPTION 'Prolongation déjà utilisée : maximum % par prêt (RM-07).',
            fn_param_int('prolongations_max') USING ERRCODE = 'P0001';
    END IF;

    SELECT notice_id INTO v_notice FROM exemplaire WHERE id = v_pret.exemplaire_id;

    IF fn_param_bool('reservation_bloque_prolongation')
       AND EXISTS (
           SELECT 1 FROM reservation r
           WHERE r.notice_id = v_notice AND r.statut IN ('EN_ATTENTE', 'PRETE')
       ) THEN
        RAISE EXCEPTION 'Un lecteur attend cet ouvrage : prolongation interdite (RM-12).'
            USING ERRCODE = 'P0001';
    END IF;

    IF p_acteur_id IS NOT NULL THEN
        PERFORM set_config('app.acteur_id', p_acteur_id::text, true);
    END IF;

    UPDATE pret
    SET date_echeance    = fn_ajouter_jours_ouvres(date_echeance, fn_param_int('duree_prolongation_jours')),
        nb_prolongations = nb_prolongations + 1
    WHERE id = p_pret_id
    RETURNING * INTO v_pret;

    RETURN v_pret;
END $$;

-- 6.8 Réservations : quota et cohérence.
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

-- Une affectation correspond à une seule copie, conservée dans l'historique.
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

-- Sert la file tant qu'il reste un exemplaire libre sur la notice.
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

-- F-RES-04. Une annulation libère la copie pour la suite de la file.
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

-- 6.9 Sanction de retard (RM-09) : idempotente par prêt.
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

-- =============================================================================
--  7. TRAITEMENTS PLANIFIÉS (appelés par node-cron, §11.5)
-- =============================================================================

-- 7.1 Expiration des réservations non retirées (RM-11, 48 h).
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

-- 7.2 Alertes d'échéance J-3 / J-1 (RM-14) et relances J+1 / J+7 / J+15 (RM-15).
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

-- 7.3 Recale les statuts d'affichage des adhérents. La source de vérité reste
--     `sanction` : ce champ n'est qu'un raccourci pour les listes.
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

-- 7.4 Sentinelle de rupture (F-INN-03) : titres saturés de réservations.
CREATE OR REPLACE FUNCTION fn_generer_suggestions()
RETURNS integer
LANGUAGE plpgsql
AS $$
DECLARE
    v_nb integer;
BEGIN
    INSERT INTO suggestion_acquisition (notice_id, motif, nb_reservations)
    SELECT r.notice_id,
           'File d''attente sans exemplaire disponible : envisager un achat.',
           count(*)::integer
    FROM reservation r
    WHERE r.statut IN ('EN_ATTENTE', 'PRETE')
    GROUP BY r.notice_id
    HAVING count(*) >= 2
       AND NOT EXISTS (
           SELECT 1 FROM exemplaire e
           WHERE e.notice_id = r.notice_id AND fn_exemplaire_disponible(e.id)
       )
       AND NOT EXISTS (
           SELECT 1 FROM suggestion_acquisition s
           WHERE s.notice_id = r.notice_id AND s.statut IN ('NOUVELLE', 'VALIDEE', 'COMMANDEE')
       );

    GET DIAGNOSTICS v_nb = ROW_COUNT;
    RETURN v_nb;
END $$;

-- =============================================================================
--  8. AUDIT ET PROTECTIONS
-- =============================================================================

-- 8.1 Acteur courant : l'API fait `SET LOCAL app.acteur_id = '<uuid>'`.
CREATE OR REPLACE FUNCTION fn_acteur_courant()
RETURNS uuid
LANGUAGE plpgsql STABLE
AS $$
DECLARE
    v text := nullif(current_setting('app.acteur_id', true), '');
BEGIN
    IF v IS NULL THEN
        RETURN NULL;
    END IF;
    RETURN v::uuid;
EXCEPTION
    WHEN invalid_text_representation THEN
        RETURN NULL;
END $$;

-- F-ADM-07. L'API fixe app.acteur_id depuis la session authentifiée.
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

-- 8.2 Journalisation générique (inspirée des triggers métier du dépôt de
--     référence, mais centralisée en un seul point).
CREATE OR REPLACE FUNCTION fn_audit_generique()
RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER
AS $$
DECLARE
    v_action text;
    v_ligne  jsonb;
    v_id     uuid;
BEGIN
    IF TG_OP = 'INSERT' THEN
        v_action := 'CREATION';
        v_ligne  := to_jsonb(NEW);
    ELSIF TG_OP = 'UPDATE' THEN
        v_action := 'MODIFICATION';
        v_ligne  := to_jsonb(NEW);
    ELSE
        v_action := 'SUPPRESSION';
        v_ligne  := to_jsonb(OLD);
    END IF;

    v_id := CASE
        WHEN v_ligne ? 'id' AND (v_ligne ->> 'id') ~ '^[0-9a-fA-F-]{36}$'
            THEN (v_ligne ->> 'id')::uuid
        ELSE NULL
    END;

    INSERT INTO journal_audit (acteur_id, action, entite, entite_id, valeur_avant, valeur_apres)
    VALUES (
        fn_acteur_courant(),
        v_action,
        TG_TABLE_NAME,
        v_id,
        CASE WHEN TG_OP = 'INSERT' THEN NULL ELSE to_jsonb(OLD) END,
        CASE WHEN TG_OP = 'DELETE' THEN NULL ELSE to_jsonb(NEW) END
    );

    RETURN NULL;
END $$;

-- 8.3 Interdiction de suppression (RM-6, RM-7).
CREATE OR REPLACE FUNCTION fn_interdire_suppression()
RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
    RAISE EXCEPTION 'Suppression interdite sur « % » : archivez (statut) au lieu de supprimer.', TG_TABLE_NAME
        USING ERRCODE = '42501';
END $$;

-- 8.4 Journal en ajout seul.
CREATE OR REPLACE FUNCTION fn_proteger_journal()
RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
    RAISE EXCEPTION 'journal_audit est en ajout seul : % est interdit.', TG_OP
        USING ERRCODE = '42501';
END $$;

-- 8.5 Horodatage uniforme.
CREATE OR REPLACE FUNCTION fn_horodatage()
RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
    IF TG_OP = 'INSERT' THEN
        NEW.cree_le := coalesce(NEW.cree_le, now());
    END IF;
    NEW.modifie_le := now();
    RETURN NEW;
END $$;

-- 8.6 Vecteur de recherche plein texte pondéré (F-CAT-04).
CREATE OR REPLACE FUNCTION fn_notice_recherche()
RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
    NEW.recherche :=
        setweight(to_tsvector('french', fn_normaliser(NEW.titre)), 'A') ||
        setweight(to_tsvector('french', fn_normaliser(coalesce(NEW.sous_titre, ''))), 'B') ||
        setweight(to_tsvector('french', fn_normaliser(coalesce(NEW.resume, ''))), 'C') ||
        setweight(to_tsvector('french', fn_normaliser(coalesce(NEW.cote, ''))), 'D');
    RETURN NEW;
END $$;

-- =============================================================================
--  9. CONTRAINTES DÉCLARATIVES SUPPLÉMENTAIRES
-- =============================================================================

DO $$ BEGIN
    ALTER TABLE notice ADD CONSTRAINT ck_notice_isbn CHECK (isbn IS NULL OR isbn_valide(isbn));
EXCEPTION
    WHEN duplicate_object THEN NULL;
END $$;

-- =============================================================================
-- 10. TRIGGERS
-- =============================================================================

-- Horodatage
DROP TRIGGER IF EXISTS trg_20_utilisateur_horodatage ON utilisateur;
CREATE TRIGGER trg_20_utilisateur_horodatage
    BEFORE INSERT OR UPDATE ON utilisateur
    FOR EACH ROW EXECUTE FUNCTION fn_horodatage();

DROP TRIGGER IF EXISTS trg_20_adherent_horodatage ON adherent;
CREATE TRIGGER trg_20_adherent_horodatage
    BEFORE INSERT OR UPDATE ON adherent
    FOR EACH ROW EXECUTE FUNCTION fn_horodatage();

DROP TRIGGER IF EXISTS trg_10_notice_recherche ON notice;
CREATE TRIGGER trg_10_notice_recherche
    BEFORE INSERT OR UPDATE ON notice
    FOR EACH ROW EXECUTE FUNCTION fn_notice_recherche();

DROP TRIGGER IF EXISTS trg_20_notice_horodatage ON notice;
CREATE TRIGGER trg_20_notice_horodatage
    BEFORE INSERT OR UPDATE ON notice
    FOR EACH ROW EXECUTE FUNCTION fn_horodatage();

DROP TRIGGER IF EXISTS trg_20_exemplaire_horodatage ON exemplaire;
CREATE TRIGGER trg_20_exemplaire_horodatage
    BEFORE INSERT OR UPDATE ON exemplaire
    FOR EACH ROW EXECUTE FUNCTION fn_horodatage();

DROP TRIGGER IF EXISTS trg_10_pret_avant_insert ON pret;
CREATE TRIGGER trg_10_pret_avant_insert
    BEFORE INSERT ON pret
    FOR EACH ROW EXECUTE FUNCTION fn_pret_avant_insert();

DROP TRIGGER IF EXISTS trg_15_pret_avant_update ON pret;
CREATE TRIGGER trg_15_pret_avant_update
    BEFORE UPDATE ON pret
    FOR EACH ROW EXECUTE FUNCTION fn_pret_avant_update();

DROP TRIGGER IF EXISTS trg_20_pret_horodatage ON pret;
CREATE TRIGGER trg_20_pret_horodatage
    BEFORE INSERT OR UPDATE ON pret
    FOR EACH ROW EXECUTE FUNCTION fn_horodatage();

DROP TRIGGER IF EXISTS trg_40_pret_apres_insert ON pret;
CREATE TRIGGER trg_40_pret_apres_insert
    AFTER INSERT ON pret
    FOR EACH ROW EXECUTE FUNCTION fn_pret_apres_insert();

DROP TRIGGER IF EXISTS trg_50_pret_apres_update ON pret;
CREATE TRIGGER trg_50_pret_apres_update
    AFTER UPDATE ON pret
    FOR EACH ROW EXECUTE FUNCTION fn_pret_apres_update();

DROP TRIGGER IF EXISTS trg_10_reservation_avant_insert ON reservation;
CREATE TRIGGER trg_10_reservation_avant_insert
    BEFORE INSERT ON reservation
    FOR EACH ROW EXECUTE FUNCTION fn_reservation_avant_insert();

DROP TRIGGER IF EXISTS trg_20_reservation_horodatage ON reservation;
CREATE TRIGGER trg_20_reservation_horodatage
    BEFORE INSERT OR UPDATE ON reservation
    FOR EACH ROW EXECUTE FUNCTION fn_horodatage();

DROP TRIGGER IF EXISTS trg_30_reservation_apres_update ON reservation;
DROP FUNCTION IF EXISTS fn_reservation_apres_update();
DROP FUNCTION IF EXISTS fn_renumeroter_file(uuid);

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

-- Protections
DROP TRIGGER IF EXISTS trg_30_adherent_interdire_suppression ON adherent;
CREATE TRIGGER trg_30_adherent_interdire_suppression
    BEFORE DELETE ON adherent
    FOR EACH ROW EXECUTE FUNCTION fn_interdire_suppression();

DROP TRIGGER IF EXISTS trg_30_notice_interdire_suppression ON notice;
CREATE TRIGGER trg_30_notice_interdire_suppression
    BEFORE DELETE ON notice
    FOR EACH ROW EXECUTE FUNCTION fn_interdire_suppression();

DROP TRIGGER IF EXISTS trg_30_exemplaire_interdire_suppression ON exemplaire;
CREATE TRIGGER trg_30_exemplaire_interdire_suppression
    BEFORE DELETE ON exemplaire
    FOR EACH ROW EXECUTE FUNCTION fn_interdire_suppression();

DROP TRIGGER IF EXISTS trg_30_pret_interdire_suppression ON pret;
CREATE TRIGGER trg_30_pret_interdire_suppression
    BEFORE DELETE ON pret
    FOR EACH ROW EXECUTE FUNCTION fn_interdire_suppression();

DROP TRIGGER IF EXISTS trg_30_sanction_interdire_suppression ON sanction;
CREATE TRIGGER trg_30_sanction_interdire_suppression
    BEFORE DELETE ON sanction
    FOR EACH ROW EXECUTE FUNCTION fn_interdire_suppression();

DROP TRIGGER IF EXISTS trg_30_notification_interdire_suppression ON notification;
CREATE TRIGGER trg_30_notification_interdire_suppression
    BEFORE DELETE ON notification
    FOR EACH ROW EXECUTE FUNCTION fn_interdire_suppression();

DROP TRIGGER IF EXISTS trg_10_journal_append_only ON journal_audit;
CREATE TRIGGER trg_10_journal_append_only
    BEFORE UPDATE OR DELETE ON journal_audit
    FOR EACH ROW EXECUTE FUNCTION fn_proteger_journal();

-- Audit
DROP TRIGGER IF EXISTS trg_40_adherent_audit ON adherent;
CREATE TRIGGER trg_40_adherent_audit
    AFTER INSERT OR UPDATE OR DELETE ON adherent
    FOR EACH ROW EXECUTE FUNCTION fn_audit_generique();

DROP TRIGGER IF EXISTS trg_40_notice_audit ON notice;
CREATE TRIGGER trg_40_notice_audit
    AFTER INSERT OR UPDATE OR DELETE ON notice
    FOR EACH ROW EXECUTE FUNCTION fn_audit_generique();

DROP TRIGGER IF EXISTS trg_40_exemplaire_audit ON exemplaire;
CREATE TRIGGER trg_40_exemplaire_audit
    AFTER INSERT OR UPDATE OR DELETE ON exemplaire
    FOR EACH ROW EXECUTE FUNCTION fn_audit_generique();

DROP TRIGGER IF EXISTS trg_60_pret_audit ON pret;
CREATE TRIGGER trg_60_pret_audit
    AFTER INSERT OR UPDATE OR DELETE ON pret
    FOR EACH ROW EXECUTE FUNCTION fn_audit_generique();

DROP TRIGGER IF EXISTS trg_40_sanction_audit ON sanction;
CREATE TRIGGER trg_40_sanction_audit
    AFTER INSERT OR UPDATE OR DELETE ON sanction
    FOR EACH ROW EXECUTE FUNCTION fn_audit_generique();

DROP TRIGGER IF EXISTS trg_40_parametre_audit ON parametre;
CREATE TRIGGER trg_40_parametre_audit
    AFTER INSERT OR UPDATE OR DELETE ON parametre
    FOR EACH ROW EXECUTE FUNCTION fn_audit_generique();

-- =============================================================================
-- 11. VUES ET LECTURES PRÉPARÉES
-- =============================================================================

DROP VIEW IF EXISTS vue_exemplaire;
CREATE VIEW vue_exemplaire AS
SELECT e.id,
       e.code_exemplaire,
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

COMMENT ON VIEW vue_exemplaire IS 'Disponibilité calculée, jamais stockée. C''est la seule vérité pour « puis-je prêter cet objet ? ».';

DROP VIEW IF EXISTS vue_notice_disponibilite;
CREATE VIEW vue_notice_disponibilite AS
SELECT n.id,
       n.titre,
       n.isbn,
       n.cote,
       n.statut,
       count(e.id) FILTER (WHERE e.statut NOT IN ('PERDU', 'RETIRE')) AS nb_exemplaires,
       count(e.id) FILTER (WHERE fn_exemplaire_disponible(e.id))         AS nb_disponibles,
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

DROP VIEW IF EXISTS vue_retard;
DROP VIEW IF EXISTS vue_pret;
CREATE VIEW vue_pret AS
SELECT p.id,
       p.statut,
       p.date_pret,
       p.date_echeance,
       p.date_retour,
       p.nb_prolongations,
       (p.statut = 'EN_COURS' AND p.date_echeance < current_date) AS en_retard,
       CASE WHEN p.statut = 'EN_COURS'
            THEN greatest(0, current_date - p.date_echeance)
            ELSE 0 END AS jours_retard,
       p.adherent_id,
       a.numero_carte,
       a.nom,
       a.prenom,
       a.email,
       a.type AS type_adherent,
       p.exemplaire_id,
       e.code_exemplaire,
       e.notice_id,
       n.titre,
       p.agent_id,
       p.notes
FROM pret p
JOIN adherent a    ON a.id = p.adherent_id
JOIN exemplaire e  ON e.id = p.exemplaire_id
JOIN notice n      ON n.id = e.notice_id;

CREATE VIEW vue_retard AS
SELECT *
FROM vue_pret
WHERE en_retard
ORDER BY jours_retard DESC, date_echeance;

DROP VIEW IF EXISTS vue_adherent_dossier;
CREATE VIEW vue_adherent_dossier AS
SELECT a.id,
       a.numero_carte,
       a.nom,
       a.prenom,
       a.type,
       a.email,
       a.telephone,
       a.filiere,
       a.date_inscription,
       a.date_validite,
       a.statut,
       fn_quota(a.id)                                   AS quota,
       fn_prets_en_cours(a.id)                          AS prets_en_cours,
       greatest(fn_quota(a.id) - fn_prets_en_cours(a.id), 0) AS quota_restant,
       fn_prets_en_retard(a.id)                         AS prets_en_retard,
       fn_reservations_actives(a.id)                    AS reservations_actives,
       fn_suspension_jusqu_au(a.id)                     AS suspendu_jusqu_au,
       fn_quota(a.id) > fn_prets_en_cours(a.id)
           AND fn_suspension_jusqu_au(a.id) IS NULL
           AND a.date_validite >= current_date
           AND a.statut = 'ACTIF'                       AS peut_emprunter
FROM adherent a;

COMMENT ON VIEW vue_adherent_dossier IS 'Répond en une ligne à la question posée vingt fois par jour : peut-on prêter à ce lecteur ?';

DROP VIEW IF EXISTS vue_file_attente;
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
       e.code_exemplaire,
       CASE WHEN r.statut = 'PRETE'
            THEN greatest(0, extract(epoch FROM (r.date_expiration - now())) / 3600)::integer
            ELSE NULL END AS heures_restantes
FROM reservation r
LEFT JOIN file_active f ON f.id = r.id
JOIN notice n     ON n.id = r.notice_id
JOIN adherent a   ON a.id = r.adherent_id
LEFT JOIN exemplaire e ON e.id = r.exemplaire_id;

DROP VIEW IF EXISTS vue_rotation_notice;
CREATE VIEW vue_rotation_notice AS
SELECT n.id AS notice_id,
       n.titre,
       n.cote,
       count(p.id)                                          AS nb_prets,
       count(p.id) FILTER (WHERE p.date_pret >= current_date - 365) AS nb_prets_12_mois,
       max(p.date_pret)                                     AS dernier_pret
FROM notice n
LEFT JOIN exemplaire e ON e.notice_id = n.id
LEFT JOIN pret p       ON p.exemplaire_id = e.id
GROUP BY n.id;

-- F-STA-04/05. Période inclusive, jours sans mouvement compris.
-- Chaque série est agrégée séparément pour éviter les produits de jointure.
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

-- Top des titres sur une période : une fonction, car la période est un argument.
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

DROP VIEW IF EXISTS vue_kpi;
CREATE VIEW vue_kpi AS
SELECT
    (SELECT count(*) FROM notice WHERE statut = 'ACTIVE')                            AS notices_actives,
    (SELECT count(*) FROM exemplaire WHERE statut NOT IN ('PERDU', 'RETIRE'))        AS exemplaires_fonds,
    (SELECT count(*) FROM adherent WHERE statut = 'ACTIF')                           AS adherents_actifs,
    (SELECT count(*) FROM pret WHERE statut = 'EN_COURS')                            AS prets_en_cours,
    (SELECT count(*) FROM pret WHERE statut = 'EN_COURS' AND date_echeance < current_date) AS prets_en_retard,
    (SELECT count(*) FROM reservation WHERE statut IN ('EN_ATTENTE', 'PRETE'))        AS reservations_actives;

-- =============================================================================
-- 12. PARAMÈTRES (RM-01 à RM-19)
-- =============================================================================

INSERT INTO parametre (cle, valeur, type, description) VALUES
    ('duree_pret_etudiant',            '14',   'DUREE_JOURS', 'RM-01 Durée de prêt pour un étudiant (jours ouvrés)'),
    ('duree_pret_enseignant',          '30',   'DUREE_JOURS', 'RM-02 Durée de prêt pour un enseignant'),
    ('duree_pret_externe',             '14',   'DUREE_JOURS', 'RM-03 Durée de prêt pour un lecteur externe'),
    ('quota_pret_etudiant',            '3',    'ENTIER',      'RM-04 Nombre d''emprunts simultanés — étudiant'),
    ('quota_pret_enseignant',          '6',    'ENTIER',      'RM-05 Nombre d''emprunts simultanés — enseignant'),
    ('quota_pret_externe',             '2',    'ENTIER',      'RM-06 Nombre d''emprunts simultanés — externe'),
    ('prolongations_max',              '1',    'ENTIER',      'RM-07 Nombre de prolongations autorisées par prêt'),
    ('duree_prolongation_jours',       '7',    'DUREE_JOURS', 'RM-07 Durée ajoutée par une prolongation'),
    ('blocage_si_retard',              'true', 'BOOLEEN',     'RM-08 Bloquer tout nouveau prêt si le lecteur a un retard'),
    ('suspension_jours_par_retard',    '1',    'ENTIER',      'RM-09 Jours de suspension par jour de retard'),
    ('suspension_max_jours',           '15',   'ENTIER',      'RM-09 Plafond de la suspension automatique'),
    ('reservations_max',               '3',    'ENTIER',      'RM-10 Réservations simultanées par lecteur'),
    ('reservation_delai_retrait_heures','48',  'ENTIER',      'RM-11 Délai de retrait d''une réservation disponible'),
    ('reservation_bloque_prolongation','true', 'BOOLEEN',     'RM-12 Interdire la prolongation si une réservation existe'),
    ('jours_fermeture_hebdomadaire',   '6,7',  'TEXTE',       'RM-13 Jours de fermeture hebdomadaire (1 = lundi)'),
    ('alerte_echeance_jours',          '3,1',  'TEXTE',       'RM-14 Jours avant échéance où l''alerte est envoyée'),
    ('relance_retard_jours',           '1,7,15','TEXTE',      'RM-15 Jours après retard où une relance est envoyée'),
    ('validite_adhesion_etudiant_jours','365', 'ENTIER',      'RM-16 Durée de validité d''une adhésion étudiante')
ON CONFLICT (cle) DO NOTHING;

COMMENT ON COLUMN parametre.valeur IS 'Toujours du texte : converti par fn_param_int / fn_param_bool / fn_param_texte. Aucune durée ni aucun quota codé en dur ailleurs.';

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

-- =============================================================================
--  ANNEXE A — privilèges (à décommenter après création des rôles applicatifs)
-- =============================================================================
-- CREATE ROLE biblio_api    LOGIN PASSWORD '...';
-- CREATE ROLE biblio_lecture LOGIN PASSWORD '...';
--
-- GRANT SELECT, INSERT, UPDATE ON ALL TABLES IN SCHEMA public TO biblio_api;
-- GRANT USAGE, SELECT ON ALL SEQUENCES IN SCHEMA public TO biblio_api;
-- GRANT EXECUTE ON ALL FUNCTIONS IN SCHEMA public TO biblio_api;
-- REVOKE UPDATE, DELETE ON journal_audit FROM biblio_api;   -- ceinture et bretelles
-- GRANT SELECT ON ALL TABLES IN SCHEMA public TO biblio_lecture;
--
-- =============================================================================
--  ANNEXE B — tâches planifiées (node-cron, §11.5)
-- =============================================================================
--  Chaque matin, 8 h :
--      SELECT fn_alertes_echeances(current_date);
--      SELECT fn_expirer_reservations();
--      SELECT fn_synchroniser_statuts_adherents();
--  Chaque nuit :
--      SELECT fn_generer_suggestions();
--
-- =============================================================================
--  ANNEXE C — exemple d'appel applicatif, du scan au prêt
-- =============================================================================
--  SET LOCAL app.acteur_id = '<uuid du bibliothécaire>';
--  INSERT INTO pret (exemplaire_id, adherent_id, agent_id)
--  VALUES ('<uuid exemplaire>', '<uuid adhérent>', '<uuid agent>')
--  RETURNING *;   -- date_echeance calculée par le trigger
--
--  SELECT fn_enregistrer_retour('EX-000123', '<uuid agent>');  -- retour
--  SELECT fn_prolonger_pret('<uuid pret>', '<uuid agent>');    -- prolongation
--
--  Lecture de la disponibilité :
--  SELECT * FROM vue_notice_disponibilite WHERE id = '<uuid notice>';
--  SELECT * FROM vue_adherent_dossier     WHERE numero_carte = 'C-2026-0142';
-- =============================================================================
