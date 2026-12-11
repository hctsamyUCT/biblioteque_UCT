# Guide pour expliquer la base de données

Ce guide présente le rôle des tables et de leurs colonnes dans le site et dans PostgreSQL. Il donne aussi des exemples pour expliquer les choix d'architecture à l'oral.

**Références :** [`CAHIER_DES_CHARGES.md`](CAHIER_DES_CHARGES.md) §12 (besoins et règles), [`MCD.md`](MCD.md) (relations et décisions de conception), [`database/schema.sql`](database/schema.sql) (implémentation PostgreSQL). Le dépôt d'inspiration est présenté dans [`references/README.md`](references/README.md) ; il inspire le projet mais ne remplace pas son cahier des charges.

## 1. L'idée à retenir

Une **notice** décrit une œuvre et un **exemplaire** décrit une copie physique. Une notice peut donc avoir plusieurs exemplaires. Un prêt concerne toujours une copie physique ; une réservation concerne le titre. Cette séparation permet, par exemple, de prêter une des trois copies d'un livre sans déclarer les deux autres empruntées.

Dans le site, les écrans demandent et affichent les données. L'API vérifie les droits d'accès (RBAC) et les règles métier. PostgreSQL conserve les données, garantit les relations et contraintes, et calcule les informations dérivées via les fonctions et les vues. Une action de prêt ne doit pas être autorisée uniquement par l'interface : le serveur doit aussi la vérifier (`F-CIR-02`, `NF-SEC-02`).

```mermaid
erDiagram
    UTILISATEUR ||--o| ADHERENT : "compte associé"
    NOTICE ||--o{ EXEMPLAIRE : "décrit"
    NOTICE ||--o{ NOTICE_AUTEUR : "auteur"
    AUTEUR ||--o{ NOTICE_AUTEUR : "écrit"
    NOTICE ||--o{ NOTICE_GENRE : "classé"
    GENRE ||--o{ NOTICE_GENRE : "regroupe"
    EXEMPLAIRE ||--o{ PRET : "historique des prêts"
    ADHERENT ||--o{ PRET : "emprunte"
    NOTICE ||--o{ RESERVATION : "titre réservé"
    ADHERENT ||--o{ RESERVATION : "demande"
    ADHERENT ||--o{ SANCTION : "sanctionné"
    ADHERENT ||--o{ NOTIFICATION : "reçoit"
    NOTICE ||--o{ SUGGESTION_ACQUISITION : "suggérée"
```

Les 17 tables se répartissent en trois groupes :

| Groupe | Tables | Fonction |
|---|---|---|
| Catalogue | `notice`, `exemplaire`, `auteur`, `genre`, `notice_auteur`, `notice_genre` | Décrire les livres, leurs copies, leurs auteurs et leurs thèmes |
| Comptes et circulation | `utilisateur`, `adherent`, `pret`, `reservation`, `sanction`, `notification` | Gérer les personnes et les opérations du quotidien |
| Réglages et pilotage | `parametre`, `journal_audit`, `stat_jour`, `jour_fermeture`, `suggestion_acquisition` | Régler les règles, garder une trace et produire des indicateurs |

**Vocabulaire :** PK = clé primaire, l'identifiant unique d'une ligne ; FK = clé étrangère, le lien vers une autre table ; `NULL` = valeur absente lorsqu'elle n'est pas encore connue ou qu'elle ne s'applique pas.

## 2. Tables et colonnes

### `utilisateur` — comptes qui se connectent

Le site l'utilise pour l'authentification et les rôles. Un bibliothécaire peut avoir un compte sans dossier d'emprunt. Un lecteur qui se connecte a un compte relié à son dossier dans `adherent`.

| Colonne | Rôle | Exemple |
|---|---|---|
| `id` (PK, uuid) | Identifiant technique du compte | `6a2…` |
| `email` | Identifiant de connexion, unique sans tenir compte de la casse | `sam@example.fr` |
| `mot_de_passe_hash` | Empreinte Argon2id ; jamais le mot de passe lui-même | `$argon2id$…` |
| `role` | Permissions générales dans l'application | `BIBLIOTHECAIRE` |
| `statut` | Autorise ou bloque le compte | `ACTIF` |
| `mfa_actif` | Indique si l'authentification multifacteur est activée | `true` |
| `derniere_connexion` | Dernière connexion connue ; peut être vide | `2026-12-10 09:00+01` |
| `cree_le` | Date de création technique | `2026-09-01 10:00+02` |
| `modifie_le` | Date de dernière modification | `2026-12-10 09:00+01` |

