# La bibliothèque UCT racontée à travers le parcours de Lina

[Montrer au professeur les tables et colonnes utilisées à chaque étape](SCHEMAS_PARCOURS_BDD.md).

[Réviser tous les cas et les questions du professeur avec des exemples de données](GUIDE_REVISION_UCT.md).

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
- [Comprendre les tables](#4-les-tables-utiles-pour-raconter-lhistoire)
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
| Compte `utilisateur U17` | Même adresse e-mail que le dossier, rôle `LECTEUR`, accès en attente d’activation | Lina s’en servira pour se connecter au portail. |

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
    N["Fiche du catalogue · notice N42<br/>Les Misérables, une édition"] --> E1["Copie EX-01<br/>À remettre en état"]
    N --> E2["Copie EX-02<br/>Lina l’apporte au comptoir"]
    N --> E3["Copie EX-03<br/>Encore en rayon"]
```

La **notice** est la fiche qui décrit l’édition. L’**exemplaire** est une copie physique. La base garde son code `EX-02` dans `code_exemplaire`. Quand le personnel scanne l’étiquette, le scanner lit cette valeur. Le personnel peut aussi la saisir à la main. L’application retrouve la copie, puis suit `notice_id` pour afficher le titre. Il suffit de corriger la fiche `N42` pour corriger le titre affiché pour les trois copies.

Le bibliothécaire ouvre **d’abord le dossier `A17`**, puis scanne **la copie `EX-02`**. Le serveur a maintenant les deux informations nécessaires pour enregistrer le prêt.

```mermaid
flowchart TD
    A["Dossier ouvert · A17<br/>Qui emprunte ? Lina"] --> C{"Le prêt est-il autorisé ?"}
    E["Code lu sur l’étiquette · EX-02<br/>Quelle copie sort ?"] --> C
    C -->|Oui| P["Créer pret P81<br/>Relier le dossier et la copie<br/>Enregistrer la date limite de retour"]
    C -->|Non| R["Expliquer le refus au comptoir"]
    P --> V["Le dossier de Lina affiche le prêt de la copie EX-02"]
```

Le serveur vérifie que le dossier est actif et valide, que Lina n’est pas suspendue, que son quota lui laisse une place et qu’aucun retard ne bloque le prêt. Il vérifie aussi que la copie est prêtable et qu’elle n’a pas déjà de prêt en cours. La durée et le nombre maximum de prêts en cours viennent des réglages étudiants dans `parametre`. Par exemple, avec une limite de trois prêts, le serveur en autorise un nouveau si Lina en a moins de trois et remplit les autres conditions. Si le prêt est permis, le serveur enregistre cette nouvelle ligne.

| Ligne `pret P81` | Valeur dans l’exemple |
|---|---|
| `adherent_id` | `A17`, le dossier de Lina |
| `exemplaire_id` | L’identifiant interne de la copie dont le code est `EX-02` |
| `date_pret` et `date_echeance` | 1ᵉʳ décembre et retour attendu le 21 décembre |
| `date_retour` et `statut` | Date de retour vide. Prêt `EN_COURS`. |
| `agent_id` | Le compte du bibliothécaire qui enregistre le prêt |

Lina repart avec le livre. **Le bibliothécaire a enregistré le prêt avec son propre compte**, donc Lina peut emprunter même si son accès au portail attend encore son activation. Quand l’application recherche les livres libres, elle voit le prêt en cours de `EX-02`. Elle peut compter `EX-03` comme libre tant que cette copie est prêtable, sans prêt en cours et sans mise de côté pour un lecteur. [Prêt et contrôles, F-CIR-01 à F-CIR-03](CAHIER_DES_CHARGES.md#L311) · [Calcul de la disponibilité et contrôles en base](database/schema.sql#L712)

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

Le dossier `A17` reste le même. Lui et tous ses prêts sont déjà reliés au compte par `adherent.utilisateur_id`. [Portail lecteur, F-LEC-01 à F-LEC-04](CAHIER_DES_CHARGES.md#L392) · [Lien entre dossier et compte](database/schema.sql#L156)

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

Le portail affiche les informations déjà enregistrées par le bibliothécaire. La date vient de `pret`, le titre de `notice`. [Mes emprunts, F-LEC-02](CAHIER_DES_CHARGES.md#L392) · [Lecture des prêts](database/schema.sql#L1633)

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

Dans `reservation R31`, l’état est `EN_ATTENTE`. Les champs `exemplaire_id` et `date_expiration` restent vides jusqu’à l’attribution d’une copie. La file sert les demandes dans l’ordre où elles arrivent. Une fois la copie mise de côté, Lina reçoit un message et peut venir la chercher pendant le délai affiché. Quand elle vient la prendre, le personnel enregistre un **nouveau prêt** pour cette copie et marque la réservation comme retirée. [F-RES-01 à F-RES-05, F-LEC-03, RM-10 et RM-11](CAHIER_DES_CHARGES.md) · [Tables de prêt et de réservation](database/schema.sql#L258)

## 3. Lina rapporte le livre au comptoir

Entre-temps, Noé a emprunté l’autre copie disponible des *Misérables*, `EX-03`. `EX-01` est toujours mise de côté pour être remise en état. Samir puis Aya ont réservé l’édition `N42`. Samir est le premier dans la file.

Le 22 décembre, Lina rend `EX-02`. Le bibliothécaire scanne le **livre**. Le code lu sur l’étiquette suffit, car la base retrouve le seul prêt en cours de cette copie. Ce prêt contient déjà le dossier de Lina.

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

La demande de Samir passe à `PRETE`, reçoit le lien vers `EX-02` et une date limite de retrait. Avec le réglage de 48 heures, une copie mise de côté le 22 décembre à 10 h est à retirer avant le 24 à 10 h. Si Samir ne vient pas, la demande expire et la copie peut aller à Aya. [Retour, F-CIR-04 et F-CIR-06](CAHIER_DES_CHARGES.md#L311) · [File, F-RES-02 et F-RES-03](CAHIER_DES_CHARGES.md#L349) · [Retour et attribution en base](database/schema.sql#L915)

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

## 4. Les tables utiles pour raconter l’histoire

[Voir comment un e-mail est envoyé et comment un graphique est construit](NOTIFICATIONS_ET_GRAPHIQUES.md).

Une table regroupe des fiches du même type. Par exemple, chaque ligne de `pret` raconte un emprunt. Voici les tables à connaître pour suivre Lina.

| Table | Ce qu’on y retrouve dans l’histoire |
|---|---|
| `adherent` | Le dossier de Lina. Son nom, son numéro de bibliothèque, sa catégorie « Étudiante », la fin de validité de son adhésion et le lien vers son compte. |
| `utilisateur` | Le compte qui lui permet de se connecter. Il utilise l’adresse e-mail donnée au comptoir. |
| `notice` | La fiche d’une édition, avec par exemple le titre, le résumé et la cote. |
| `exemplaire` | La copie physique, avec son code d’exemplaire, son emplacement et son état. |
| `pret` | Le dossier qui a emprunté, la copie emportée et les dates du prêt. |
| `reservation` | Le dossier de la personne qui attend, la fiche du livre et la copie mise de côté lorsqu’elle est attribuée. |

### Une seule adresse e-mail pour Lina

La même adresse sert à **recevoir les messages** de la bibliothèque et à **se connecter** au portail. Lina la donne une seule fois au comptoir. Le serveur inscrit cette même adresse dans son dossier et dans son compte. Si Lina change d’adresse, l’application doit mettre à jour les deux fiches ensemble. Le script actuel contient bien deux champs `email` et chacun a sa propre vérification de doublons. C’est donc à l’application de maintenir la même adresse dans les deux fiches. [Inscription et accès lecteur](CAHIER_DES_CHARGES.md#L292) · [Vérifications d’unicité dans la base](database/schema.sql#L412)

### Une notice peut avoir plusieurs genres

Si le bibliothécaire coche **Roman** et **Historique** sur la fiche des *Misérables*, l’application enregistre deux liens dans `notice_genre`. Lina retrouve le livre avec l’un ou l’autre filtre. La table `genre` contient la liste commune des choix. La cote, par exemple `843 HUG`, reste sur la notice. [F-CAT-01 et F-CAT-05](CAHIER_DES_CHARGES.md#L280)

### La cote classe le livre. La localisation indique où est la copie.

| Information | Exemple | Ce qu’elle dit à Lina |
|---|---|---|
| Cote de la fiche du livre | `843 HUG` | « Voici le repère à chercher sur l’étiquette. » Les copies de cette édition partagent la cote. |
| Localisation d’une copie | Rayon A3, étagère 02 | « Voici où se trouve cette copie. » Si le personnel la déplace, il change son emplacement. La cote reste la même. |

Au comptoir, le bibliothécaire scanne le **code-barres** pour reconnaître la copie exacte. [Catalogue, F-CAT-03 et F-CAT-04](CAHIER_DES_CHARGES.md#L280) · [Fiche et copie dans la base](database/schema.sql#L180)

### Un livre à remettre en état et un prix facultatif

Si la couverture d’`EX-01` se détache, le personnel peut la mettre de côté pour la consolider. Le statut **« À remettre en état »** et le code `A_REMETTRE_EN_ETAT` du cahier et de la base signifient que cette copie ne peut être prêtée ni attribuée à une réservation le temps de l’intervention. La file d’attente de l’édition reste ouverte selon les règles de réservation. [RM-18](CAHIER_DES_CHARGES.md#L485)

Le prix est **facultatif**. Si personne ne connaît le prix de la copie, le champ reste vide (`NULL` dans la base) et le bibliothécaire peut enregistrer la copie. Un champ vide signifie « prix inconnu ». `0` signifie que la valeur renseignée est zéro. [Champ prix de l’exemplaire](database/schema.sql#L238)

### Ce que contient la colonne de recherche

Quand le personnel enregistre le titre *Les Misérables*, la base prépare une petite fiche de mots pour la recherche. Elle part du titre, du sous-titre, du résumé et de la cote. Dans `notice.recherche`, ces mots sont enregistrés sous une forme raccourcie, sans accents, avec un repère indiquant leur importance. Par exemple, pour *Les Misérables*, on peut lire l’idée ainsi : **« miserabl », mot du titre, priorité forte**. La colonne a un format prévu pour la recherche (`tsvector` dans PostgreSQL). Personne ne remplit cette colonne au comptoir.

Quand Lina tape « miserables », le catalogue doit préparer sa saisie de la même façon, puis la comparer aux mots déjà préparés pour les fiches. Cela permet de retrouver *Les Misérables*. Le script prépare et indexe déjà la colonne. L’écran de recherche et l’envoi de la recherche à la base font partie de l’application. [Recherche du catalogue, F-CAT-04](CAHIER_DES_CHARGES.md#L283) · [Préparation des mots dans la base](database/schema.sql#L1425)

### Désactiver un dossier et masquer l’identité de l’adhérent

Ici, le **dossier est la fiche de l’adhérent**. Si le personnel désactive celui de Lina aujourd’hui, ses vrais nom et coordonnées restent enregistrés. Son dossier devient `INACTIF` et bloque les nouveaux prêts et réservations. Le prêt déjà en cours reste suivi.

Désactiver le dossier conserve les coordonnées de Lina et son historique. Le personnel habilité peut encore le consulter pour suivre un prêt ou rouvrir l’adhésion. L’établissement fixe les durées de conservation et le traitement des données à leur terme avant l’utilisation de vrais dossiers. [Désactivation, F-ADH-05](CAHIER_DES_CHARGES.md#L304) · [Conservation, RM-17](CAHIER_DES_CHARGES.md#L484)

### Les autres tables en une phrase chacune

| Tables | À quoi elles servent |
|---|---|
| `auteur`, `genre`, `notice_auteur` et `notice_genre` | Garder les fiches des auteurs et des genres, puis les relier aux livres du catalogue. |
| `notification` | Préparer et suivre des messages, par exemple quand une réservation est prête. |
| `sanction` | Mémoriser pourquoi un lecteur est suspendu et pendant quelle période. |
| `parametre` et `jour_fermeture` | Garder les réglages de la bibliothèque et ses dates de fermeture. |
| `journal_audit` | Retrouver qui a effectué une action et à quel moment. |
| `stat_jour` | Garder les chiffres de chaque jour pour les graphiques. |
| `suggestion_acquisition` | Signaler un titre très demandé, puis suivre la décision et la commande. [Exemple de la file d’attente à la réception](GUIDE_REVISION_UCT.md#suggestion_acquisition--de-la-file-dattente-au-nouveau-livre). |

Les colonnes détaillées restent consultables dans le [guide technique](GUIDE_BASE_DE_DONNEES.md) et le [script de la base](database/schema.sql#L132).

## 5. Les questions du professeur

| Question | Réponse à dire |
|---|---|
| **Quel est le premier geste du bibliothécaire ?** | « Il cherche Lina. Si elle vient pour la première fois, il l’inscrit. Ensuite, il ouvre son dossier pour enregistrer son prêt. » |
| **Pourquoi deux fiches pour Lina ?** | « Le dossier garde les emprunts, la carte et la validité. Le compte donne accès au portail. Dès l’inscription, les deux sont reliés. » |
| **Elle peut partir avec un livre avant de cliquer sur l’e-mail ?** | « Oui, si les règles de prêt sont remplies. Le bibliothécaire enregistre le prêt avec son compte. Lina active ensuite le sien pour consulter ou réserver en ligne. » |
| **D’où vient le numéro de carte ?** | « Le serveur fabrique le numéro de bibliothèque à l’inscription. La base empêche les doublons. La carte étudiante sert à vérifier qu’elle est étudiante. » |
| **Pourquoi une notice et des exemplaires ?** | « Je décris une édition une fois et j’identifie chaque objet avec son code d’exemplaire. Deux personnes peuvent prendre le même roman en empruntant deux copies différentes. » |
| **Où se trouve l’information sur l’emprunt ?** | « Dans une ligne de la table prêt. Elle garde le lien vers le dossier, la copie et les dates. Le titre vient de la fiche du catalogue liée à cette copie. » |
| **Pourquoi la date limite est-elle enregistrée ?** | « Lina garde la date promise le jour de son emprunt même si les règles changent ensuite. Pour savoir si elle est en retard, on compare les dates. » |
| **Pourquoi le code d’exemplaire suffit-il au retour ?** | « Une copie a au plus un prêt en cours. Quand je scanne la copie, je retrouve ce prêt et je complète la date de retour sur la même ligne. » |
| **Quelle est la différence entre réserver et emprunter ?** | « Je réserve une édition pour entrer dans sa file. Au retrait, j’emprunte l’objet mis de côté pour moi. La demande peut expirer avant qu’un livre sorte. » |
| **Pourquoi une table pour les réglages ?** | « L’administration peut changer une durée ou un quota avant un nouveau prêt. Les dates limites déjà données restent enregistrées. » |
| **Que se passe-t-il si deux agents prêtent la même copie ?** | « La base interdit deux prêts en cours sur la même copie. Le serveur explique le refus de la deuxième demande. » |
| **Pourquoi garder les anciennes lignes ?** | « Je peux retrouver un prêt rendu et l’historique d’une copie retirée. Un dossier désactivé garde aussi ses coordonnées pendant la durée fixée par l’établissement. » |

## 6. Ce qu’on peut affirmer sur le script

**Dans la base aujourd’hui.** La base prévoit déjà un lien entre les tables `adherent` et `utilisateur`. La base impose l’unicité du numéro de bibliothèque et du code d’exemplaire. Elle interdit deux prêts en cours sur une copie et deux réservations actives pour le même dossier et la même notice. Le script sait clôturer un prêt, calculer le retard et préparer un message lorsqu’une copie est attribuée. Un message inscrit dans `notification` attend encore qu’un service l’envoie. [Tables](database/schema.sql#L139) · [Unicité](database/schema.sql#L412) · [Retour et attribution](database/schema.sql#L915)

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
| Le retrait du fonds, les statistiques et les archives | Le parcours serveur doit appliquer les conditions de retrait et d’archivage. Les durées de conservation et les accès aux dossiers désactivés et à leurs traces d’audit sont à définir avant la mise en production. Le guide technique détaille ces points. |

Les exemples de ce document sont vérifiés par lecture du modèle et du script. [Guide technique](GUIDE_BASE_DE_DONNEES.md) · [Limites du modèle](MCD.md#12-limites-connues-et-points-ouverts)

### Dépôts consultés

- Le projet PostgreSQL de référence vérifie le quota en base mais utilise un compteur de stock. Pour UCT, on suit le cahier et on compte les copies réellement libres à partir de leur état, des prêts en cours et des mises de côté. [Fonctions dans init.sql](references/library-manager-app/backend/database/init.sql#L48)
- Le modèle Sequelize de référence relie un livre et un compte dans `Loan`. Le prêt UCT relie le **dossier d’adhésion** à une **copie physique**, ce qui permet de retrouver la copie précise au retour. [Associations dans Loan.js](references/library_management_system/models/Loan.js)

## 7. Le parcours à raconter à l’oral

> « Lina vient pour la première fois. Le bibliothécaire l’inscrit et l’application lui donne un numéro de bibliothèque. Elle crée aussi son compte et lui envoie un lien pour l’activer. Au comptoir, le bibliothécaire ouvre le dossier de Lina et scanne le livre. La base enregistre quel dossier a pris quelle copie, et jusqu’à quand. Chez elle, Lina active son compte. Elle retrouve le prêt déjà enregistré et peut demander une réservation. Quand elle rapporte son livre, le bibliothécaire scanne la copie et complète la date de retour sur le prêt. Si quelqu’un attend cette édition, la copie peut lui être mise de côté. »
