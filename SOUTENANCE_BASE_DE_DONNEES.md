# La bibliothèque UCT racontée à travers le parcours de Lina

Lina vient emprunter *Les Misérables* pour la première fois. Le bibliothécaire l’inscrit, ouvre son dossier et scanne le livre qu’elle emporte. Plus tard, Lina active son compte depuis un e-mail. Elle peut alors voir son prêt et réserver un autre livre depuis son téléphone.

**Comment lire les schémas.** Une flèche montre ce qui se passe ensuite ou indique l’information utilisée à l’étape suivante. Une table est un ensemble de fiches. Chaque fiche occupe une ligne dans la base. L’écran envoie la demande au serveur, le serveur vérifie les droits et la base conserve ou retrouve les lignes.

```mermaid
flowchart TD
    A["Lina arrive au comptoir"] --> B["Le bibliothécaire inscrit Lina"]
    B --> C["Il ouvre son dossier et enregistre le prêt"]
    B --> D["L’application envoie un e-mail d’activation"]
    D --> E["Lina active son compte chez elle"]
    C --> F["Le prêt est visible dans son dossier"]
    E --> G["Lina retrouve son prêt en ligne et peut réserver"]
    F --> G
```

Dans l’histoire, l’e-mail part après l’enregistrement de l’inscription. Le prêt au comptoir peut avoir lieu pendant que le compte de Lina attend son activation.