### `adherent` — dossier qui porte les droits d'emprunt

L'adhérent est une personne inscrite, pas nécessairement un compte connecté. Son type détermine les quotas et durées lus dans `parametre`. Les prêts et réservations se rattachent à cette table.

| Colonne | Rôle | Exemple |
|---|---|---|
| `id` (PK, uuid) | Identifiant technique du dossier | `d81…` |
| `numero_carte` | Numéro unique scanné au comptoir | `C-2026-0142` |
| `nom`, `prenom` | Identité affichée par le personnel | `Houchat`, `Samy` |
| `type` | Catégorie qui détermine les règles de prêt | `ETUDIANT` |
| `email` | Adresse de contact pour les notifications | `samy@example.fr` |
| `telephone` | Numéro facultatif pour les relances prévues | `0600000000` |
| `filiere` | Filière facultative, utile aux statistiques | `Science des données` |
| `date_inscription` | Début de l'adhésion | `2026-09-01` |
| `date_validite` | Fin des droits d'adhésion | `2027-08-31` |
| `statut` | État administratif du dossier | `ACTIF` |
| `utilisateur_id` (FK, unique, nullable) | Compte de connexion lié, s'il existe | UUID du compte |
| `anonymise_le` | Date de l'anonymisation RGPD, si elle a eu lieu | `NULL` |
| `cree_le` | Date de création technique | `2026-09-01 10:00+02` |
| `modifie_le` | Date de dernière modification | `2026-12-10 09:00+01` |

Le quota et le nombre de prêts en cours ne sont pas des colonnes : ils sont lus/calculés pour éviter qu'un compteur devienne faux (`RM-04` à `RM-06`).

### `notice` — description d'un titre

Elle alimente le catalogue public et les recherches. Elle ne contient pas le nombre de copies disponibles : ce nombre est calculé à partir des exemplaires et des prêts.

| Colonne | Rôle | Exemple |
|---|---|---|
| `id` (PK, uuid) | Identifiant de la notice | `n12…` |
| `isbn` | ISBN facultatif, unique et validé s'il est fourni | `9782070408504` |
| `titre` | Titre recherché et affiché | `Les Misérables` |
| `sous_titre` | Précision facultative du titre | `Tome I` |
| `editeur` | Maison d'édition | `Gallimard` |
| `annee` | Année de publication | `1862` |
| `langue` | Langue du document | `fr` |
| `resume` | Résumé affichable et indexé pour la recherche | `Jean Valjean…` |
| `cote` | Référence de classement/catalogue si utilisée | `843 HUG` |
| `couverture_url` | URL facultative de la couverture | `https://…` |
| `statut` | Archivage logique de la notice | `ACTIVE` |
| `recherche` | Vecteur plein texte calculé pour la recherche rapide | Généré par trigger |
| `cree_le` | Date de création | `2026-09-01 10:00+02` |
| `modifie_le` | Date de dernière modification | `2026-12-10 09:00+01` |

### `exemplaire` — copie physique d'une notice

Chaque copie possède son propre code-barres et peut être située ou dans un état différent. La colonne `statut` décrit uniquement l'état physique. Un prêt ouvert ou une réservation ne change pas cette colonne : la disponibilité est calculée (`RM-02`, `RM-18`).

| Colonne | Rôle | Exemple |
|---|---|---|
| `id` (PK, uuid) | Identifiant technique de la copie | `e50…` |
| `code_barre` | Code unique scanné pour le prêt ou le retour | `EX-0002` |
| `notice_id` (FK) | Titre décrit par cette copie | UUID de la notice |
| `statut` | État physique : `DISPONIBLE`, `EN_REPARATION`, `EN_TRANSFERT`, `PERDU` ou `RETIRE` | `DISPONIBLE` |
| `etat` | Usure matérielle, distincte du statut de circulation | `BON` |
| `localisation` | Rayon ou étagère de cette copie | `A3-02` |
| `date_acquisition` | Date d'entrée au fonds | `2026-09-01` |
| `prix` | Valeur de remplacement facultative | `18.50` |
| `cree_le` | Date de création de la ligne | `2026-09-01 10:00+02` |
| `modifie_le` | Date de dernière modification | `2026-12-10 09:00+01` |

