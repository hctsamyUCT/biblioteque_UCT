# Comprendre la base de données de la bibliothèque

Pour suivre les tables avec une histoire et des exemples de lignes, lire le [guide de révision UCT](GUIDE_REVISION_UCT.md).

Ce guide raconte **ce que la base enregistre réellement quand une personne utilise le site** :
qui se connecte, comment un livre entre au catalogue, ce qui se passe au prêt et au retour, et à
quoi servent les 17 tables. Chaque colonne est expliquée avec un exemple et sa raison d'exister.

Les données d'exemple (noms, cartes, codes-barres, dates) sont fictives. Les règles officielles
viennent du [`CAHIER_DES_CHARGES.md`](CAHIER_DES_CHARGES.md), en particulier les sections 4, 7,
8, 9, 11 et 12. Le modèle relationnel est détaillé dans [`MCD.md`](MCD.md) et son état
implémenté est dans [`database/schema.sql`](database/schema.sql). Si un exemple ou le schéma
technique contredit le cahier des charges, **le cahier des charges fait foi**.

## 1. Les mots à connaître avant de lire les tables

- **Compte (`utilisateur`)** : identifiants qui permettent de se connecter et rôle d'accès.
- **Adhérent (`adherent`)** : dossier qui autorise une personne à emprunter. Un compte du
  personnel n'a pas besoin d'être un adhérent.
- **Notice (`notice`)** : fiche descriptive d'un titre, par exemple *Les Misérables*.
- **Exemplaire (`exemplaire`)** : une copie physique de ce titre, avec un code unique que le personnel peut saisir ou lire en scannant l’étiquette.
- **Prêt (`pret`)** : l'historique d'une copie confiée à un adhérent.
- **Réservation (`reservation`)** : une demande sur un titre, pas sur une copie précise.

Une ligne de table décrit donc un fait différent. Par exemple, trois copies de *Les Misérables*
correspondent à **une notice et trois exemplaires**. Si l'une est empruntée, seule sa copie est
concernée ; les deux autres peuvent rester disponibles.

```mermaid
erDiagram
    UTILISATEUR ||--o| ADHERENT : "compte lecteur facultatif"
    NOTICE ||--o{ EXEMPLAIRE : "décrit les copies"
    NOTICE ||--o{ NOTICE_AUTEUR : "a"
    AUTEUR ||--o{ NOTICE_AUTEUR : "signe"
    NOTICE ||--o{ NOTICE_GENRE : "est classée"
    GENRE ||--o{ NOTICE_GENRE : "classe"
    ADHERENT ||--o{ PRET : "emprunte"
    EXEMPLAIRE ||--o{ PRET : "est prêté au fil du temps"
    ADHERENT ||--o{ RESERVATION : "demande"
    NOTICE ||--o{ RESERVATION : "est réservée"
    ADHERENT ||--o{ SANCTION : "peut recevoir"
    ADHERENT ||--o{ NOTIFICATION : "reçoit"
    PRET ||--o{ NOTIFICATION : "peut déclencher"
    NOTICE ||--o{ SUGGESTION_ACQUISITION : "peut faire l'objet"
```

### Ce qui est saisi, calculé ou généré

| Origine | Exemples | Qui s'en occupe ? |
|---|---|---|
| Saisi à l'écran ou importé | Nom, titre, rayon, motif | Bibliothécaire, administrateur ou processus d'import |
| Calculé à partir d'autres lignes | Copies disponibles, quota restant, retard, rang dans la file | L'API et les vues/fonctions PostgreSQL |
| Généré automatiquement | UUID, date de création, date d'envoi locale | PostgreSQL |
| Conservé comme historique | Prêt, retour, notification, action d'administration | Le système ; l’historique reste disponible au personnel habilité |

La disponibilité **n'est pas un nombre que quelqu'un met à jour à la main**. Elle se déduit de
l'état physique de l'exemplaire, des prêts actifs et des réservations qui lui sont affectées
(voir le vocabulaire du §5.1 et la règle `RM-18`).

## 2. Un exemple complet : de la première visite au retour

Prenons une étudiante fictive, Lina Martin, qui emprunte *Les Misérables*. Le scénario illustre
les tables et les relations ; les dates et identifiants ne sont pas des données réelles.

### Étape A — la bibliothèque prépare le catalogue

1. Une bibliothécaire crée **une ligne `notice`** pour *Les Misérables* : titre, ISBN, éditeur,
   année, résumé, langue et cote.
2. Le système recherche Victor Hugo dans `auteur`. S'il n'existe pas, il le crée. La relation
   entre l'auteur et le titre va dans `notice_auteur`. Le genre « Roman » va dans `genre`, et
   l'association du titre à ce genre dans `notice_genre`.