- [Suivre l’histoire de Lina](#1-lina-arrive-au-comptoir)
- [Relire les 17 tables](#4-les-17-tables-et-leurs-colonnes)
- [Préparer les questions de la soutenance](#5-les-questions-du-professeur)
- [Distinguer le scénario prévu du script actuel](#6-ce-quon-peut-affirmer-sur-le-script)

Lina, Noé, Samir et Aya sont fictifs. `A17`, `U17`, `N42` et `P81` sont des raccourcis pour lire les schémas. En base, ces fiches ont des identifiants techniques appelés UUID. `C-2026-0142` et `EX-02` représentent les codes que le personnel peut lire ou scanner. [Cahier des charges](CAHIER_DES_CHARGES.md) · [Modèle de données](MCD.md) · [Script de la base](database/schema.sql)

## 1. Lina arrive au comptoir

### 1.1 Le bibliothécaire l’inscrit une seule fois

Le bibliothécaire est déjà connecté avec son **propre compte**. Il cherche Lina par son nom ou son e-mail. Comme elle vient pour la première fois, il lui ouvre un dossier. Elle montre sa **carte étudiante** pour justifier qu’elle est étudiante. Le bibliothécaire renseigne son nom, son prénom, son e-mail, son type « Étudiante » et la date de fin de validité de l’adhésion. Il peut aussi renseigner son téléphone et sa filière. Le modèle actuel ne collecte ni l’INE ni le numéro de dossier de la scolarité.

Quand le bibliothécaire clique sur **« Enregistrer »**, le serveur enregistre ensemble les deux fiches suivantes. Il déclenche l’envoi de l’e-mail après la réussite de l’inscription.

| Fiche créée | Ce qu’elle contient pour Lina | À quoi elle sert |
|---|---|---|
| Dossier `adherent A17` | Nom, coordonnées, type `ETUDIANT`, date de validité, numéro de bibliothèque et lien vers `U17` | Le personnel l’ouvre pour prêter un livre et suivre les emprunts. |
| Compte `utilisateur U17` | E-mail, rôle `LECTEUR`, accès en attente d’activation | Lina s’en servira pour se connecter au portail. |

```mermaid
flowchart TD
    A["Lina présente sa carte étudiante"] --> B["Le bibliothécaire remplit puis enregistre le formulaire"]
    B --> C["Le serveur attribue le numéro de bibliothèque C-2026-0142"]
    C --> D["Il enregistre le dossier A17 et le compte U17 ensemble"]
    D --> E["Dossier A17<br/>Ouvert au comptoir"]
    D --> F["Compte U17<br/>Accès en attente d’activation"]
    E -->|Le dossier garde le numéro interne du compte| F
    D --> G["L’application envoie le lien d’activation à Lina"]
```

**D’où vient le numéro de carte ?** Quand le bibliothécaire clique sur « Enregistrer », le serveur génère le numéro de bibliothèque, par exemple `C-2026-0142`, et l’enregistre dans `adherent.numero_carte`. PostgreSQL garantit que ce numéro appartient à un seul dossier. La carte étudiante sert à vérifier la situation de Lina. Son numéro et le numéro de bibliothèque ont chacun leur usage. Le cahier ne prévoit pas encore de lien permettant de scanner directement la carte étudiante. Au comptoir, le personnel peut retrouver Lina par son nom ou son e-mail. Un éventuel QR code de la bibliothèque contiendrait `C-2026-0142`.

Dès la fin de l’inscription, Lina est **adhérente**. Son dossier est actif pour le comptoir sous réserve des règles de prêt. Son compte de connexion existe déjà et attend son activation. Aucun emprunt n’a encore été enregistré. [Inscription et recherche, F-ADH-01 et F-ADH-02](CAHIER_DES_CHARGES.md#L292) · [Validité de l’adhésion, RM-16](CAHIER_DES_CHARGES.md#L462) · [Tables et unicité du numéro](database/schema.sql#L139)

### 1.2 Le bibliothécaire ouvre le dossier et scanne la copie

Lina choisit *Les Misérables*. Le catalogue connaît déjà ce titre, sa description et les copies présentes à la bibliothèque.

```mermaid
flowchart TD
    N["Fiche du catalogue · notice N42<br/>Les Misérables, une édition"] --> E1["Copie EX-01<br/>En réparation"]
    N --> E2["Copie EX-02<br/>Lina l’apporte au comptoir"]
    N --> E3["Copie EX-03<br/>Encore en rayon"]
```

La **notice** est la fiche qui décrit l’édition. L’**exemplaire** est une copie physique, avec son propre code-barres. Quand le personnel scanne `EX-02`, l’application retrouve cette copie, puis suit `notice_id` pour afficher le titre. Il suffit de corriger la fiche `N42` pour corriger le titre affiché pour les trois copies.

Le bibliothécaire ouvre **d’abord le dossier `A17`**, puis scanne **la copie `EX-02`**. Le serveur a maintenant les deux informations nécessaires pour enregistrer le prêt.

```mermaid
flowchart TD
    A["Dossier ouvert · A17<br/>Qui emprunte ? Lina"] --> C{"Le prêt est-il autorisé ?"}
    E["Code-barres scanné · EX-02<br/>Quelle copie sort ?"] --> C
    C -->|Oui| P["Créer pret P81<br/>Relier le dossier et la copie<br/>Enregistrer la date limite de retour"]
    C -->|Non| R["Expliquer le refus au comptoir"]
    P --> V["Le dossier de Lina affiche le prêt de la copie EX-02"]
```

Le serveur vérifie que le dossier est actif et valide, que Lina n’est pas suspendue, que son quota lui laisse une place et qu’aucun retard ne bloque le prêt. Il vérifie aussi que la copie est prêtable et qu’elle n’a pas déjà de prêt en cours. La durée et le nombre maximum de prêts en cours viennent des réglages étudiants dans `parametre`. Par exemple, avec une limite de trois prêts, le serveur en autorise un nouveau si Lina en a moins de trois et remplit les autres conditions. Si le prêt est permis, le serveur enregistre cette nouvelle ligne.

| Ligne `pret P81` | Valeur dans l’exemple |
|---|---|
| `adherent_id` | `A17`, le dossier de Lina |
| `exemplaire_id` | L’identifiant interne de la copie dont le code-barres est `EX-02` |
| `date_pret` et `date_echeance` | 1ᵉʳ décembre et retour attendu le 21 décembre |
| `date_retour` et `statut` | Date de retour vide. Prêt `EN_COURS`. |
| `agent_id` | Le compte du bibliothécaire qui enregistre le prêt |

Lina repart avec le livre. **Le bibliothécaire a enregistré le prêt avec son propre compte**, donc Lina peut emprunter même si son accès au portail attend encore son activation. Quand l’application recherche les livres libres, elle voit le prêt en cours de `EX-02`. Elle peut compter `EX-03` comme libre tant que cette copie est prêtable, sans prêt en cours et sans mise de côté pour un lecteur. [Prêt et contrôles, F-CIR-01 à F-CIR-03](CAHIER_DES_CHARGES.md#L311) · [Calcul de la disponibilité et contrôles en base](database/schema.sql#L716)

## 2. Lina active son compte, consulte son prêt et réserve

### 2.1 Le lien dans l’e-mail ouvre l’accès au portail

L’e-mail est envoyé à l’adresse saisie à l’inscription. Il contient un bouton **« Activer mon compte »**. Le lien fonctionne pendant un temps limité et une seule fois. Quand Lina clique, le serveur vérifie le lien envoyé à son adresse. Elle choisit son mot de passe et le serveur active le **compte `U17` déjà créé**. En cas de lien expiré ou d’e-mail non reçu, le personnel peut déclencher un nouvel envoi pour le même dossier. L’envoi et le renvoi font partie du parcours à intégrer dans l’application.

Quand Lina choisit son mot de passe, le serveur en garde une version protégée pour pouvoir le vérifier à la prochaine connexion. Le champ qui conserve cette version s’appelle `mot_de_passe_hash` dans le script.

```mermaid
flowchart TD
    A["E-mail reçu par Lina"] --> B["Lina clique sur Activer mon compte"]
    B --> C{"Le lien est-il encore utilisable ?"}
    C -->|Oui| D["Lina choisit son mot de passe"]
    D --> E["Le serveur active le compte U17"]
    E --> F["Lina peut se connecter au portail"]
    C -->|Non| G["Le personnel peut renvoyer un lien pour U17"]
```

Le dossier `A17` reste le même. Lui et tous ses prêts sont déjà reliés au compte par `adherent.utilisateur_id`. [Portail lecteur, F-LEC-01 à F-LEC-04](CAHIER_DES_CHARGES.md#L392) · [Lien entre dossier et compte](database/schema.sql#L157)

### 2.2 En ouvrant « Mes emprunts », Lina retrouve le prêt du comptoir

Après la connexion, le serveur part du compte reconnu `U17`. Il retrouve le dossier qui pointe vers ce compte, puis les prêts liés à ce dossier. Pour chaque prêt, il récupère aussi la copie et le titre. Le serveur utilise le dossier associé au compte connecté et contrôle que Lina voit seulement ses propres informations.

```mermaid
flowchart TD
    U["Compte connecté · utilisateur U17"] -->|Chercher le dossier associé| A["Dossier · adherent A17"]
    A -->|Chercher les prêts de A17| P["Prêt · pret P81<br/>Échéance le 21 décembre"]
    P -->|Retrouver la copie du prêt| E["Copie · exemplaire EX-02"]
    E -->|Retrouver la fiche de la copie| N["Notice N42 · Les Misérables"]
    N --> V["Mes emprunts<br/>Les Misérables · à rendre le 21 décembre"]
```

Le portail affiche les informations déjà enregistrées par le bibliothécaire. La date vient de `pret`, le titre de `notice`. [Mes emprunts, F-LEC-02](CAHIER_DES_CHARGES.md#L392) · [Lecture des prêts](database/schema.sql#L1677)

### 2.3 Lina réserve un autre livre déjà emprunté

Lina trouve *Notre-Dame de Paris* dans le catalogue. Toutes les copies de cette édition sont prises. Elle clique sur **« Réserver »**. Le serveur retrouve son dossier `A17` à partir de son compte et vérifie que la demande est autorisée, notamment sa validité, son quota et l’absence de réservation active en double.

```mermaid
flowchart TD
    A["Lina connectée choisit Notre-Dame de Paris"] --> B["Le serveur retrouve A17 et la fiche N73"]
    B --> C{"La demande est-elle autorisée ?"}
    C -->|Oui| R["Créer reservation R31<br/>Dossier A17 · notice N73 · heure de demande"]
    R --> V["Mes réservations affiche la demande en attente"]
    C -->|Non| F["Le portail affiche le motif du refus"]
```

Dans `reservation R31`, l’état est `EN_ATTENTE`. Les champs `exemplaire_id` et `date_expiration` restent vides jusqu’à l’attribution d’une copie. La file sert les demandes dans l’ordre où elles arrivent. Une fois la copie mise de côté, Lina reçoit un message et peut venir la chercher pendant le délai affiché. Quand elle vient la prendre, le personnel enregistre un **nouveau prêt** pour cette copie et marque la réservation comme retirée. [F-RES-01 à F-RES-05, F-LEC-03, RM-10 et RM-11](CAHIER_DES_CHARGES.md) · [Tables de prêt et de réservation](database/schema.sql#L262)

## 3. Lina rapporte le livre au comptoir

Entre-temps, Noé a emprunté l’autre copie disponible des *Misérables*, `EX-03`. `EX-01` est toujours en réparation. Samir puis Aya ont réservé l’édition `N42`. Samir est le premier dans la file.

Le 22 décembre, Lina rend `EX-02`. Le bibliothécaire scanne le **livre**. Le code-barres suffit, car la base retrouve le seul prêt en cours de cette copie. Ce prêt contient déjà le dossier de Lina.

```mermaid
flowchart TD
    S["Scanner le livre rendu · EX-02"] --> P["Retrouver le prêt ouvert · P81"]
    P --> R["Compléter P81<br/>Retour le 22 décembre · prêt terminé"]
    R --> T["Comparer la date de retour à l’échéance<br/>Un jour de retard dans cet exemple"]
    T --> U["Créer la suspension selon le barème"]
    R --> F{"Une personne attend cette édition ?"}
    F -->|Oui| Q["Mettre la copie de côté pour Samir<br/>Préparer son message de retrait"]
    F -->|Non| L["La copie redevient libre si son état le permet"]
```

La même ligne `P81` passe de `EN_COURS` à `TERMINE` et reste dans l’historique de Lina. Le retour après la date prévue peut créer une sanction selon le barème de la bibliothèque. Avant le retour, le retard se voyait en comparant l’échéance à la date du jour, sans changer l’état du prêt.

La demande de Samir passe à `PRETE`, reçoit le lien vers `EX-02` et une date limite de retrait. Avec le réglage de 48 heures, une copie mise de côté le 22 décembre à 10 h est à retirer avant le 24 à 10 h. Si Samir ne vient pas, la demande expire et la copie peut aller à Aya. [Retour, F-CIR-04 et F-CIR-06](CAHIER_DES_CHARGES.md#L311) · [File, F-RES-02 et F-RES-03](CAHIER_DES_CHARGES.md#L349) · [Retour et attribution en base](database/schema.sql#L919)

### Les liens à retenir pour relire l’histoire

```mermaid
flowchart LR
    A["adherent<br/>Dossier de Lina"] -->|utilisateur_id| U["utilisateur<br/>Compte de Lina"]
    P["pret<br/>Copie emportée"] -->|adherent_id| A
    P -->|exemplaire_id| E["exemplaire<br/>Copie physique"]
    E -->|notice_id| N["notice<br/>Fiche du catalogue"]
    R["reservation<br/>Demande en attente"] -->|adherent_id| A
    R -->|notice_id| N
```

Dans ce schéma, chaque flèche indique **où une fiche va chercher le reste de l’information**. Par exemple, `pret.adherent_id` contient le numéro interne du dossier. En lisant ce dossier, l’application retrouve le nom de Lina. Une réservation porte sur la fiche du catalogue et pointe aussi vers une copie une fois celle-ci attribuée.

| Ce que Lina ou le personnel fait | Ce que la base enregistre ou retrouve |
|---|---|
| Inscrire Lina | Créer son dossier et son compte, puis les relier. |
| Lui prêter une copie | Créer un prêt relié au dossier et à la copie. |
| Activer son accès en ligne | Ouvrir l’accès au compte existant. |
| Afficher « Mes emprunts » | Lire les prêts du dossier et retrouver les titres associés. |
| Réserver un livre | Ajouter une demande pour le dossier et la notice. |
| Rendre une copie | Compléter le prêt en cours et examiner la file de la notice. |

## 4. Les 17 tables et leurs colonnes

Cette partie sert de fiche de révision. **PK** désigne le numéro interne qui identifie une ligne. **FK** indique un lien vers une autre ligne. **Vide** indique qu’une information peut manquer. Les colonnes décrites sont celles du [script PostgreSQL, section 2](database/schema.sql#L132).

### `utilisateur` · 9 colonnes

**Une ligne = un compte de connexion.** Lina a le compte `U17`. Le bibliothécaire utilise le sien pour enregistrer le prêt.

`E-mail de Lina → compte U17 → vérification du mot de passe → accès à son dossier`

| Colonne | Exemple | Utilité |
|---|---|---|
| `id` | UUID de Lina | PK stable du compte. Relie le portail au dossier ou une action à son agent. |
| `email` | `lina@example.invalid` | Identifiant de connexion. Unique dans cette table sans distinction de casse. |
| `mot_de_passe_hash` | Version protégée du mot de passe | Sert au serveur pour vérifier le mot de passe saisi. Le script prévoit Argon2id pour protéger cette valeur. |
| `role` | `LECTEUR` | Définit les permissions du compte. Valeurs possibles aussi `BIBLIOTHECAIRE` et `ADMIN`. |
| `statut` | `ACTIF` après activation | Indique si le compte peut être utilisé. Le script prévoit aussi `INACTIF` et `VERROUILLE`. |
| `mfa_actif` | `false` | Signale l’activation du second facteur. Sa vérification relève du serveur. |
| `derniere_connexion` | 1ᵉʳ décembre, 18 h | Vide avant la première connexion. Donne un repère de suivi du compte. |
| `cree_le` | 1ᵉʳ décembre, 9 h 02 | Date technique de création du compte. |
| `modifie_le` | 1ᵉʳ décembre, 18 h | Date technique de sa dernière mise à jour. |

### `adherent` · 15 colonnes

**Une ligne = un dossier d’emprunt.** Le personnel le crée à l’inscription, puis l’ouvre avant de scanner le livre. Il peut le retrouver par nom, e-mail ou numéro de bibliothèque. Les prêts, réservations, sanctions et messages gardent ce lien.

`Carte C-2026-0142 → adherent A17, type ETUDIANT → lire la durée et le quota dans parametre`

| Colonne | Exemple | Utilité |
|---|---|---|
| `id` | `A17` | PK stable utilisée par l’historique, même si les coordonnées changent. |
| `numero_carte` | `C-2026-0142` | Numéro de bibliothèque créé par le serveur à l’inscription. La base garantit qu’il est unique. |
| `nom` | `Martin` | Identifie et permet de rechercher le dossier au comptoir. |
| `prenom` | `Lina` | Aide à distinguer les dossiers et à afficher le bon nom. |
| `type` | `ETUDIANT` | Sélectionne les règles étudiantes, enseignantes ou externes. |
| `email` | `lina@example.invalid` | Adresse de contact. Unique séparément de `utilisateur.email`. |
| `telephone` | Vide ou numéro renseigné | Contact facultatif au comptoir. |
| `filiere` | `Informatique` | Information facultative du dossier, exploitable pour des analyses par filière. |
| `date_inscription` | 1ᵉʳ décembre 2026 | Date à laquelle Lina s’inscrit. |
| `date_validite` | 31 août 2027 | Date limite de validité vérifiée par le parcours de prêt. Doit être postérieure à l’inscription. |
| `statut` | `ACTIF` | État du dossier. La validité et les périodes de sanction servent aussi au contrôle. |
| `utilisateur_id` | `U17` | Lien vers le compte de Lina, renseigné dès son inscription dans le parcours prévu. Le script accepte encore une valeur vide. |
| `anonymise_le` | Vide puis date de traitement | Marque le traitement d’anonymisation et écarte la ligne des prochains passages. |
| `cree_le` | 1ᵉʳ décembre, 9 h 02 | Date d’entrée du dossier dans la base. |
| `modifie_le` | 1ᵉʳ décembre, 9 h 02 | Date de sa dernière mise à jour, par exemple lors d’un renouvellement. |

### `notice` · 14 colonnes

**Une ligne = une fiche bibliographique.** Elle est créée une fois par édition cataloguée et réutilisée par toutes ses copies. Elle peut exister avant la livraison.

`Recherche « miserables » → notice N42 → exemplaires de N42 + disponibilité calculée`

| Colonne | Exemple | Utilité |
|---|---|---|
| `id` | `N42` | PK de la fiche. Relie copies, auteurs, genres, réservations et suggestions. |
| `isbn` | `9782070408504` | Identifie l’édition lorsque l’ISBN est connu. Vide possible, contrôle de clé et unicité de la valeur renseignée. |
| `titre` | `Les Misérables` | Libellé principal affiché et recherché. |
| `sous_titre` | Vide ou précision de volume | Précision bibliographique facultative, reprise dans la recherche. |
| `editeur` | `Gallimard` | Champ facultatif qui aide à identifier la bonne édition. |
| `annee` | Vide ou année de cette édition | Sert à décrire et filtrer l’édition cataloguée. |
| `langue` | `fr` | Filtre et description de la langue du document. |
| `resume` | `Le parcours de Jean Valjean…` | Présentation facultative, utilisée aussi par l’index de recherche. |
| `cote` | `843 HUG` | Repère de classement bibliographique, facultatif. |
| `couverture_url` | Adresse d’une image, ou vide | Permet d’afficher une couverture lorsqu’elle existe. |
| `statut` | `ACTIVE`, puis `ARCHIVE` | Permet de retirer la fiche du catalogue public en conservant ses liens. |
| `recherche` | Vecteur de `misérables` et d’autres termes | Rempli par trigger. Accélère la recherche sur titre, sous-titre, résumé et cote. |
| `cree_le` | 20 novembre, 10 h | Date d’entrée de la fiche au catalogue. |
| `modifie_le` | 23 novembre, 14 h | Date de la dernière mise à jour de la ligne. |

### `exemplaire` · 10 colonnes

**Une ligne = un objet physique suivi.** Créée à la réception de cette copie, lue à chaque scan, modifiée lors d’un déplacement, d’une réparation ou d’une sortie du fonds.

`Scan EX-02 → exemplaire → notice N42 pour le titre, pret pour ses sorties`

| Colonne | Exemple | Utilité |
|---|---|---|
| `id` | UUID de la copie `EX-02` | PK stable que les prêts et mises de côté référencent. |
| `code_barre` | `EX-02` | Identifiant scannable unique de l’objet. |
| `notice_id` | `N42` | FK vers la description commune des copies de cette édition. |
| `statut` | `DISPONIBLE` ou `EN_REPARATION` | Situation physique ou administrative de la copie dans le fonds. Un prêt actif se lit dans `pret`. |
| `etat` | `BON` ou `USE` | Qualité matérielle. Une copie usée peut rester prêtable. |
| `localisation` | `Rayon A3, étagère 02` | Emplacement facultatif de cette copie. |
| `date_acquisition` | 20 novembre 2026 | Date d’achat ou d’entrée au fonds quand elle est connue. |
| `prix` | `18,50` dans l’interface | Valeur de la copie si connue, utile au suivi d’inventaire. Le SQL impose une valeur non négative. |
| `cree_le` | 20 novembre, 10 h 15 | Date de création de la ligne informatique. |
| `modifie_le` | 30 novembre, 11 h | Indique quand la ligne a été mise à jour. |

### Les quatre tables qui enrichissent le catalogue

```mermaid
erDiagram
    AUTEUR ||--o{ NOTICE_AUTEUR : "signe"
    NOTICE ||--o{ NOTICE_AUTEUR : "a pour signatures"
    NOTICE ||--o{ NOTICE_GENRE : "a pour classements"
    GENRE ||--o{ NOTICE_GENRE : "classe"
```

#### `auteur` · 5 colonnes

**Une ligne = une fiche d’auteur.** Victor Hugo est saisi une fois, puis référencé depuis *Les Misérables* et *Notre-Dame de Paris*. Son nom peut être corrigé sur sa fiche.

| Colonne | Exemple | Utilité |
|---|---|---|
| `id` | UUID de Victor Hugo | PK utilisée par chaque lien de signature. |
| `nom` | `Hugo` | Nom de recherche et d’affichage dans le catalogue. |
| `prenom` | `Victor` | Précise l’identité. Le SQL permet une valeur vide. |
| `nationalite` | `Française` | Information bibliographique facultative. |
| `cree_le` | 20 novembre, 10 h | Date d’ajout de l’auteur au référentiel. |

#### `genre` · 4 colonnes

**Une ligne = un terme de classement.** Le catalogue filtre plusieurs notices avec la même valeur de référence, par exemple `Roman`.

| Colonne | Exemple | Utilité |
|---|---|---|
| `id` | UUID de `Roman` | PK utilisée dans chaque classement de notice. |
| `libelle` | `Roman` | Terme de filtre et d’affichage, unique dans le SQL. |
| `code_dewey` | `843` | Correspondance Dewey facultative. |
| `cree_le` | 20 novembre, 10 h | Date de création du terme. |

#### `notice_auteur` · 3 colonnes

**Une ligne = la signature d’une notice par un auteur.** Une notice peut porter plusieurs signatures, et chaque auteur peut signer plusieurs notices.

| Colonne | Exemple | Utilité |
|---|---|---|
| `notice_id` | `N42` | FK indiquant la fiche signée. |
| `auteur_id` | UUID de Victor Hugo | FK indiquant son auteur. Avec `notice_id`, forme la PK et empêche le même lien deux fois. |
| `ordre` | `1` | Place d’affichage de la signature. Le SQL exige une valeur positive. |

#### `notice_genre` · 2 colonnes

**Une ligne = le classement d’une notice sous un genre.** Avec deux lignes, une notice peut relever à la fois de `Roman` et de `Classique`.

| Colonne | Exemple | Utilité |
|---|---|---|
| `notice_id` | `N42` | FK indiquant la notice à classer. |
| `genre_id` | UUID de `Roman` | FK indiquant le genre. Avec `notice_id`, forme la PK et empêche deux classements identiques. |

### `pret` · 12 colonnes

**Une ligne = un épisode d’emprunt, du départ à la clôture.** Le même objet peut apparaître dans plusieurs épisodes à des dates différentes. Au retour, le personnel complète l’épisode commencé au départ.

`adherent A17 et exemplaire EX-02 → pret P81 ouvert → P81 rendu avec sa date de retour`

| Colonne | Exemple | Utilité |
|---|---|---|
| `id` | `P81` | PK de l’épisode. Sert notamment à prolonger le bon prêt ou à relier ses alertes. |
| `exemplaire_id` | UUID de `EX-02` | FK vers l’objet qui est sorti. Permet de retrouver le prêt actif au retour. |
| `adherent_id` | `A17` | FK vers le dossier qui a emprunté. Sert au quota et à l’historique du lecteur. |
| `date_pret` | 1ᵉʳ décembre | Démarrage de l’emprunt, utilisé pour l’échéance et les statistiques. |
| `date_echeance` | 21 décembre | Jour attendu du retour. Le trigger le calcule quand il est omis. Il sert aux alertes et au retard. |
| `date_retour` | Vide, puis 22 décembre | Date de clôture. Dans le parcours normal c’est le retour physique, et en cas de perte elle date la clôture du prêt. |
| `nb_prolongations` | `0`, puis `1` si accordée | Mémorise le nombre de prolongations accordées à cet épisode. |
| `agent_id` | UUID du compte du bibliothécaire | FK facultative vers le compte qui a enregistré le départ. L’acteur d’un retour se trace dans l’audit. |
| `statut` | `EN_COURS`, puis `TERMINE` | Étape du prêt. `PERDU` couvre la clôture pour perte. Le retard est calculé. |
| `notes` | Vide ou observation de traitement | Contexte facultatif rattaché à cet épisode. |
| `cree_le` | 1ᵉʳ décembre, 9 h 14 | Date technique de création dans la base. |
| `modifie_le` | 22 décembre, 10 h | Date technique de dernière écriture sur le prêt. |

### `reservation` · 9 colonnes

**Une ligne = l’attente d’un lecteur pour une notice.** Au retrait, la demande passe à `RETIREE` et l’emprunt a sa propre ligne `pret`.

`adherent de Samir + notice N42 → EN_ATTENTE → PRETE avec EX-02 → RETIREE ou EXPIREE`

| Colonne | Exemple | Utilité |
|---|---|---|
| `id` | `R21` | PK de la demande et départage à heure de demande égale. |
| `notice_id` | `N42` | FK qui choisit la file par édition. |
| `adherent_id` | Dossier de Samir | FK vers le demandeur. Sert au quota et à retrouver ses demandes. |
| `date_demande` | 16 décembre, 14 h | Détermine la priorité dans la file. |
| `statut` | `EN_ATTENTE`, puis `PRETE` | Suit la demande du dépôt à `RETIREE`, `EXPIREE` ou `ANNULEE`. |
| `date_expiration` | Vide, puis 24 décembre à 10 h | Fixe la limite de retrait. Le SQL exige sa présence pour `PRETE`. |
| `exemplaire_id` | Vide, puis UUID de `EX-02` | FK facultative de la copie mise de côté lorsque la demande est servie. |
| `cree_le` | 16 décembre, 14 h | Date technique de création de la ligne. |
| `modifie_le` | 22 décembre, 10 h | Date technique de dernière écriture, par exemple l’affectation d’une copie. |

### `sanction` · 9 colonnes

**Une ligne = une période de sanction avec motif.** La base peut la créer après un retour tardif. Le personnel peut aussi prendre une décision motivée. Le contrôle de prêt lit les périodes en cours.

`pret P81 rendu tard → lire le barème dans parametre → sanction → contrôle du prochain prêt`

| Colonne | Exemple | Utilité |
|---|---|---|
| `id` | UUID de la sanction | PK de la décision, utilisable pour son suivi. |
| `adherent_id` | `A17` | FK vers le dossier concerné. |
| `pret_id` | `P81`, ou vide pour un abus indépendant | FK facultative vers le fait déclencheur. |
| `type` | `RETARD`, `ABUS`, `PERTE` ou `AUTRE` | Classe la décision et permet de distinguer les cas. |
| `motif` | `Retard de 1 jour` | Justification lisible de la décision. |
| `date_debut` | 22 décembre | Début utilisé pour savoir si la période couvre le jour courant. |
| `date_fin` | 23 décembre | Fin calculée par le script avec le barème initial pour cet exemple. Le contrôle SQL inclut les deux bornes. |
| `levee_par` | Vide ou UUID de l’admin | FK facultative pour tracer le compte qui l’a levée. L’effet métier de la levée dépend aussi de la fenêtre de dates. |
| `cree_le` | 22 décembre, 10 h | Date technique de création de la décision. |

### `notification` · 11 colonnes

**Une ligne = un message à suivre.** Elle peut venir d’un prêt, d’une copie mise de côté ou du dossier. Le SQL prépare des messages. Un processus d’envoi doit les traiter et mettre à jour leur état.

`reservation R21 prête → notification EN_ATTENTE → le processus d’envoi indique ENVOYE ou ECHEC`

| Colonne | Exemple | Utilité |
|---|---|---|
| `id` | UUID du message | PK pour retrouver une tentative d’envoi et changer son état. |
| `adherent_id` | Dossier de Samir | FK vers le destinataire et ses coordonnées. |
| `pret_id` | `P81`, ou vide pour la réservation de Samir | FK facultative vers un prêt qui déclenche une alerte ou une relance. |
| `reservation_id` | `R21`, ou vide pour une alerte de prêt | FK facultative vers la demande qui déclenche le message. |
| `type` | `RESERVATION_DISPONIBLE` ou `ALERTE_J3` dans le script | Indique pourquoi le message a été préparé. |
| `canal` | `EMAIL` ou `IN_APP` | Indique comment il doit être envoyé ou présenté. |
| `statut_envoi` | `EN_ATTENTE`, puis `ENVOYE` | Suit l’envoi, son échec (`ECHEC`) ou son abandon (`ANNULE`). |
| `date_envoi` | 22 décembre, 10 h | Horodatage initial de mise en file dans le script. |
| `jour_envoi` | 22 décembre | Date générée en Europe/Paris pour l’unicité quotidienne des alertes rattachées à un prêt. |
| `contenu` | `Votre réservation est disponible…` | Message préparé, facultatif dans le SQL. |
| `cree_le` | 22 décembre, 10 h | Date technique de création de l’enregistrement. |

### `parametre` · 6 colonnes

**Une ligne = une règle chiffrée ou un réglage identifiable.** Le moteur lit la durée et les quotas par clé. L’administration peut modifier un réglage autorisé, et l’audit en garde la trace.

`ETUDIANT → quota_pret_etudiant = 3 → comparer avec les prêts actifs de Lina`

| Colonne | Exemple | Utilité |
|---|---|---|
| `cle` | `quota_pret_etudiant` | PK textuelle stable que le moteur utilise pour lire le bon réglage. |
| `valeur` | `3` | Valeur stockée sous forme de texte, convertie lors de la lecture selon l’usage. |
| `type` | `ENTIER` | Indique la catégorie attendue pour les contrôles et les outils d’administration. |
| `description` | `Nombre d’emprunts simultanés — étudiant` | Explique le réglage à la personne qui le modifie. |
| `modifie_par` | UUID de l’admin, vide au chargement initial | FK facultative vers le dernier compte responsable de la valeur. |
| `modifie_le` | 5 décembre, 11 h | Horodatage du réglage. L’écriture applicative doit le rafraîchir lors d’un changement. |

### `journal_audit` · 9 colonnes

**Une ligne = la trace d’une action.** Le trigger ajoute une ligne lors d’une écriture couverte. L’audit protège la trace contre les modifications et suppressions ordinaires.

`Clôture de P81 → une entrée d’audit → qui a agi, quand, quelles valeurs ont changé`

| Colonne | Exemple | Utilité |
|---|---|---|
| `id` | `814` | PK numérique générée pour identifier la trace. |
| `acteur_id` | UUID du bibliothécaire | FK facultative. Vide pour un traitement système ou un acteur non renseigné. |
| `action` | `MODIFICATION` | Catégorie de l’événement. |
| `entite` | `pret` | Nom de la table concernée. |
| `entite_id` | `P81`, ou vide pour un paramètre | UUID de la ligne concernée. La clé textuelle de `parametre` reste dans l’instantané. |
| `valeur_avant` | Instantané du prêt `EN_COURS` | Valeurs précédentes en JSON, vides à la création. |
| `valeur_apres` | Instantané de `P81` devenu `TERMINE` | Valeurs après l’action, en JSON. Permet de relire la modification. |
| `ip` | Vide dans le trigger générique | Réserve une adresse réseau si une collecte autorisée la renseigne. |
| `horodatage` | 22 décembre, 10 h | Date de l’événement, utilisée pour rechercher et ordonner les traces. |

### `stat_jour` · 7 colonnes

**Une ligne = les indicateurs d’une date.** La tâche de calcul regroupe les prêts et les demandes, puis réécrit la ligne du jour si elle existe. Le graphique peut lire directement les points quotidiens.

`pret + reservation → comptage pour une date → stat_jour → graphique`

| Colonne | Exemple | Utilité |
|---|---|---|
| `jour` | 22 décembre 2026 | PK naturelle. Une ligne par date, réutilisée lors d’un recalcul. |
| `nb_prets` | `18` | Compte les prêts dont la date de départ tombe ce jour-là. |
| `nb_retours` | `21` | Compte les lignes dont `date_retour` tombe ce jour-là. Dans le SQL actuel, cela inclut une clôture pour perte datée de ce jour. |
| `nb_retards` | `5` | Le calcul actuel compte les prêts encore ouverts lors du calcul, avec échéance antérieure au jour demandé. Voir la limite historique au §6. |
| `nb_adherents_actifs` | `36` | Compte les dossiers distincts avec un prêt couvrant la date selon la fonction actuelle. |
| `nb_reservations` | `7` | Compte les demandes créées ce jour-là. |
| `maj_le` | Nuit suivante, 2 h | Indique quand la ligne a été calculée pour la dernière fois. |

**Pourquoi sept ?** Une date identifie la ligne, cinq nombres répondent à cinq questions de pilotage et un horodatage indique la fraîcheur. Deux valeurs proches, comme `nb_prets` et `nb_retours`, mesurent des événements différents.

### `jour_fermeture` · 2 colonnes

**Une ligne = une date de fermeture exceptionnelle.** La règle hebdomadaire est dans `parametre`. Cette table traite les exceptions, par exemple un jour férié ou une fermeture d’inventaire.

`Calcul d’échéance → parametre pour les jours habituels + jour_fermeture pour les exceptions`

| Colonne | Exemple | Utilité |
|---|---|---|
| `jour` | 25 décembre 2026 | PK. Le calcul peut vérifier directement si cette date est fermée. |
| `libelle` | `Noël` | Explication lisible pour la gestion du calendrier. |

### `suggestion_acquisition` · 8 colonnes

**Une ligne = une proposition à examiner par la bibliothèque.** La file peut faire ressortir un manque durable. La suggestion rend la décision d’achat consultable.

`Demandes pour N42 + aucune copie libre → suggestion → validation, commande ou rejet`

| Colonne | Exemple | Utilité |
|---|---|---|
| `id` | UUID de la proposition | PK stable pour retrouver et traiter la suggestion. |
| `notice_id` | `N42` | FK vers l’édition concernée par le manque de copies. |
| `motif` | `File d’attente sans exemplaire disponible` | Justifie la proposition de façon lisible. |
| `nb_reservations` | `2` | Indice de demande enregistré à la création de la suggestion. |
| `statut` | `NOUVELLE`, puis `VALIDEE` | Suit la décision jusqu’à `COMMANDEE` ou `REJETEE`. |
| `traite_par` | Vide, puis UUID de l’agent | FK facultative vers le compte qui a pris la décision. |
| `traite_le` | Vide, puis 23 décembre à 11 h | Date facultative à laquelle la proposition a été traitée. |
| `cree_le` | 20 décembre, 2 h | Date à laquelle la suggestion est entrée dans la file d’acquisition. |

## 5. Les questions du professeur

| Question | Réponse à dire |
|---|---|
| **Quel est le premier geste du bibliothécaire ?** | « Il cherche Lina. Si elle vient pour la première fois, il l’inscrit. Ensuite, il ouvre son dossier pour enregistrer son prêt. » |
| **Pourquoi deux fiches pour Lina ?** | « Le dossier garde les emprunts, la carte et la validité. Le compte donne accès au portail. Dès l’inscription, les deux sont reliés. » |
| **Elle peut partir avec un livre avant de cliquer sur l’e-mail ?** | « Oui, si les règles de prêt sont remplies. Le bibliothécaire enregistre le prêt avec son compte. Lina active ensuite le sien pour consulter ou réserver en ligne. » |
| **D’où vient le numéro de carte ?** | « Le serveur fabrique le numéro de bibliothèque à l’inscription. La base empêche les doublons. La carte étudiante sert à vérifier qu’elle est étudiante. » |
| **Pourquoi une notice et des exemplaires ?** | « Je décris une édition une fois et j’identifie chaque objet avec son code-barres. Deux personnes peuvent prendre le même roman en empruntant deux copies différentes. » |
| **Où se trouve l’information sur l’emprunt ?** | « Dans une ligne de la table prêt. Elle garde le lien vers le dossier, la copie et les dates. Le titre vient de la fiche du catalogue liée à cette copie. » |
| **Pourquoi la date limite est-elle enregistrée ?** | « Lina garde la date promise le jour de son emprunt même si les règles changent ensuite. Pour savoir si elle est en retard, on compare les dates. » |
| **Pourquoi le code-barres suffit-il au retour ?** | « Une copie a au plus un prêt en cours. Quand je scanne la copie, je retrouve ce prêt et je complète la date de retour sur la même ligne. » |
| **Quelle est la différence entre réserver et emprunter ?** | « Je réserve une édition pour entrer dans sa file. Au retrait, j’emprunte l’objet mis de côté pour moi. La demande peut expirer avant qu’un livre sorte. » |
| **Pourquoi une table pour les réglages ?** | « L’administration peut changer une durée ou un quota avant un nouveau prêt. Les dates limites déjà données restent enregistrées. » |
| **Que se passe-t-il si deux agents prêtent la même copie ?** | « La base interdit deux prêts en cours sur la même copie. Le serveur explique le refus de la deuxième demande. » |
| **Pourquoi garder les anciennes lignes ?** | « Je peux retrouver un prêt rendu et l’historique d’une copie retirée. L’anonymisation protège les données du lecteur lorsque la période de conservation arrive à son terme. » |

## 6. Ce qu’on peut affirmer sur le script

**Dans la base aujourd’hui.** La base prévoit déjà un lien entre les tables `adherent` et `utilisateur`. La base impose l’unicité du numéro de bibliothèque et du code-barres. Elle interdit deux prêts en cours sur une copie et deux réservations actives pour le même dossier et la même notice. Le script sait clôturer un prêt, calculer le retard et préparer un message lorsqu’une copie est attribuée. Un message inscrit dans `notification` attend encore qu’un service l’envoie. [Tables](database/schema.sql#L139) · [Unicité](database/schema.sql#L416) · [Retour et attribution](database/schema.sql#L919)

**Décision pour l’application.** À chaque nouvelle inscription au comptoir, le serveur créera le dossier et le compte lecteur ensemble. Il demandera l’envoi de l’e-mail dès que les deux fiches seront enregistrées. Le lien ouvrira l’accès au compte existant après le choix du mot de passe. Le serveur vérifiera aussi que chaque lecteur connecté accède à son propre dossier. [F-ADH-01, F-LEC-01 à F-LEC-04 et F-RES-01](CAHIER_DES_CHARGES.md)

Le cahier décrit l’inscription et le portail. La création automatique du compte et l’envoi du lien complètent ce parcours dans le scénario de soutenance. Le script permet encore un dossier sans compte lié, et un nouveau compte y est actif par défaut avec un champ de mot de passe obligatoire. Il faudra adapter la création du compte en attente, gérer la validité du lien et brancher le service d’envoi. Le scénario décrit le fonctionnement attendu de l’application. [Dictionnaire du cahier](CAHIER_DES_CHARGES.md#L669) · [Colonnes du script actuel](database/schema.sql#L139)

### Précisions si le professeur ouvre le script

| Ce qu’il vérifie | Ce qu’on peut lui expliquer |
|---|---|
| L’échéance du 21 décembre | L’exemple suit le calcul actuel de 14 jours ouvrés à partir du 1ᵉʳ décembre, avec les week-ends fermés et aucune fermeture exceptionnelle dans la période. Le cahier formule aussi une règle de report quand l’échéance tombe sur une fermeture. Le calcul du script et le report du cahier peuvent donner des dates différentes. Le cahier fait foi (`8, RM-13). |
| L’ordre des refus au comptoir | Le cahier donne l’ordre des vérifications. Le script peut produire un premier motif différent quand plusieurs vérifications échouent à la fois (F-CIR-02). |
| La demande de réservation | Le cahier prévoit une demande sur une édition indisponible. Le parcours serveur doit compléter le contrôle de cette indisponibilité, ainsi que l’attribution après certaines annulations ou arrivées de copies (F-RES-01 et F-RES-04). |
| Le retrait et l’expiration | Le script prépare le message et peut faire expirer la demande. L’application doit brancher l’envoi et programmer la vérification à la fréquence demandée par le cahier (F-RES-03 et RM-11). |
| Le traitement de plusieurs demandes simultanées | Le script garantit l’unicité du prêt ouvert sur la copie. Le respect du quota lors de deux demandes simultanées et l’attribution d’une même copie nécessitent leurs propres protections. |
| Le retrait du fonds, les statistiques et l’anonymisation | Le parcours serveur doit appliquer les conditions de retrait et d’archivage. Certains indicateurs, réglages d’alertes et liens identifiants dans l’audit restent à vérifier ou à compléter. Le guide technique détaille ces points. |

Les exemples de ce document sont vérifiés par lecture du modèle et du script. [Guide technique](GUIDE_BASE_DE_DONNEES.md) · [Limites du modèle](MCD.md#12-limites-connues-et-points-ouverts)

### Dépôts consultés

- Le projet PostgreSQL de référence vérifie le quota en base mais utilise un compteur de stock. Pour UCT, on suit le cahier et on compte les copies réellement libres à partir de leur état, des prêts en cours et des mises de côté. [Fonctions dans init.sql](references/library-manager-app/backend/database/init.sql#L48)
- Le modèle Sequelize de référence relie un livre et un compte dans `Loan`. Le prêt UCT relie le **dossier d’adhésion** à une **copie physique**, ce qui permet de retrouver la copie précise au retour. [Associations dans Loan.js](references/library_management_system/models/Loan.js)

## 7. Le parcours à raconter à l’oral

> « Lina vient pour la première fois. Le bibliothécaire l’inscrit et l’application lui donne un numéro de bibliothèque. Elle crée aussi son compte et lui envoie un lien pour l’activer. Au comptoir, le bibliothécaire ouvre le dossier de Lina et scanne le livre. La base enregistre quel dossier a pris quelle copie, et jusqu’à quand. Chez elle, Lina active son compte. Elle retrouve le prêt déjà enregistré et peut demander une réservation. Quand elle rapporte son livre, le bibliothécaire scanne la copie et complète la date de retour sur le prêt. Si quelqu’un attend cette édition, la copie peut lui être mise de côté. »