### `auteur` — référentiel des auteurs

Évite de recopier le même auteur dans chaque notice. La recherche d'un auteur peut alors retrouver plusieurs titres.

| Colonne | Rôle | Exemple |
|---|---|---|
| `id` (PK, uuid) | Identifiant de l'auteur | `a91…` |
| `nom` | Nom de famille, utilisé avec le prénom pour éviter les doublons | `Hugo` |
| `prenom` | Prénom facultatif | `Victor` |
| `nationalite` | Nationalité facultative | `Française` |
| `cree_le` | Date d'ajout au référentiel | `2026-09-01 10:00+02` |

### `genre` — référentiel des thèmes

| Colonne | Rôle | Exemple |
|---|---|---|
| `id` (PK, uuid) | Identifiant du genre | `g33…` |
| `libelle` | Nom unique affiché et filtrable | `Roman historique` |
| `code_dewey` | Classement Dewey facultatif | `843` |
| `cree_le` | Date d'ajout du genre | `2026-09-01 10:00+02` |

### `notice_auteur` — association entre notices et auteurs

Une notice peut avoir plusieurs auteurs et un auteur peut signer plusieurs notices. Cette table résout la relation plusieurs-à-plusieurs.

| Colonne | Rôle | Exemple |
|---|---|---|
| `notice_id` (PK/FK) | Notice concernée | UUID de *Les Misérables* |
| `auteur_id` (PK/FK) | Auteur associé | UUID de Victor Hugo |
| `ordre` | Ordre d'affichage des auteurs, à partir de 1 | `1` |

### `notice_genre` — association entre notices et genres

| Colonne | Rôle | Exemple |
|---|---|---|
| `notice_id` (PK/FK) | Notice classée | UUID du titre |
| `genre_id` (PK/FK) | Genre associé | UUID de `Roman historique` |

La paire est la clé primaire : le même genre ne peut pas être associé deux fois à la même notice.

### `pret` — historique des emprunts

Cette table répond à « qui a emprunté quelle copie, quand et jusqu'à quand ? ». Un index partiel garantit qu'une copie ne possède pas deux prêts `EN_COURS`. Le retard est calculé depuis l'échéance, jamais enregistré comme statut (`RM-09`).

| Colonne | Rôle | Exemple |
|---|---|---|
| `id` (PK, uuid) | Identifiant du prêt | `p77…` |
| `exemplaire_id` (FK) | Copie physique prêtée | UUID de `EX-0002` |
| `adherent_id` (FK) | Lecteur emprunteur | UUID du dossier |
| `date_pret` | Date de départ | `2026-12-01` |
| `date_echeance` | Date limite calculée selon le type et les règles | `2026-12-22` |
| `date_retour` | Date du retour ; vide tant que le prêt est ouvert | `NULL` |
| `nb_prolongations` | Nombre de prolongations déjà accordées | `0` |
| `agent_id` (FK, nullable) | Compte du personnel qui a enregistré l'opération | UUID du bibliothécaire |
| `statut` | `EN_COURS`, `TERMINE` ou `PERDU` ; pas de `EN_RETARD` | `EN_COURS` |
| `notes` | Commentaire facultatif utile au suivi | `Retour au comptoir` |
| `cree_le` | Horodatage de création | `2026-12-01 14:10+01` |
| `modifie_le` | Horodatage de la dernière modification | `2026-12-01 14:10+01` |

### `reservation` — demandes d'un titre

Le lecteur réserve une notice, puis le système affecte une copie quand elle est libre. Les réservations actives sont servies en FIFO selon `date_demande`, puis `id`.