3. La bibliothécaire reçoit trois copies. Elle crée **trois lignes `exemplaire`**, avec les codes
   `EX-0001`, `EX-0002` et `EX-0003`, chacune reliée à la même notice. Chaque copie peut avoir son
   propre état et son propre rayon.
4. Le catalogue peut maintenant afficher le titre et calculer combien de ces copies sont
   prêtable à cet instant.

### Étape B — l'adhérente est inscrite et se connecte

1. Le personnel inscrit Lina. Le serveur génère son numéro de bibliothèque et crée son dossier `adherent`, avec son identité, sa catégorie `ETUDIANT`, ses coordonnées et la date de validité.
2. Dans le parcours prévu, le serveur crée en même temps le compte lecteur `utilisateur`, avec la même adresse e-mail. Il lie le dossier au compte par `adherent.utilisateur_id` et déclenche l’envoi du lien d’activation après l’inscription.
3. Lina clique sur le lien, choisit son mot de passe et peut se connecter. À la connexion, le serveur vérifie l’adresse e-mail, le mot de passe grâce à sa version protégée, le rôle et l’état du compte. Il actualise ensuite `derniere_connexion`.

Le bibliothécaire peut enregistrer un prêt avec son propre compte avant que Lina active le sien. La génération du numéro, la création liée du compte et l’envoi du lien font partie du parcours à intégrer dans l’application. [Exemple complet](GUIDE_REVISION_UCT.md#1-inscrire-lina-et-lui-ouvrir-le-portail)

### Étape C — le prêt au comptoir

1. La bibliothécaire scanne la carte de Lina : le site retrouve `adherent` par `numero_carte`.
2. Avant de créer quoi que ce soit, l'API lit son statut, sa validité, ses sanctions, ses prêts
   ouverts et les règles de `parametre`. Elle vérifie aussi l'exemplaire scanné. Les contrôles
   d'éligibilité se font dans l'ordre défini au §7.3 du cahier.
3. Si Lina est éligible et si `EX-0002` peut être prêté, le système crée **une ligne `pret`** :
   qui emprunte, quelle copie, la date du prêt, l'échéance calculée et le compte de l'agent.
4. Un enregistrement `journal_audit` garde la trace de l'opération. Le nombre de prêts actifs de
   Lina et la disponibilité du titre sont recalculés à partir des lignes existantes : aucun
   compteur n'est décrémenté.
5. Si le prêt déclenche un message (par exemple un reçu), le suivi de ce message appartient à
   `notification`.

La durée et le quota de Lina viennent de `parametre` selon son type. Le cahier donne par défaut
14 jours et un quota de 3 prêts simultanés pour une étudiante (`RM-01`, `RM-04`). Le calcul
effectif de la date tient compte du calendrier d'ouverture (`RM-13`) ; le personnel ne saisit pas
un statut « en retard » et ne décide pas lui-même de la durée.

### Étape D — retour, réservation ou retard

1. Au retour, le personnel scanne seulement `EX-0002`. Le système retrouve son prêt `EN_COURS`,
   remplit `date_retour`, puis passe le prêt à `TERMINE`.
2. Si quelqu'un attend ce titre, la première réservation de la file est reliée à cet exemplaire,
   passe à `PRETE` et reçoit une date limite de retrait. La notification correspondante est
   tracée.
3. S'il n'y a pas de réservation, la copie redevient prêtable parce qu'aucun prêt actif ne la
   concerne, à condition que son état physique soit `DISPONIBLE`.
4. Si le retour est tardif, le retard est déduit de `date_echeance` et `date_retour`. Une
   suspension peut être inscrite dans `sanction`, selon `parametre` et `RM-09`.
5. Les statistiques agrégées sont actualisées dans `stat_jour`. Un administrateur peut consulter
   la décision et son auteur dans `journal_audit`.

```text
AVANT : notice Les Misérables → exemplaire EX-0002 → prêt EN_COURS → Lina
RETOUR : même ligne pret mise à jour → date_retour renseignée, statut TERMINE
APRÈS : soit EX-0002 est prêtable, soit il est affecté à la réservation suivante
```

## 3. Comprendre les colonnes d'identification et de catalogue

Dans les tableaux, **PK** signifie clé primaire (identifie une ligne), **FK** clé étrangère
(pointe vers une ligne liée) et **nullable** signifie que la valeur peut être vide. Les valeurs
comme `UUID notice` représentent un identifiant généré, pas un texte que l'employé doit saisir.

### `utilisateur` — le compte qui ouvre une session

Un membre du personnel a un compte sans être nécessairement adhérent. Dans le parcours prévu, le compte lecteur de Lina est relié à son dossier dès son inscription.

| Colonne | Exemple | Pourquoi elle existe |
|---|---|---|
| `id` (PK) | UUID généré | Identifie le compte dans les FK et les journaux. |
| `email` | `lina@example.invalid` | Identifiant de connexion ; unique sans distinguer majuscules/minuscules. |
| `mot_de_passe_hash` | Version protégée avec Argon2id | Permet au serveur de vérifier le mot de passe saisi. |
| `role` | `LECTEUR` ou `BIBLIOTHECAIRE` | Permet au serveur d'appliquer les permissions (`NF-SEC-02`). |
| `statut` | `ACTIF` | Permet de désactiver ou verrouiller un compte sans le supprimer. |
| `derniere_connexion` | `2026-12-01 09:00+01` | Affiche la dernière connexion et aide à repérer une activité anormale. |
| `cree_le` | Horodatage généré | Date de création du compte. |
| `modifie_le` | Horodatage généré/actualisé | Date de la dernière modification du compte. |

**Pourquoi ne pas mettre les prêts dans cette table ?** Les permissions de connexion et les
droits d'emprunt ne sont pas les mêmes : les prêts pointent vers `adherent`, tandis que les
actions du personnel pointent vers `utilisateur`.

### `adherent` — le dossier et les droits d'emprunt

Cette table sert à inscrire une personne, retrouver son dossier au comptoir et savoir quelles
règles lui appliquer. Elle ne contient ni compteur de prêts ni quota fixe : ceux-ci se calculent.

| Colonne | Exemple | Pourquoi elle existe |
|---|---|---|
| `id` (PK) | UUID généré | Identifiant interne utilisé par les prêts, réservations et sanctions. |
| `numero_carte` | `C-2026-0142` | Numéro propre à la bibliothèque, attribué à l’inscription pour retrouver le dossier. |
| `nom` | `Martin` | Distinguer et rechercher le dossier au comptoir. |
| `prenom` | `Lina` | Présenter et distinguer le dossier. |
| `type` | `ETUDIANT` | Choisir le quota et la durée associés dans `parametre`. |
| `email` | `lina@example.invalid` | Adresse de contact. L’application remplit les deux tables avec la même adresse. |
| `telephone` (nullable) | `0600000000` | Moyen de contact facultatif pour les relances prévues. |
| `filiere` (nullable) | `Science des données` | Permettre les statistiques par filière sans créer une table dédiée. |
| `date_inscription` | `2026-09-01` | Savoir quand l'adhésion a commencé. |
| `date_validite` | `2027-08-31` | Refuser un nouveau prêt si l'adhésion est expirée et déclencher les alertes. |
| `statut` | `ACTIF` | Distinguer dossier actif, suspendu, inactif ou expiré. La sanction est la source de vérité d'une suspension ; ce statut sert aussi à l'affichage. |
| `utilisateur_id` (FK, unique, nullable) | UUID du compte de Lina | Relie le dossier au compte dès l’inscription dans le parcours prévu. Le schéma actuel accepte encore un lien vide. |
| `cree_le` | Horodatage généré | Date technique de création du dossier. |
| `modifie_le` | Horodatage généré/actualisé | Date de dernière modification du dossier. |

**Exemple :** le serveur crée le dossier et le compte de Lina ensemble. Le dossier peut déjà servir au comptoir pendant que Lina attend d’activer son accès en ligne. Les prêts restent reliés au dossier dans `adherent`.

### `notice` — une fiche de titre, pas une copie

La notice alimente la recherche du catalogue. On peut créer la fiche avant d'avoir reçu des
copies ; leur arrivée créera des lignes `exemplaire`.

| Colonne | Exemple | Pourquoi elle existe |
|---|---|---|
| `id` (PK) | UUID généré | Identifie la fiche et sert de cible aux exemplaires, auteurs, genres et réservations. |
| `isbn` (nullable) | `9782070408504` | Identifier et dédoublonner le titre si un ISBN existe. |
| `titre` | `Les Misérables` | Texte principal affiché et recherché. |
| `sous_titre` (nullable) | `Tome I` | Distinguer les volumes ou précisions de titre. |
| `editeur` (nullable) | `Gallimard` | Afficher et filtrer le catalogue. |
| `annee` (nullable) | `1862` | Décrire l'édition et permettre les filtres par année. |
| `langue` | `fr` | Filtrer les documents par langue. |
| `resume` (nullable) | `Jean Valjean…` | Présenter le document et contribuer à la recherche plein texte. |
| `cote` (nullable) | `843 HUG` | Donner le repère de classement utilisé pour trouver le document. |
| `couverture_url` (nullable) | URL d'une couverture | Afficher une image si une adresse de couverture est disponible. |
| `statut` | `ACTIVE` | Masquer du catalogue une fiche archivée sans effacer son historique. |
| `recherche` | Vecteur généré par trigger | Accélérer la recherche plein texte ; l'application ne le remplit pas à la main. |
| `cree_le` | Horodatage généré | Date de création de la fiche. |
| `modifie_le` | Horodatage généré/actualisé | Date de la dernière modification bibliographique. |

**À ne pas ajouter :** `nombre_disponible`. La disponibilité change à chaque prêt, retour,
remise en état et réservation ; elle est calculée depuis les tables concernées.

### `exemplaire` — une copie matérielle

Un exemplaire correspond à un objet qu'on peut scanner, prêter, réparer, déclarer perdu ou
localiser. Une notice peut donc avoir plusieurs exemplaires.

| Colonne | Exemple | Pourquoi elle existe |
|---|---|---|
| `id` (PK) | UUID généré | Identifiant interne référencé par les prêts et les réservations servies. |
| `code_exemplaire` | `EX-0002` | Code unique de la copie. Le personnel peut le saisir ou le lire avec le scanner. |
| `notice_id` (FK) | UUID de *Les Misérables* | Dire de quel titre cette copie est une version physique. |
| `statut` | `DISPONIBLE` | Décrire l'état physique suivi pour la copie : disponible, à remettre en état, en transfert, perdu ou retiré. Un prêt ou une réservation ne modifie pas cette colonne ; ce n'est pas le statut « emprunté ». |
| `etat` | `BON` | Décrire l'usure matérielle, indépendamment de la circulation. |
| `localisation` (nullable) | `A3-02` | Indiquer le rayon ou l'étagère où chercher cette copie. |
| `date_acquisition` (nullable) | `2026-09-01` | Connaître l'ancienneté de la copie dans le fonds. |
| `prix` (nullable) | `18.50` | Conserver une valeur de remplacement éventuelle, notamment en cas de perte. |
| `cree_le` | Horodatage généré | Date d'ajout de cette copie dans la base. |
| `modifie_le` | Horodatage généré/actualisé | Tracer sa dernière mise à jour. |

## 4. Comprendre les tables de description du catalogue

### `auteur` — une fiche réutilisable d'auteur

On crée Victor Hugo une fois et on peut le relier à plusieurs notices. Sans ce référentiel, le
nom serait recopié différemment dans chaque titre et une recherche d'auteur serait moins fiable.

| Colonne | Exemple | Pourquoi elle existe |
|---|---|---|
| `id` (PK) | UUID généré | Identifiant utilisé dans les associations avec les notices. |
| `nom` | `Hugo` | Nom de famille servant à identifier et rechercher l'auteur. |
| `prenom` (nullable) | `Victor` | Distinguer les auteurs et afficher leur nom complet. |
| `nationalite` (nullable) | `Française` | Information bibliographique facultative. |
| `cree_le` | Horodatage généré | Savoir quand la fiche de référence a été créée. |

### `genre` — vocabulaire commun des thèmes

Le genre « Roman historique » est enregistré une fois, puis associé aux notices concernées.
Cela évite des variantes comme « roman historique », « Romans historiques » et « historique ». Si la bibliothèque utilise Dewey pour ranger ses livres, le code correspondant peut figurer dans la cote de la notice, par exemple `843 HUG`.

| Colonne | Exemple | Pourquoi elle existe |
|---|---|---|
| `id` (PK) | UUID généré | Identifiant utilisé dans les associations avec les notices. |
| `libelle` | `Roman` | Nom affiché et utilisé pour filtrer le catalogue ; unique. |
| `cree_le` | Horodatage généré | Date d'ajout de ce terme au référentiel. |

### `notice_auteur` — le lien entre un titre et ses auteurs

Une notice peut avoir plusieurs auteurs et un auteur peut signer plusieurs notices. Cette table
représente cette relation plusieurs-à-plusieurs sans répéter la fiche d'un auteur.

| Colonne | Exemple | Pourquoi elle existe |
|---|---|---|
| `notice_id` (PK/FK) | UUID de *Les Misérables* | Indique le titre associé. |
| `auteur_id` (PK/FK) | UUID de Victor Hugo | Indique l'auteur associé. |
| `ordre` | `1` | Afficher les auteurs dans le bon ordre quand il y en a plusieurs. |

La paire `notice_id` + `auteur_id` est la clé primaire : le même auteur ne peut pas être attaché
deux fois à la même notice.

### `notice_genre` — le lien entre un titre et ses genres

Un titre peut appartenir à plusieurs genres et un genre peut regrouper plusieurs titres. Si le bibliothécaire coche « Roman » et « Historique » pour *Les Misérables*, la base ajoute deux lignes dans `notice_genre`. Lina retrouve le livre avec l’un ou l’autre filtre.

| Colonne | Exemple | Pourquoi elle existe |
|---|---|---|
| `notice_id` (PK/FK) | UUID de *Les Misérables* | Indique le titre classé. |
| `genre_id` (PK/FK) | UUID du genre `Roman` | Indique le genre auquel le titre appartient. |

La paire est la clé primaire : la même notice ne peut pas recevoir deux fois le même genre.

## 5. Comprendre les tables de circulation

### `pret` — une opération de prêt et son historique

Chaque emprunt crée une ligne. Au retour, on complète cette ligne au lieu d'en créer une
nouvelle : on conserve ainsi la trace de qui a emprunté quelle copie et à quelles dates.

| Colonne | Exemple | Pourquoi elle existe |
|---|---|---|
| `id` (PK) | UUID généré | Identifier cette opération de prêt. |
| `exemplaire_id` (FK) | UUID de `EX-0002` | Savoir quelle copie précise est sortie. |
| `adherent_id` (FK) | UUID de Lina | Savoir quel dossier a emprunté la copie. |
| `date_pret` | `2026-12-01` | Enregistrer le jour où le prêt commence. |
| `date_echeance` | Date calculée, par exemple `2026-12-21` | Dire quand le retour est attendu ; calcul selon le type, les paramètres et le calendrier. |
| `date_retour` (nullable) | `NULL`, puis `2026-12-18` | Rester vide tant que la copie n'est pas rendue ; dater le retour ensuite. |
| `nb_prolongations` | `0`, puis `1` | Savoir si la prolongation permise a déjà été utilisée (`RM-07`). |
| `agent_id` (FK, nullable) | UUID du bibliothécaire | Savoir quel membre du personnel a enregistré l'opération, si applicable. |
| `statut` | `EN_COURS`, puis `TERMINE` | Suivre le cycle du prêt ; les valeurs prévues sont `EN_COURS`, `TERMINE`, `PERDU`. |
| `notes` (nullable) | `Retour au comptoir` | Garder une remarque de suivi utile, si nécessaire. |
| `cree_le` | Horodatage généré | Tracer la création technique de la ligne. |
| `modifie_le` | Horodatage généré/actualisé | Tracer sa dernière modification, par exemple le retour. |

**Le retard n'est pas un statut à enregistrer.** Tant que le prêt est `EN_COURS`, le site compare
`date_echeance` à la date du jour pour déterminer s'il est en retard, comme expliqué au §6.2 du
cahier. Il n'y a donc pas de `statut = 'EN_RETARD'`. La règle de suspension déclenchée par un
retard est distincte et relève de `RM-09`.

### `reservation` — une place dans la file pour un titre

On réserve *Les Misérables*, pas `EX-0002` spécifiquement : quand une copie se libère, le système
la propose au premier adhérent en attente. L'ordre est calculé avec `date_demande`, puis l'ID
pour départager les demandes simultanées.

| Colonne | Exemple | Pourquoi elle existe |
|---|---|---|
| `id` (PK) | UUID généré | Identifier la demande et la relier aux notifications. |
| `notice_id` (FK) | UUID de *Les Misérables* | Indiquer quel titre est demandé. |
| `adherent_id` (FK) | UUID de Lina | Indiquer qui attend le titre. |
| `date_demande` | `2026-12-02 09:15+01` | Déterminer l'ordre d'arrivée dans la file FIFO. |
| `statut` | `EN_ATTENTE`, puis `PRETE` | Suivre la demande : attente, mise à disposition, retrait, expiration ou annulation. |
| `date_expiration` (nullable) | `2026-12-04 09:15+01` | Fixer la limite de retrait après mise à disposition (`RM-11`, 48 h par défaut). |
| `exemplaire_id` (FK, nullable) | UUID de `EX-0002` | Indiquer la copie mise de côté lorsque la demande passe à `PRETE`. |
| `cree_le` | Horodatage généré | Tracer la création technique de la demande. |
| `modifie_le` | Horodatage généré/actualisé | Tracer un changement de statut, par exemple son expiration. |

**Le rang n'est pas une colonne.** La position (« 2e dans la file ») est recalculée à la lecture
pour éviter de réécrire tous les rangs chaque fois qu'une demande sort de la file.

### `sanction` — une suspension ou une décision motivée

Si un retard entraîne une suspension, ou si une décision manuelle est nécessaire, la ligne
explique à qui elle s'applique, pourquoi et pendant quelle période. Le comptoir peut ainsi
refuser un nouveau prêt avec une date de fin claire.

| Colonne | Exemple | Pourquoi elle existe |
|---|---|---|
| `id` (PK) | UUID généré | Identifier la sanction. |
| `adherent_id` (FK) | UUID de Lina | Savoir quel dossier est concerné. |
| `pret_id` (FK, nullable) | UUID du prêt en retard | Relier la sanction au prêt qui l'a déclenchée, s'il y en a un. |
| `type` | `RETARD` | Classer l'origine : retard, abus, perte ou autre. |
| `motif` | `Retard de 3 jours` | Expliquer la décision au personnel et à l'adhérent. |
| `date_debut` | `2026-12-18` | Déterminer quand la suspension commence. |
| `date_fin` | `2026-12-21` | Déterminer jusqu'à quand le blocage s'applique. |
| `levee_par` (FK, nullable) | UUID de l'administrateur | Garder la trace du compte qui a levé une sanction, si elle est levée manuellement. |
| `cree_le` | Horodatage généré | Tracer quand la décision a été inscrite. |

La durée automatique est calculée selon `parametre` et `RM-09` (un jour par jour de retard,
plafonné à 15 jours par défaut). `sanction` est la source de vérité d'une suspension ; le champ
`adherent.statut` est notamment synchronisé pour l'affichage.

## 6. Comprendre les tables de réglage, de suivi et de statistiques

### `notification` — la trace d'un message

[Suivre une notification de son déclencheur à l’envoi et comprendre les graphiques](NOTIFICATIONS_ET_GRAPHIQUES.md).

Cette table permet de savoir quel message doit partir, s'il a été envoyé et à quelle personne.
Elle sert aussi à empêcher certaines alertes d'être envoyées deux fois (`RM-19`).

| Colonne | Exemple | Pourquoi elle existe |
|---|---|---|
| `id` (PK) | UUID généré | Identifier le message. |
| `adherent_id` (FK) | UUID de Lina | Savoir à qui le message est destiné. |
| `pret_id` (FK, nullable) | UUID du prêt | Relier une alerte d'échéance ou une relance au prêt concerné. |
| `reservation_id` (FK, nullable) | UUID de la réservation | Relier un message de disponibilité ou de rappel à la réservation. |
| `type` | `ALERTE_J1` ou `RESERVATION_DISPONIBLE` | Savoir quel événement a déclenché le message. |
| `canal` | `EMAIL` ou `IN_APP` | Indiquer par quel moyen l'envoyer. |
| `statut_envoi` | `EN_ATTENTE`, puis `ENVOYE` | Suivre le traitement technique ou repérer un échec. |
| `date_envoi` | `2026-12-21 08:00+01` | Dater la mise en file du message ; `statut_envoi` permet de savoir s'il a réellement été envoyé. |
| `jour_envoi` (généré) | `2026-12-21` | Jour calculé dans `Europe/Paris`, utilisé pour l'anti-doublon quotidien. |
| `contenu` (nullable) | `Votre prêt arrive à échéance…` | Conserver le texte effectivement préparé ou envoyé, si nécessaire. |
| `cree_le` | Horodatage généré | Tracer la création de l'enregistrement de notification. |

### `parametre` — les règles modifiables par l'administrateur

Le programme lit ici les durées, quotas et délais au lieu de les disperser dans le code. Modifier
une règle s'applique aux nouvelles opérations ; cela ne recalcule pas les échéances déjà données
(`F-ADM-03`).

| Colonne | Exemple | Pourquoi elle existe |
|---|---|---|
| `cle` (PK) | `quota_pret_etudiant` | Nom stable permettant au système de retrouver un réglage précis. |
| `valeur` | `3` | Valeur actuelle, gardée en texte puis convertie selon le type. |
| `type` | `ENTIER` | Indiquer comment lire la valeur : entier, durée, booléen ou texte. |
| `description` | `Nombre maximal de prêts étudiants` | Expliquer le réglage dans l'administration. |
| `modifie_par` (FK, nullable) | UUID de l'administrateur | Tracer qui a changé le réglage. |
| `modifie_le` | Horodatage | Savoir quand il a été modifié. |

Exemples de clés : `duree_pret_etudiant`, `quota_pret_etudiant`,
`reservation_delai_retrait_heures`. Les valeurs par défaut détaillées sont au §8 du cahier.

### `journal_audit` — l'historique des actions sensibles

Quand un membre du personnel crée un prêt, modifie une fiche ou change un paramètre, le journal
peut garder qui a fait quoi, sur quel enregistrement et quand. Il est en **ajout seul** : on ne
modifie pas et on ne supprime pas une ancienne trace (`F-ADM-04`).

| Colonne | Exemple | Pourquoi elle existe |
|---|---|---|
| `id` (PK) | `1042` | Numéro séquentiel facilitant l'ordre de consultation. |
| `acteur_id` (FK, nullable) | UUID du bibliothécaire | Identifier le compte à l'origine de l'action ; vide pour une tâche système. |
| `action` | `CREATION` | Le script inscrit `CREATION`, `MODIFICATION` ou `SUPPRESSION` selon le type d’écriture. |
| `entite` | `pret` | Indiquer le type d'enregistrement concerné. |
| `entite_id` (nullable) | UUID du prêt | Retrouver la ligne concernée, si elle a un identifiant. |
| `valeur_avant` (nullable) | Objet JSON | Capturer l'état précédent lors d'une modification, si utile. |
| `valeur_apres` (nullable) | `{"statut":"EN_COURS"}` | Capturer l'état obtenu après l'action, si utile. |
| `ip` (nullable) | Vide avec le déclencheur actuel | Ce champ peut conserver une adresse IP si l’application est conçue pour la fournir. |
| `horodatage` | Horodatage généré | Savoir quand l'action a eu lieu. |

**Prudence :** les valeurs d'audit doivent être minimisées et expurgées des secrets et données
personnelles inutiles. La fonction actuelle copie les lignes entières. Le filtrage des champs reste à intégrer avant la mise en production (`NF-RGPD-01`, `NF-SEC`). [Écritures suivies et exemples détaillés](GUIDE_REVISION_UCT.md#journal_audit--qui-a-fait-quoi).

### `stat_jour` — une photographie quotidienne des indicateurs

Un traitement alimente ces totaux pour que le tableau de bord consulte des agrégats datés au
lieu de recompter tout l'historique à chaque affichage (`NF-PERF-01`, §13 du cahier).

| Colonne | Exemple | Pourquoi elle existe |
|---|---|---|
| `jour` (PK) | `2026-12-10` | Identifier le jour résumé ; une seule photographie par jour. |
| `nb_prets` | `42` | Compter les prêts enregistrés ce jour-là. |
| `nb_retours` | `35` | Compter les retours du jour. |
| `nb_retards` | `8` | Compter les prêts en retard à la fin de ce jour, pas les nouveaux retards seulement. |
| `nb_adherents_actifs` | `1200` | Connaître le nombre d'adhérents actifs selon la définition du traitement. |
| `nb_reservations` | `14` | Résumer les réservations comptabilisées ce jour-là. |
| `maj_le` | Horodatage généré/actualisé | Savoir quand la photographie a été recalculée. |

Ce sont des agrégats recalculables, pas la source de vérité des prêts ou des retours. En cas de
besoin, le traitement peut les reconstruire depuis les données opérationnelles.

### `jour_fermeture` — les dates où la bibliothèque est fermée

Les fonctions de calcul de date d'échéance consultent cette table pour éviter de fixer une
échéance un jour de fermeture exceptionnelle (`RM-13`, `F-ADM-07`).

| Colonne | Exemple | Pourquoi elle existe |
|---|---|---|
| `jour` (PK) | `2027-01-01` | Date précise de fermeture ; utilisée dans le calcul du prochain jour d'ouverture. |
| `libelle` | `Jour de l'An` | Expliquer la fermeture à la personne qui gère le calendrier. |

Les fermetures hebdomadaires sont aussi configurées par `parametre` ; cette table sert aux dates
spécifiques comme les jours fériés ou une fermeture exceptionnelle.

### `suggestion_acquisition` — une proposition d'achat à examiner

Quand un titre est très demandé et que le fonds ne répond pas à la demande, le système peut
créer une proposition. Elle aide le personnel à décider d'acheter une nouvelle copie
(`F-INN-03`).

| Colonne | Exemple | Pourquoi elle existe |
|---|---|---|
| `id` (PK) | UUID généré | Identifier cette proposition. |
| `notice_id` (FK) | UUID de *Les Misérables* | Identifier le titre auquel l'achat proposé se rapporte. |
| `motif` | `Demande supérieure au fonds disponible` | Expliquer pourquoi le système a proposé un achat. |
| `nb_reservations` | `4` | Garder le nombre observé lors de la création de la suggestion. |
| `statut` | `NOUVELLE`, puis `VALIDEE` | Suivre la décision : nouvelle, validée, commandée ou rejetée. |
| `traite_par` (FK, nullable) | UUID de la bibliothécaire | Identifier qui a examiné la proposition. |
| `traite_le` (nullable) | Date de traitement | Savoir quand elle a été décidée ; vide tant qu'elle est ouverte. |
| `cree_le` | Horodatage généré | Savoir quand elle a été proposée. |

## 7. À quoi servent les 17 tables, en une vue d'ensemble

| Table | Question à laquelle elle répond | Exemple de moment où elle intervient |
|---|---|---|
| `utilisateur` | Qui peut se connecter, et avec quel rôle ? | Connexion de Lina ou action du bibliothécaire |
| `adherent` | Qui peut emprunter et quelles sont ses informations d'adhésion ? | Inscription et scan de la carte |
| `notice` | Quel titre le catalogue décrit-il ? | Création ou recherche de *Les Misérables* |
| `exemplaire` | Quelle copie physique est concernée ? | Scan, localisation, remise en état ou retrait |
| `auteur` | Qui a écrit le document ? | Réutilisation de la fiche Victor Hugo |
| `genre` | Quel terme de classement peut servir de filtre ? | Filtre « Roman » |
| `notice_auteur` | Quel auteur est associé à quelle notice et dans quel ordre ? | Association Victor Hugo–*Les Misérables* |
| `notice_genre` | Quel genre est associé à quelle notice ? | Association du titre au genre Roman |
| `pret` | Qui a pris quelle copie, quand et quand l'a-t-elle rendue ? | Prêt au comptoir et retour |
| `reservation` | Qui attend quel titre et où en est sa demande ? | File d'attente et mise de côté d'une copie |
| `sanction` | Pourquoi et jusqu'à quand un prêt est-il bloqué ? | Suspension après retard ou décision manuelle |
| `notification` | Quel message est à envoyer ou a été envoyé ? | Alerte d'échéance ou disponibilité réservée |
| `parametre` | Quelles règles de prêt sont actives ? | Calcul du quota et de l'échéance |
| `journal_audit` | Quel compte a fait quelle action sensible ? | Consultation de la création d'un prêt |
| `stat_jour` | Quels étaient les chiffres résumés à une date donnée ? | Tableau de bord et rapport |
| `jour_fermeture` | Quelles dates exceptionnelles faut-il exclure du calendrier ? | Calcul d'une échéance |
| `suggestion_acquisition` | Quel titre pourrait nécessiter de nouvelles copies ? | Examen des titres très réservés |

## 8. Ce que la base ne stocke volontairement pas

| Valeur tentante | Où la trouver à la place | Pourquoi ne pas la stocker en double |
|---|---|---|
| Nombre de copies disponibles d'une notice | Calcul depuis `exemplaire`, `pret` et `reservation` | Un compteur pourrait ne plus correspondre aux opérations réellement enregistrées. |
| Nombre de prêts actifs d'un adhérent | Comptage des lignes `pret` en `EN_COURS` | Le quota dépend du type et des paramètres ; un compteur deviendrait obsolète. |
| Statut `EN_RETARD` sur un prêt | Comparaison entre échéance et date du jour | Il pourrait rester faux après le passage d'une date ou l'échec d'une tâche planifiée. |
| Rang permanent d'une réservation | Classement des demandes actives par date et identifiant | Le rang change quand une demande est servie, annulée ou expirée. |
| Mot de passe en clair | Vérification contre `mot_de_passe_hash` | Une fuite de la base ne doit pas révéler les mots de passe. |
| État « emprunté » dans `exemplaire.statut` | Ligne active dans `pret` | Le prêt a déjà son propre historique ; dupliquer l'état crée des incohérences. |

**Archivage et historique :** on désactive ou archive une entité au lieu de la supprimer. Un
retour met à jour le prêt qui existait déjà. Un dossier désactivé garde ses coordonnées et son historique. L’établissement fixe les durées et les traitements de fin de conservation avant la mise en production (`RM-17`).

## 9. Parcours des dépôts de référence

Le guide et les règles de la bibliothèque UCT s'appuient d'abord sur le cahier des charges et
sur `MCD.md`. Le dépôt `references/library-manager-app/backend/database/init.sql` a été consulté
comme exemple d'implémentation PostgreSQL, et son approche n'est pas recopiée lorsqu'elle
contredit le besoin UCT : en particulier, UCT calcule la disponibilité depuis les prêts actifs
et les exemplaires, au lieu de maintenir un compteur de stock. L'index et les autres dépôts
d'inspiration sont décrits dans [`references/README.md`](references/README.md).

Pour vérifier une question précise :

- **Pourquoi cette règle ?** Voir `CAHIER_DES_CHARGES.md` §8 et l'identifiant `RM-xx`.
- **Quel acteur fait l'action ?** Voir les profils et permissions au §4, puis le module `F-xx`
  au §7.
- **Quelle ligne est créée ou mise à jour ?** Suivre le parcours §9 et le flux de données §11.
- **Quelle colonne ou contrainte la représente ?** Voir ce guide, puis `MCD.md` et
  `database/schema.sql`.