| Colonne | Rôle | Exemple |
|---|---|---|
| `id` (PK, uuid) | Identifiant de la réservation | `r24…` |
| `notice_id` (FK) | Titre demandé | UUID de *Les Misérables* |
| `adherent_id` (FK) | Lecteur qui attend | UUID du dossier |
| `date_demande` | Horodatage qui détermine l'ordre FIFO | `2026-12-02 09:15+01` |
| `statut` | Étape : `EN_ATTENTE`, `PRETE`, `RETIREE`, `EXPIREE` ou `ANNULEE` | `EN_ATTENTE` |
| `date_expiration` | Fin du délai de retrait après mise à disposition | `2026-12-04 09:15+01` |
| `exemplaire_id` (FK, nullable) | Copie mise de côté lorsque la réservation est `PRETE` | UUID de `EX-0002` |
| `cree_le` | Date de création technique | `2026-12-02 09:15+01` |
| `modifie_le` | Date de dernière modification | `2026-12-02 09:15+01` |

`rang` a été retiré : c'était une valeur recalculée et réécrite en cascade à chaque sortie de file. Le rang visible est calculé par la vue `vue_file_attente`.

### `sanction` — suspensions et décisions liées à un incident

La durée est issue des paramètres, par exemple `RM-09` (un jour par jour de retard, plafonné). La table garde la raison et la période de suspension.

| Colonne | Rôle | Exemple |
|---|---|---|
| `id` (PK, uuid) | Identifiant de la sanction | `s02…` |
| `adherent_id` (FK) | Dossier concerné | UUID de l'adhérent |
| `pret_id` (FK, nullable) | Prêt à l'origine de la sanction, s'il y en a un | UUID du prêt |
| `type` | Origine : retard, abus, perte ou autre | `RETARD` |
| `motif` | Explication affichable | `Retard de 3 jours` |
| `date_debut` | Début d'application | `2026-12-10` |
| `date_fin` | Fin calculée ou décidée | `2026-12-13` |
| `levee_par` (FK, nullable) | Compte de l'administrateur qui a levé la sanction | UUID de l'admin |
| `cree_le` | Date de création de la sanction | `2026-12-10 08:00+01` |

### `notification` — historique des messages

Elle trace les notifications envoyées ou à envoyer et évite les doublons d'alertes quotidiennes (`RM-19`).

| Colonne | Rôle | Exemple |
|---|---|---|
| `id` (PK, uuid) | Identifiant de notification | `m72…` |
| `adherent_id` (FK) | Destinataire | UUID du dossier |
| `pret_id` (FK, nullable) | Prêt déclencheur, s'il y en a un | UUID du prêt |
| `reservation_id` (FK, nullable) | Réservation concernée, s'il y en a une | UUID de la réservation |
| `type` | Événement : alerte d'échéance, réservation disponible, etc. | `ALERTE_J1` |
| `canal` | Moyen d'envoi | `EMAIL` |
| `statut_envoi` | Suivi technique de l'envoi | `ENVOYE` |
| `date_envoi` | Horodatage de mise en file ou d'envoi | `2026-12-21 08:00+01` |
| `jour_envoi` | Jour calculé dans le fuseau Europe/Paris pour l'anti-doublon | `2026-12-21` |
| `contenu` | Copie du texte envoyé, facultative | `Votre prêt arrive à échéance…` |
| `cree_le` | Horodatage de création | `2026-12-21 08:00+01` |

### `parametre` — règles modifiables sans redéploiement

| Colonne | Rôle | Exemple |
|---|---|---|
| `cle` (PK) | Nom stable du réglage | `duree_pret_etudiant` |
| `valeur` | Valeur conservée en texte puis convertie selon le type | `21` |
| `type` | Manière d'interpréter la valeur | `DUREE_JOURS` |
| `description` | Explication présentée à l'administrateur | `Durée d'un prêt étudiant` |
| `modifie_par` (FK, nullable) | Administrateur ayant modifié le réglage | UUID du compte |
| `modifie_le` | Date de dernière modification | `2026-12-01 10:00+01` |

Les durées, quotas et délais ne sont pas dispersés dans les tables ou codés en dur : les fonctions les lisent ici (`F-ADM-03`, `RM-01` à `RM-19`).

### `journal_audit` — journal append-only

Cette table permet à l'administration de savoir qui a fait quoi, sur quelle donnée et à quel moment. Elle est en ajout seulement : les entrées ne sont pas modifiées ni supprimées.

| Colonne | Rôle | Exemple |
|---|---|---|
| `id` (PK, bigserial) | Numéro chronologique du journal | `1042` |
| `acteur_id` (FK, nullable) | Compte ayant réalisé l'action ; vide pour une tâche système | UUID du compte |
| `action` | Opération effectuée | `CREATION_PRET` |
| `entite` | Type d'objet concerné | `pret` |
| `entite_id` | Identifiant de l'objet concerné, si disponible | UUID du prêt |
| `valeur_avant` | État avant modification, en JSON | `NULL` |
| `valeur_apres` | État après modification, en JSON | `{"statut":"EN_COURS"}` |
| `ip` | Adresse réseau d'origine, si disponible | `192.0.2.10` |
| `horodatage` | Date de l'événement | `2026-12-01 14:10+01` |

### `stat_jour` — agrégats pour le tableau de bord

Le tableau de bord lit ces totaux journaliers au lieu de recalculer tous les prêts historiques pour chaque affichage. C'est une table d'agrégats délibérée pour les KPI (`§13`, `NF-PERF-01`).

| Colonne | Rôle | Exemple |
|---|---|---|
| `jour` (PK) | Jour auquel se rapporte l'agrégat | `2026-12-10` |
| `nb_prets` | Prêts enregistrés ce jour-là | `42` |
| `nb_retours` | Retours enregistrés ce jour-là | `35` |
| `nb_retards` | Prêts en retard à la fin de ce jour (stock) | `8` |
| `nb_adherents_actifs` | Adhérents actifs comptés ce jour-là | `1200` |
| `nb_reservations` | Réservations comptées ce jour-là | `14` |
| `maj_le` | Dernière actualisation des statistiques | `2026-12-11 02:00+01` |

### `jour_fermeture` — calendrier des jours fermés

La fonction de calcul des échéances l'utilise pour ne pas fixer un retour un jour de fermeture (`RM-13`).

| Colonne | Rôle | Exemple |
|---|---|---|
| `jour` (PK) | Date de fermeture | `2027-01-01` |
| `libelle` | Motif lisible | `Jour de l'An` |

### `suggestion_acquisition` — propositions d'achat

Le système peut proposer un achat lorsqu'un titre est très demandé et qu'aucune copie n'est disponible (`F-INN-03`).

| Colonne | Rôle | Exemple |
|---|---|---|
| `id` (PK, uuid) | Identifiant de la suggestion | `ac4…` |
| `notice_id` (FK) | Titre concerné | UUID de la notice |
| `motif` | Raison de la proposition | `Demande supérieure au fonds disponible` |
| `nb_reservations` | Nombre observé lors de la création de la suggestion | `4` |
| `statut` | Suivi du traitement | `NOUVELLE` |
| `traite_par` (FK, nullable) | Compte ayant traité la proposition | UUID du bibliothécaire |
| `traite_le` | Date de traitement ; vide tant qu'elle est ouverte | `NULL` |
| `cree_le` | Date de création de la suggestion | `2026-12-10 02:00+01` |

## 3. Exemples simples à présenter

### Pourquoi séparer `notice` et `exemplaire` ?

La notice `Les Misérables` possède les exemplaires `EX-0001`, `EX-0002` et `EX-0003`. Si `EX-0002` est prêté, une ligne `pret` ouverte pointe vers cet exemplaire. Les deux autres copies restent indépendantes. Le site peut consulter `vue_notice_disponibilite` pour afficher le nombre de copies disponibles.

```sql
SELECT titre, nb_exemplaires, nb_disponibles, nb_empruntes
FROM vue_notice_disponibilite
WHERE isbn = '9782070408504';
```

### Pourquoi la disponibilité n'est-elle pas un compteur ?

Une copie est prêtable si son état physique est `DISPONIBLE`, si aucun prêt `EN_COURS` ne la concerne et si aucune réservation `PRETE` ne lui est affectée. PostgreSQL évalue ces faits dans `fn_exemplaire_disponible`. Une écriture ratée ne peut donc pas laisser un compteur permanent à une mauvaise valeur.

### Comment le site affiche-t-il le rang de réservation ?

Le rang est calculé par `vue_file_attente` à partir de `date_demande`, puis de l'identifiant pour départager les demandes ayant la même date. Quand la première réservation est retirée ou expirée, les autres rangs se recalculent à la lecture : il n'y a pas de mises à jour en cascade en base.

## 4. Choix de performance et colonnes conservées

- **Moins de données dupliquées :** `reservation.rang` a été retiré. Il était dérivable de l'ordre des demandes et nécessitait des écritures en chaîne à chaque sortie de file.
- **Un état par source de vérité :** les valeurs d'état `EMPRUNTE` et `RESERVE` ont été retirées de l'énumération du statut d'exemplaire. Le prêt est dans `pret`, la réservation dans `reservation`, l'état physique reste dans `exemplaire`.
- **Index ciblés :** ISBN, code-barres, prêts actifs, échéances et file FIFO disposent d'index adaptés. L'index partiel des réservations par exemplaire accélère la vérification des copies mises de côté.
- **Recherche catalogue :** `notice.recherche` est un vecteur plein texte maintenu par trigger. Il évite de parcourir chaque résumé caractère par caractère.
- **Tableau de bord :** `stat_jour` est un agrégat pré-calculé, conservé parce qu'il réduit le coût des KPI. Contrairement à un compteur de disponibilité, il représente une photographie datée et peut être recalculé.
- **Historique :** prêts, notifications et journal ne sont pas supprimés pour économiser quelques lignes ; ils sont nécessaires à l'historique, à l'audit et aux statistiques.
- **RGPD :** seules les données utiles sont prévues ; l'anonymisation d'un adhérent conserve l'historique sans conserver son identité (`NF-RGPD-01`).

Les index sont choisis selon les recherches fréquentes et les contraintes d'unicité. Un index accélère certaines lectures, mais consomme de l'espace et ajoute du travail aux écritures ; il ne faut donc pas en ajouter « partout ».

| Tables | Index ou contrainte d'accès | Ce que cela accélère ou garantit |
|---|---|---|
| `utilisateur` | Unicité sur `lower(email)` | Connexion sans doublons d'adresse selon la casse |
| `adherent` | Carte unique, email normalisé unique, index `(nom, prenom)` | Scan carte et recherche au comptoir |
| `notice` | ISBN unique partiel, titre normalisé, GIN sur `recherche` | Anti-doublon et recherche catalogue plein texte (`F-CAT-04`) |
| `auteur`, `genre` | Identité d'auteur et libellé de genre uniques | Évite les doublons de référentiels |
| `notice_auteur`, `notice_genre` | PK composite + index inversé sur l'autre clé | Naviguer de la notice vers son auteur/genre, et inversement |
| `exemplaire` | Code-barres unique, index sur `notice_id` | Scan au comptoir et liste des copies d'un titre |
| `pret` | Unicité partielle du prêt actif par copie, `(adherent_id, statut)`, échéance active | Éligibilité, quota, retards et alertes (`F-CIR-02`) |
| `reservation` | Unicité des demandes actives, FIFO par notice/date/id, index des exemplaires `PRETE` | File d'attente et détection rapide d'une copie mise de côté |
| `sanction`, `notification` | Adhérent/date de fin ; anti-doublon de notification par prêt/type/jour | Dossier d'adhérent, suspensions et alertes idempotentes (`RM-19`) |
| `journal_audit` | Entité/horodatage et acteur/horodatage | Consultation de l'historique |
| `suggestion_acquisition` | Statut/date de création | Liste des propositions à traiter |
| `parametre`, `stat_jour`, `jour_fermeture` | Clés primaires (`cle`, `jour`) | Lecture directe d'un paramètre, d'un jour agrégé ou d'une fermeture |

Le GIN est utile lorsque la requête de recherche utilise le vecteur `notice.recherche` avec l'opérateur plein texte PostgreSQL `@@`. Il ne remplace pas l'index ISBN, ni les recherches de nom d'auteur.

La migration versionnée [`database/migrations/001_remove_derived_circulation_state.sql`](database/migrations/001_remove_derived_circulation_state.sql) applique ces changements à une base existante. Elle n'a pas été exécutée sur une base de données dans le cadre de ce travail.
