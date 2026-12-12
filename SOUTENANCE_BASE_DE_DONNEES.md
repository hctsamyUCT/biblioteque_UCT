# La bibliothèque UCT, du livre en rayon à la base de données

**L’idée à expliquer en premier.** La notice décrit une édition. L’exemplaire identifie une copie. Le prêt mémorise qui a pris cette copie. La réservation mémorise qui attend une copie de cette édition.

| Pour le groupe | Pour la soutenance |
|---|---|
| [Comprendre la notice et l’exemplaire](#1-une-notice-trois-exemplaires) | [Répondre aux questions du professeur](#5-les-questions-du-professeur) |
| [Suivre les actions de Lina](#2-de-linscription-au-retour) | [Distinguer ce que le SQL garantit et ce qui reste à intégrer](#6-ce-quon-peut-affirmer-sur-le-script) |
| [Expliquer les 17 tables et leurs colonnes](#4-les-17-tables-et-leurs-colonnes) | [Conclure sur le choix du modèle](#7-pourquoi-ce-modèle-convient-à-la-bibliothèque-uct) |

Lina, Noé, Samir et Aya sont fictifs. `N42`, `A17`, `P81` et `R21` sont des identifiants abrégés pour les schémas. La base utilise des UUID pour ces lignes. Les règles métier viennent du [cahier des charges](CAHIER_DES_CHARGES.md), les relations du [MCD](MCD.md) et les comportements techniques du [script PostgreSQL](database/schema.sql). Ce document reprend le scénario du [guide d’origine](GUIDE_BASE_DE_DONNEES.md) sous une forme adaptée à l’oral.

## 1. Une notice, trois exemplaires

```text
CATALOGUE                            RAYON ET COMPTOIR

                               ┌───► exemplaire EX-01 · en réparation
notice N42 · Les Misérables ────┼───► exemplaire EX-02 · prêté à Lina
ISBN, titre, éditeur, résumé    └───► exemplaire EX-03 · libre en rayon

1 fiche descriptive                   3 objets identifiables
                                     1 copie libre à cet instant
```

Chaque copie porte `notice_id = N42`. Le chemin inverse permet de lire le titre d’un livre à partir de son code-barres.

```mermaid
erDiagram
    NOTICE ||--o{ EXEMPLAIRE : "décrit"
    EXEMPLAIRE ||--o{ PRET : "a pour historique"
    ADHERENT ||--o{ PRET : "emprunte"
    NOTICE ||--o{ RESERVATION : "constitue la file"
    ADHERENT ||--o{ RESERVATION : "demande"
    EXEMPLAIRE |o--o{ RESERVATION : "peut être affecté"
    UTILISATEUR |o--o| ADHERENT : "peut ouvrir le portail"
```

`||` veut dire exactement un, `o|` zéro ou un et `o{` zéro à plusieurs. Un exemplaire a une seule notice. Une notice peut attendre sa première livraison. Un exemplaire peut avoir beaucoup de prêts **successifs**, avec **au plus un prêt actif** (`F-CAT-03`, §12.5).

### Ce qu’un nombre seul fait perdre

| Conception | Ce que je peux dire au comptoir | Ce que ça implique |
|---|---|---|
| Une fiche avec `stock_disponible = 1` | « Il reste une copie. » | Le nombre, seul, ne donne ni son code-barres, ni le rayon, ni l’historique de la copie réparée. |
| Une ligne complète par copie dans une seule table | « Je scanne `EX-03`. » | Trois copies répètent le titre, le résumé et l’éditeur. Une correction doit toucher trois lignes. Une fiche sans copie devient difficile à représenter avec ce découpage. |
| Une `notice` et trois `exemplaire` | « Je scanne `EX-03`, et le titre m’est donné par `N42`. » | La description se corrige une fois. La réparation cible une copie. Les prêts restent rattachés au bon objet. |

```mermaid
flowchart LR
    E["exemplaire<br/>Statut physique DISPONIBLE"] --> V{"La copie est-elle libre ?"}
    P["pret<br/>Chercher un prêt EN_COURS"] --> V
    R["reservation<br/>Chercher une affectation PRETE"] --> V
    V -->|Aucun des deux| O["Compter cette copie comme libre"]
    V -->|Prêt ou mise de côté| N["Copie indisponible au public"]
```

On applique le calcul aux exemplaires physiquement `DISPONIBLE`. Une copie `EN_REPARATION`, `EN_TRANSFERT`, `PERDU` ou `RETIRE` est écartée. Une copie mise de côté peut être prêtée au lecteur auquel elle est affectée, sous réserve de son éligibilité. Un prêt ordinaire laisse le statut physique de la copie tel quel. [Calcul de disponibilité](database/schema.sql#L716) · [Vue du catalogue](database/schema.sql#L1654)

> **Phrase pour le prof.** « Avec un compteur, je connais une quantité. Avec un exemplaire par objet, je peux scanner la bonne copie, la suivre au comptoir et retrouver qui l’a empruntée. Je compte ensuite les copies réellement libres à partir des prêts, des mises de côté et de l’état du fonds. »

## 2. De l’inscription au retour

Une **lecture** consulte une ligne. Une **création** ajoute une ligne. Une **mise à jour** complète une ligne existante. Les liens font circuler l’information par les identifiants. Par exemple, `pret.adherent_id` permet d’aller chercher la carte dans `adherent`.

### A. Le personnel prépare le rayon et inscrit Lina

```mermaid
flowchart LR
    B["Bibliothécaire"] -->|Crée la fiche| N["notice N42<br/>Les Misérables"]
    A["auteur<br/>Victor Hugo"] --- NA["notice_auteur"] --- N
    G["genre<br/>Roman"] --- NG["notice_genre"] --- N
    N -->|notice_id| X["exemplaire<br/>EX-01, EX-02, EX-03"]
    B -->|Inscrit Lina et attribue une carte| D["adherent A17<br/>Carte C-2026-0142"]
    U["utilisateur<br/>Compte portail de Lina"] -.->|Lien facultatif| D
```

1. Une fiche `notice` et trois lignes `exemplaire` entrent au catalogue. On réutilise Victor Hugo et le genre Roman s’ils existent. On ajoute un lien dans `notice_auteur` et un dans `notice_genre`.
2. Le personnel saisit les informations de Lina. Le serveur doit générer son numéro de carte et PostgreSQL en impose l’unicité. `adherent.type = ETUDIANT` donne accès aux règles étudiantes. Aucun prêt n’existe encore.
3. Si Lina utilise le portail, le compte `utilisateur` peut être relié par `adherent.utilisateur_id`. Le serveur vérifie le mot de passe à partir de son empreinte et contrôle le rôle. L’inscription est faite par le personnel. La procédure d’activation du compte lecteur reste à définir.

**Pour situer les droits.** `LECTEUR` est un rôle d’accès au site. `ETUDIANT` est un type de dossier qui détermine des règles de prêt. Un membre du personnel peut avoir uniquement un compte. L’invité consulte le catalogue sans compte. [Cahier §4, `F-CAT-01`, `F-CAT-03`, `F-ADH-01`, `F-ADM-01`, `RM-16`](CAHIER_DES_CHARGES.md)

### B. Lina prend `EX-02` au comptoir

```mermaid
flowchart TD
    C["Carte C-2026-0142"] --> A["adherent A17"]
    CB["Scan EX-02"] --> E["exemplaire EX-02"]
    A --> V{"Le prêt est-il autorisé ?"}
    E --> V
    L["Lire pret, sanction,<br/>reservation et parametre"] --> V
    V -->|Refus| F["Message au comptoir<br/>Aucun prêt ajouté"]
    V -->|Accord| H["Calculer l’échéance<br/>parametre et jour_fermeture"]
    H --> P["Créer pret P81<br/>A17, EX-02, échéance, agent"]
    P --> J["Ajouter une trace<br/>journal_audit"]
    P --> D["Recalculer à la lecture<br/>EX-02 est pris"]
```

Le diagramme montre les dépendances de l’opération. Le trigger actuel calcule l’échéance lorsqu’elle est omise, puis appelle le contrôle d’éligibilité avant l’écriture. Le cas illustré utilise la durée SQL de **14 jours ouvrés**, avec samedi et dimanche fermés et aucune fermeture exceptionnelle dans la période.

| Donnée inscrite dans `pret P81` | Exemple lisible au comptoir |
|---|---|
| `adherent_id` et `exemplaire_id` | Dossier `A17` et copie `EX-02` |
| `date_pret` et `date_echeance` | 1ᵉʳ décembre 2026 → 21 décembre 2026 |
| `date_retour`, `statut`, `nb_prolongations` | Vide, `EN_COURS`, `0` |
| `agent_id` | Identifiant du compte du bibliothécaire |

**Les sept questions du comptoir**, dans l’ordre demandé par `F-CIR-02`.

```text
1 Dossier actif ? → 2 Adhésion valide ? → 3 Aucune suspension ?
→ 4 Place dans le quota ? → 5 Aucun retard bloquant ?
→ 6 Copie prêtable ? → 7 Aucun autre prêt actif sur la copie ?
```

Exemple de refus. Lina possède déjà trois prêts actifs. Avec le quota étudiant de trois, le système indique « quota atteint » et ne crée aucune ligne `pret`. `F-CIR-01`, `F-CIR-02`, `F-CIR-03`, `RM-01`, `RM-04`, `RM-08`, `RM-13`. [Contrôle et création du prêt](database/schema.sql#L742)

### C. Samir et Aya réservent quand les copies libres sont épuisées

Après le prêt de Lina, Noé emprunte `EX-03`. `EX-01` est toujours en réparation. Samir réserve la notice à 14 h, puis Aya à 14 h 05. Chacun obtient une ligne `reservation` avec `notice_id = N42`, son `adherent_id`, son heure et `statut = EN_ATTENTE`. `exemplaire_id` et `date_expiration` sont encore vides.

```text
Les Misérables · 0 copie libre

14 h 00  Samir · R21 ───► 1er en attente
14 h 05  Aya   · R22 ───► 2e en attente

Tri par date_demande, puis id en cas d’égalité.
Le rang affiché est obtenu à la lecture de la file.
```

Même couple lecteur–notice, une seule réservation active. Le quota par lecteur vaut trois par défaut. La file concerne cette édition. Une copie de cette notice lui sera affectée lorsque le système sert la file. `F-RES-01`, `F-RES-05`, `RM-10`. [Index et garanties](database/schema.sql#L429) · [Calcul du rang](database/schema.sql#L1740)

### D. Lina rend `EX-02`. La ligne de prêt reste en base

```mermaid
flowchart TD
    S["Scan du code-barres EX-02"] --> P["Retrouver pret P81<br/>et le verrouiller pour la clôture"]
    P --> R["Mettre à jour P81<br/>TERMINE, retour le 22 décembre"]
    R --> J["journal_audit<br/>Trace de la clôture"]
    R --> T{"Retour après l’échéance ?"}
    T -->|Oui| SA["Créer sanction pour Lina<br/>et notification de sanction"]
    T -->|Non| F{"Une demande attend N42 ?"}
    SA --> F
    F -->|Oui| Q["reservation R21 devient PRETE<br/>EX-02 est mis de côté pour Samir"]
    Q --> N["notification<br/>Avertir Samir du retrait"]
    F -->|Non| L["EX-02 peut redevenir libre<br/>si le statut physique le permet"]
```

L’échéance était le 21 décembre, le retour le 22. Le système constate **un jour de retard** et applique le barème de suspension (`RM-09`). Dans cet exemple, seul `EX-02` se libère. La file l’affecte à Samir, qui conserve **48 h** pour venir le retirer (`RM-11`). Si l’affectation a lieu le 22 décembre à 10 h, la limite est le 24 à 10 h. La copie reste indisponible au public pendant la mise de côté.

```text
Samir vient       → créer un nouveau pret pour Samir et EX-02
                  → passer R21 de PRETE à RETIREE

Samir ne vient pas → le traitement d’expiration passe R21 à EXPIREE
                   → réexamine la file et, si EX-02 est libre, l’affecte à Aya
```

**Deux scans du même retour.** La fonction verrouille le prêt actif. Une fois la clôture réussie, un nouveau scan ne retrouve plus de prêt en cours. [Retour au comptoir `F-CIR-04`](database/schema.sql#L950) · [Attribution et alerte `F-RES-02`](database/schema.sql#L1082) · [Expiration `F-RES-03`](database/schema.sql#L1174)

### E. Les variantes à connaître

| Situation | La base lit | La base écrit |
|---|---|---|
| Lina demande une prolongation avant l’échéance | `pret`, `exemplaire`, `reservation`, `parametre`, `jour_fermeture` | Échéance et `nb_prolongations` du même prêt, puis audit. Avec les réglages initiaux, une seule prolongation de sept jours ouvrés dans le SQL. Une réservation active sur le titre bloque l’opération (`RM-07`, `RM-12`). |
| La date d’échéance est dépassée et la copie est encore dehors | `pret.date_echeance` et `pret.statut` | Le simple passage du temps ne modifie pas `pret`. `vue_pret` affiche le retard. Le traitement d’alertes peut créer une relance dans `notification` (`F-CIR-06`, `RM-15`). |
| Le personnel déclare `EX-02` perdu pendant le prêt | `pret`, `exemplaire` | Le prêt est clôturé en `PERDU` avec une date de clôture dans `date_retour`, la copie passe à `PERDU` et une notification est mise en file. La sanction pour perte prévue par `F-CIR-09` reste à intégrer dans le parcours. |
| L’administration ferme exceptionnellement un jour | `parametre` pour les fermetures hebdomadaires | Une ligne `jour_fermeture`. Le calcul d’une nouvelle échéance en tient compte (`F-ADM-07`, `RM-13`). |
| L’administration change la durée étudiante | `parametre`, compte de l’agent | Une ligne `parametre` est mise à jour et l’audit reçoit une ligne. Une échéance déjà enregistrée reste valable (`F-ADM-03`). |
| Le traitement de nuit prépare le tableau de bord | `pret`, `reservation` | Une ligne `stat_jour` est créée ou recalculée pour la date. Les KPI instantanés ont aussi leur propre vue (§13). |
| La file accumule au moins deux réservations actives et aucune copie libre | `reservation`, `exemplaire`, prêts et affectations, suggestions existantes | Le traitement peut ouvrir une `suggestion_acquisition`. Une commande validée et une copie réellement reçue sont deux étapes séparées (`F-INN-03`). |

### Combien de suppressions pour ces parcours ? Zéro ligne métier effacée

| Geste du personnel ou du lecteur | Ce qui arrive à la ligne |
|---|---|
| Rendre un livre | `pret` passe à `TERMINE`. |
| Annuler une demande | `reservation` passe à `ANNULEE`. Le parcours doit gérer la remise en file si une copie était affectée. |
| Retirer une copie | `exemplaire` passe à `RETIRE`. L’historique de ses prêts reste consultable. |
| Archiver un titre | `notice` passe à `ARCHIVE` après le contrôle métier des prêts et réservations. |
| Désactiver un compte ou un dossier | `utilisateur` ou `adherent` passe à `INACTIF` selon l’objet visé. |
| Appliquer la politique de conservation | Les données nominatives doivent être anonymisées en gardant les liens utiles à l’historique. Voir les limites de l’implémentation au §6. |

Le SQL refuse explicitement la suppression sur **six tables** (`adherent`, `notice`, `exemplaire`, `pret`, `sanction`, `notification`) et protège séparément `journal_audit` contre suppression et modification. La règle métier couvre aussi les autres parcours. Les privilèges du rôle applicatif figurent dans une annexe commentée du script. [`F-CAT-07`, `F-ADH-05`, `F-ADH-08`, `RM-17`](CAHIER_DES_CHARGES.md) · [Protections du SQL](database/schema.sql#L1562)

## 3. Comment la base reconstitue un écran

```mermaid
flowchart LR
    A["adherent A17<br/>Lina et sa carte"] ---|adherent_id| P["pret P81<br/>Dates et état du prêt"]
    P ---|exemplaire_id| E["exemplaire EX-02<br/>Code-barres de la copie"]
    E ---|notice_id| N["notice N42<br/>Les Misérables"]
    P --> V["vue_pret<br/>Une lecture rassemble les données"]
    V --> I["Écran d’historique<br/>Lina · Les Misérables · EX-02 · rendu le 22/12"]
```

| Ce que l’écran veut savoir | D’où vient la réponse |
|---|---|
| « Où est mon livre ? » | `notice.cote` donne le classement bibliographique. `exemplaire.localisation` indique le rayon de cette copie. |
| « Combien y en a-t-il de libres ? » | `vue_notice_disponibilite` compte les copies qui satisfont le calcul de disponibilité. `nb_exemplaires` compte les copies du fonds, réparation comprise, pertes et retraits écartés. |
| « Pourquoi mon prochain prêt est-il refusé ? » | `vue_adherent_dossier` aide à lire le dossier. Le serveur et le contrôle de création du prêt prennent la décision. |
| « Suis-je en retard ? » | `vue_pret` compare la date du jour avec l’échéance des prêts ouverts. L’écart d’un prêt déjà rendu se retrouve en comparant ses dates de retour et d’échéance. |
| « Où suis-je dans la file ? » | `vue_file_attente` classe les demandes `EN_ATTENTE` ou `PRETE`. La distribution choisit la première demande encore `EN_ATTENTE`. |
| « Qui a modifié cette règle ? » | `journal_audit` donne la date, l’acteur et les valeurs avant et après lorsqu’elles existent. |
| « Le volume des prêts augmente-t-il ? » | `stat_jour` sert aux séries quotidiennes. `vue_kpi` donne des compteurs à l’instant de lecture. `vue_rotation_notice` et `fn_top_notices` se fondent sur les prêts reliés aux titres. |

Une **clé primaire** identifie une ligne. Une **clé étrangère** garde le lien vers une autre ligne. Une **jointure** suit ce lien pour lire les informations ensemble. Une **vue** est une lecture préparée. Un **trigger** déclenche une vérification ou un effet lors d’une écriture. Une **transaction** valide l’ensemble de ses écritures ou les annule si l’opération échoue.

## 4. Les 17 tables et leurs colonnes

**PK** = clé primaire. **FK** = clé étrangère. **Vide** = la colonne accepte `NULL`. Une colonne facultative permet de conserver un fait même si un détail manque. Les exemples de valeurs correspondent aux colonnes du [script PostgreSQL, section 2](database/schema.sql#L132).

### `utilisateur` · 9 colonnes

**Une ligne = un compte.** Le serveur lit ce compte à la connexion et pour les droits. Les autres tables peuvent référencer le compte d’un agent qui intervient.

`Connexion → utilisateur → vérifier l’empreinte et le rôle → accès autorisé selon le profil`

| Colonne | Exemple | Utilité |
|---|---|---|
| `id` | UUID de Lina | PK stable du compte. Relie le portail au dossier ou une action à son agent. |
| `email` | `lina@example.invalid` | Identifiant de connexion. Unique dans cette table sans distinction de casse. |
| `mot_de_passe_hash` | Empreinte Argon2id | Permet au serveur de vérifier le mot de passe fourni. |
| `role` | `LECTEUR` | Définit les permissions du compte. Valeurs possibles aussi `BIBLIOTHECAIRE` et `ADMIN`. |
| `statut` | `ACTIF` | Indique l’état du compte. `INACTIF` et `VERROUILLE` permettent d’en bloquer l’accès. |
| `mfa_actif` | `false` | Signale l’activation du second facteur. Sa vérification relève du serveur. |
| `derniere_connexion` | 1ᵉʳ décembre, 9 h | Vide avant la première connexion. Donne un repère de suivi du compte. |
| `cree_le` | 1ᵉʳ septembre, 9 h | Date technique de création du compte. |
| `modifie_le` | 1ᵉʳ décembre, 9 h | Date technique de sa dernière mise à jour. |

### `adherent` · 15 colonnes

**Une ligne = un dossier d’emprunt.** Le personnel l’ouvre à l’inscription. Le comptoir le retrouve par carte. Les prêts, réservations, sanctions et messages gardent ce lien.

`Carte C-2026-0142 → adherent A17, type ETUDIANT → lire la durée et le quota dans parametre`

| Colonne | Exemple | Utilité |
|---|---|---|
| `id` | `A17` | PK stable utilisée par l’historique, même si les coordonnées changent. |
| `numero_carte` | `C-2026-0142` | Identifiant de la carte, unique pour retrouver le dossier au scan. |
| `nom` | `Martin` | Identifie et permet de rechercher le dossier au comptoir. |
| `prenom` | `Lina` | Aide à distinguer les dossiers et à afficher le bon nom. |
| `type` | `ETUDIANT` | Sélectionne les règles étudiantes, enseignantes ou externes. |
| `email` | `lina@example.invalid` | Adresse de contact. Unique séparément de `utilisateur.email`. |
| `telephone` | Vide ou numéro renseigné | Contact facultatif au comptoir. |
| `filiere` | `Informatique` | Information facultative du dossier, exploitable pour des analyses par filière. |
| `date_inscription` | 1ᵉʳ septembre 2026 | Date de début de l’adhésion, distincte de l’insertion informatique du dossier. |
| `date_validite` | 31 août 2027 | Date limite de validité vérifiée par le parcours de prêt. Doit être postérieure à l’inscription. |
| `statut` | `ACTIF` | État du dossier. La validité et les périodes de sanction servent aussi au contrôle. |
| `utilisateur_id` | UUID du compte de Lina | FK facultative et unique. Relie un compte à au plus un dossier. |
| `anonymise_le` | Vide puis date de traitement | Marque le traitement d’anonymisation et écarte la ligne des prochains passages. |
| `cree_le` | 1ᵉʳ septembre, 9 h 02 | Date d’entrée du dossier dans la base. |
| `modifie_le` | 3 octobre, 15 h | Date de sa dernière mise à jour, par exemple lors d’un renouvellement. |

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
| `type` | `RESERVATION_DISPONIBLE` ou `ALERTE_J3` | Indique pourquoi le message a été préparé. |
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

Les réponses sont formulées pour pouvoir être dites à voix haute. Le §6 donne les précisions à utiliser si la question porte sur l’implémentation actuelle.

### Catalogue et structure

| Question | Réponse courte à dire |
|---|---|
| **Pourquoi `notice` et `exemplaire` ?** | « La notice décrit l’édition une fois. L’exemplaire décrit ce qui varie par copie, comme son code-barres, son emplacement et son état. Je prête l’objet et j’affiche le titre par le lien vers la notice. » |
| **Pourquoi refuser le compteur incrémenté au retour ?** | « Je veux identifier les objets disponibles et expliquer pourquoi les autres sont bloqués. Je calcule la quantité depuis l’inventaire et les opérations, ce qui évite de maintenir un second état synchronisé à chaque retour, affectation ou réparation. » |
| **Pourquoi ne pas répéter le titre dans chaque copie ?** | « Je ferais plusieurs mises à jour pour une seule correction bibliographique. Avec une fiche commune, une correction est lue par toutes les copies. » |
| **Pourquoi accepter une notice sans copie ?** | « La fiche peut être préparée avant la livraison. Le modèle permet d’indiquer zéro copie sans créer de faux code-barres. » |
| **Deux éditions du même roman ?** | « Je peux cataloguer deux notices avec des ISBN ou des descriptions d’édition différents. Chaque copie rejoint la bonne notice. Le titre peut être commun. » |
| **ISBN, code-barres, UUID ou titre ?** | « L’ISBN identifie une édition quand il existe. Le code-barres identifie l’objet au comptoir. La clé UUID garde le lien interne stable même si une valeur métier est corrigée. Le titre reste un libellé de recherche. » |
| **Pourquoi des tables pour les auteurs et les genres ?** | « Un auteur peut signer plusieurs titres, et un titre en avoir plusieurs. Un genre peut classer plusieurs titres, et un titre relever de plusieurs genres. Les fiches sont réutilisables et les liens peuvent être contrôlés. » |
| **Pourquoi deux tables d’association ?** | « Chaque ligne représente un lien typé. La clé combinée interdit le même lien deux fois. Une signature a aussi un attribut utile, l’ordre des auteurs. » |
| **Pourquoi `etat`, `statut`, `cote` et `localisation` ?** | « Une copie peut être usée et prêtable. Son état décrit l’usure, son statut décrit sa situation dans le fonds. La cote classe le document et la localisation dit où chercher cette copie. » |
| **Pourquoi 17 tables ? Est-ce trop ?** | « Chaque ligne représente un fait distinct. Les deux tables d’association ont seulement deux ou trois colonnes. Les fusionner avec les titres créerait des listes difficiles à valider ou de la répétition. » |
| **Pourquoi exactement sept colonnes dans `stat_jour` ?** | « J’ai une date pour identifier la ligne, cinq mesures du tableau de bord et l’heure du dernier calcul. Je peux défendre chacune par un besoin d’affichage ou de recalcul. » |
| **Est-ce normalisé ?** | « J’ai isolé les faits réutilisables et les relations multiples. Le titre dépend de la notice, le rayon de la copie et les dates du prêt. J’ai aussi des données dérivées assumées, comme la recherche indexée et les agrégats de pilotage. » |
| **Une ligne JSON par livre avec toutes ses copies serait-elle plus simple ?** | « Pour l’affichage d’une fiche, un document JSON peut être pratique. Pour des prêts concurrents et des liens vers des copies précises, les clés étrangères et l’unicité conditionnelle rendent les règles plus faciles à garantir et à expliquer. » |

### Lecteurs et circulation

| Question | Réponse courte à dire |
|---|---|
| **Pourquoi `utilisateur` et `adherent` ?** | « L’un ouvre une session et porte un rôle. L’autre porte la carte, le type et la validité. Un bibliothécaire peut avoir un compte seul. Lina peut avoir son dossier avant d’activer son accès au portail. » |
| **Pourquoi deux champs `email` ?** | « L’adresse de connexion et celle de contact ont des usages différents. Je décide dans le parcours serveur si elles peuvent diverger ou doivent être synchronisées pour un compte lié. Le schéma garantit l’unicité dans chaque table. » |
| **Comment empêchez-vous un lecteur de voir un autre dossier ?** | « Le serveur contrôle le rôle et la propriété du dossier à chaque requête. Le lien du compte vers le dossier permet de vérifier que la demande concerne bien ce lecteur. » |
| **Pourquoi `pret` ne contient-il pas `notice_id` ?** | « `exemplaire_id` m’amène à la notice. Un deuxième chemin stocké dans le prêt pourrait donner deux titres contradictoires pour la même copie. » |
| **Pourquoi ne pas mettre l’emprunteur courant dans `exemplaire` ?** | « Une ligne `pret` donne l’emprunteur courant par son statut et conserve chaque épisode précédent avec ses dates. Je peux reconstituer tout l’historique de la copie. » |
| **Deux personnes peuvent-elles prendre le même roman en même temps ?** | « Oui, sur deux copies. PostgreSQL impose au plus un prêt actif par identifiant de copie. » |
| **Deux bibliothécaires tentent de prêter la même copie au même moment ?** | « L’index unique partiel départage les écritures concurrentes. Une seule ligne `EN_COURS` peut exister pour la copie. Le serveur doit expliquer le refus. » |
| **Et deux prêts simultanés qui dépasseraient le quota du même lecteur ?** | « C’est une contrainte différente. Le quota porte sur plusieurs lignes, même si les copies sont différentes. Le SQL le compte. Pour garantir le plafond en concurrence, il faut sérialiser le contrôle et l’écriture par dossier. » |
| **Pourquoi trois dates de prêt et aucune colonne “retard” ?** | « Le départ dit quand la copie est sortie, l’échéance quand elle doit rentrer et le retour quand l’épisode se termine. Un prêt peut devenir en retard pendant la nuit sans qu’aucune ligne change. » |
| **Pourquoi conserver l’échéance si elle est calculée ?** | « C’est la date promise à Lina le jour du prêt. Conserver cette date protège l’engagement si l’administration change la durée ensuite. Le retard, lui, se relit par comparaison. » |
| **Pourquoi stocker `nb_prolongations` ?** | « Ce nombre mémorise une action déjà accordée pour ce prêt. La nouvelle échéance seule ne révèle pas combien de prolongations elle contient. » |
| **Pourquoi le code-barres suffit au retour ?** | « Il identifie la copie et il ne peut y avoir qu’un prêt actif sur elle. Ce prêt contient déjà le dossier de l’emprunteur. » |
| **Pourquoi une réservation sur la notice, avec quand même `exemplaire_id` ?** | « Samir attend cette édition. Il obtient la première copie prêtable qui se libère. Une fois la copie affectée, le lien indique exactement laquelle est mise de côté pour lui. » |
| **Pourquoi ne pas stocker le rang ?** | « Si le premier part, je veux que le suivant avance sans réécrire tous les rangs. Le classement provient de l’heure de demande et de l’identifiant en cas d’égalité. » |
| **Pourquoi séparer réservation et prêt ?** | « Une réservation peut expirer sans sortie de livre. Un prêt peut arriver directement au comptoir. Je représente chaque événement, et le retrait relie les deux étapes par les opérations du moteur. » |
| **Pourquoi une table de sanctions ? Un statut `SUSPENDU` suffirait ?** | « Je dois savoir pourquoi, pour quel prêt et sur quelle période la suspension s’applique. Le statut donne un résumé de l’état du dossier, la décision détaillée a son propre historique. » |

### Exploitation, sécurité et performance

| Question | Réponse courte à dire |
|---|---|
| **Pourquoi mémoriser les notifications ?** | « Je peux retrouver le destinataire, la raison du message et son état d’envoi. Pour un prêt, l’index empêche un doublon du même type le même jour. » |
| **Pourquoi une table `parametre` ?** | « Le quota et la durée sont des réglages de bibliothèque. Je peux les changer entre deux prêts sans redéployer le serveur ni modifier les échéances déjà données. Les contraintes fixes, comme l’unicité du code-barres, restent structurelles. » |
| **Pourquoi `jour_fermeture` a sa propre table ?** | « Samedi fermé toutes les semaines est un réglage. Le 25 décembre est une date exceptionnelle. Je peux ajouter cette date sans modifier la règle hebdomadaire. » |
| **Pourquoi une suggestion d’achat alors qu’on a les réservations ?** | « La file signale le manque au moment du calcul. La suggestion conserve le motif et suit la décision administrative au-delà de cette observation. » |
| **Pourquoi une table d’audit si on garde l’historique du prêt ?** | « Le prêt répond à “quand le livre est-il revenu ?”. L’audit répond à “qui a enregistré le retour, et qu’est-ce qui a changé ?”. Ce sont deux questions distinctes. » |
| **Pourquoi calculer la disponibilité à la lecture et stocker les statistiques ?** | « La disponibilité décide si je peux prêter maintenant. Les statistiques sont des agrégats recalculables pour comparer des dates. Le prêt s’appuie sur les lignes opérationnelles. » |
| **Les jointures vont-elles ralentir le comptoir ?** | « Le serveur retrouve carte et code-barres avec des index. Le prêt ouvert dispose d’un index ciblé, et la file a un index par notice et date. Les tests de performance devront mesurer le résultat sur le volume attendu. » |
| **Pourquoi garder un historique sans effacer les lignes métier ?** | « Archiver une notice ou retirer une copie conserve les liens de ses anciens prêts. Pour les données personnelles, le cahier demande une anonymisation qui protège l’identité tout en préservant les statistiques autorisées. » |
| **Pourquoi SQL et API font-ils tous deux des contrôles ?** | « L’API vérifie qui a le droit d’agir, valide la demande et produit un message compréhensible. La base protège les liens, l’unicité et une partie des règles de circulation même en cas d’écritures concurrentes. » |
| **Les dates, durées et quotas sont-ils tous modifiables depuis l’admin ?** | « Le modèle prévoit des réglages modifiables. Je peux montrer que le SQL lit les quotas, durées de prêt et délais de retrait depuis `parametre`. Certains réglages sont encore à relier au moteur. » |
| **Est-ce le meilleur modèle dans tous les cas ?** | « Ce découpage convient à un fonds physique où l’on scanne les objets, suit leur état et arbitre une file d’attente. Une petite liste d’inventaire ferait moins de travail, et un réseau de bibliothèques aurait de nouveaux besoins. Je défends le modèle par le périmètre UCT. » |

## 6. Ce qu’on peut affirmer sur le script

```mermaid
flowchart LR
    I["Interface<br/>Scan, formulaire, catalogue"] --> S["Serveur prévu<br/>Connexion, rôles, validation, transaction"]
    S --> B["PostgreSQL<br/>Clés, contraintes, moteur de circulation"]
    B --> V["Vues<br/>Historique et disponibilité"]
    O["Tâches à planifier"] --> B
    B --> N["notification<br/>File d’envoi à traiter"]
```

**Garanties du script.** Un code-barres appartient à une seule copie. Deux prêts `EN_COURS` sur la même copie sont interdits. Deux réservations actives pour le même lecteur et la même notice sont interdites. Les dates d’un prêt sont contraintes. Le trigger de retour peut servir la file. Le calcul du retard reste une lecture. [Tables et contraintes](database/schema.sql#L138) · [Index d’unicité](database/schema.sql#L415) · [Retour et effets](database/schema.sql#L918)

| Si le professeur vérifie… | Ce qu’on peut montrer et ce qui reste à intégrer |
|---|---|
| Les droits, les cartes et le portail | Les rôles, les liens, l’unicité de la carte et le champ pour l’empreinte existent. La génération de la carte, l’activation du portail, le MFA, le contrôle du rôle et de la propriété du dossier relèvent du serveur (`F-ADH-01`, `F-ADM-01`, `F-ADM-02`, `NF-SEC-02`). |
| L’ordre des sept contrôles | Le cahier exige le statut actif avant la validité, et la disponibilité avant le contrôle du prêt actif. La fonction actuelle intercale le test de validité entre les tests de statut et teste le prêt actif avant son dernier test de disponibilité. Le premier message peut donc différer dans certains cas (`F-CIR-02`). |
| Ce que signifie « 14 jours » | Le SQL compte quatorze jours **ouvrés** pour le prêt étudiant et calcule une échéance quand le serveur l’omet. `RM-13` formule un report lorsque l’échéance tombe sur une fermeture. Ces deux conventions peuvent donner des dates différentes. Pour l’oral, annoncer la convention du scénario et garder le cahier comme exigence. |
| La réservation d’un ouvrage disponible et les changements de file | `F-RES-01` vise le titre indisponible. Le trigger d’insertion vérifie le dossier et le quota, puis met la demande en `EN_ATTENTE`. Le contrôle du titre indisponible au dépôt et l’appel d’attribution après une annulation ou un ajout de copie sont à prévoir dans les parcours concernés (`F-RES-01`, `F-RES-04`). |
| Une affectation concurrente de la même copie | L’unicité partielle couvre le prêt actif et le couple lecteur–notice actif. La recherche d’une copie à mettre de côté et les quotas par lecteur ont besoin de protections en concurrence propres à ces opérations. L’index de recherche par copie réservée est un index de lecture. |
| L’archivage d’un titre et la sortie du fonds | La protection contre la suppression physique est dans le SQL. Le contrôle avant archivage d’un titre lié à un prêt ou à une réservation, la cohérence du retrait d’une copie et le filtre du catalogue public passent par le parcours serveur (`F-CAT-07`, `F-CAT-10`). |
| L’heure d’expiration et l’arrivée du courriel | `date_expiration` rend le délai visible. `fn_expirer_reservations` libère la copie quand la tâche s’exécute. Le cahier demande un passage horaire, tandis que l’annexe du script regroupe l’appel dans la liste du matin. Le planificateur et le processus d’envoi restent à brancher (`RM-11`, `F-NOT`). |
| Le réglage des règles et les rappels | Durées, quotas, délai de retrait et barème de suspension sont lus depuis `parametre`. Les jours J-3/J-1 et J+1/J+7/J+15 sont encore écrits dans la fonction d’alerte, et l’anonymisation a un délai par défaut dans sa fonction. La présence d’une clé de réglage ne suffit pas pour l’appliquer (`F-ADM-03`, `RM-14`, `RM-15`, `RM-17`). |
| La sanction est-elle levée par `levee_par` ? | Le champ trace l’agent. Le contrôle de suspension se fonde sur `date_debut` et `date_fin`, bornes incluses. Le parcours de levée doit rendre la fin de sanction effective, et le comptage des jours mérite une vérification par rapport à `RM-09`. |
| Les KPI correspondent-ils tous au cahier ? | `stat_jour.nb_retards` s’appuie sur les prêts encore ouverts lors du recalcul. Un prêt en retard un ancien jour puis rendu peut donc manquer dans un recalcul de ce jour. Le KPI « usagers actifs sur 12 mois » du cahier demande une lecture différente de `vue_kpi`, qui compte les dossiers `ACTIF`, et du calcul journalier, qui compte les lecteurs avec un prêt couvrant la date (§13). |
| Une recherche par nom d’auteur ou ISBN seul | Le vecteur de `notice` indexe titre, sous-titre, résumé et cote. La recherche par auteur et ISBN reste à compléter dans la lecture du catalogue prévue par `F-CAT-04`. |
| L’audit et l’anonymisation | Le script transforme certains champs du dossier en gardant son identifiant et ses liens. `numero_carte` et `utilisateur_id` restent présents. Le trigger d’audit copie les valeurs avant et après, donc il peut conserver des données d’identité dans ses instantanés. Il faut traiter ces traces et les liens identifiants avant de revendiquer l’anonymisation complète (`F-ADH-08`, `RM-17`, `NF-RGPD-02`). |

Les comportements SQL de ce guide ont été vérifiés par lecture du script. Les interfaces, tâches planifiées et droits applicatifs sont décrits selon le cahier. Aucun scénario n’a été exécuté sur une base pour produire ce document. [Cahier des charges](CAHIER_DES_CHARGES.md) · [MCD et limites connues](MCD.md#12-limites-connues-et-points-ouverts) · [Script PostgreSQL](database/schema.sql)

### Ce qu’on a retenu des dépôts de référence

- `library-manager-app` vérifie le quota en base et modifie un compteur `Quantidade_Disponivel` au prêt et au retour. Pour UCT, on reprend l’idée d’un contrôle près de la donnée. Le quota se lit dans `parametre`, le prêt cible une copie et la disponibilité se recalcule. La règle UCT prime sur le compteur du projet de référence. [Fonctions de stock et de quota dans `init.sql`](references/library-manager-app/backend/database/init.sql#L48)
- Le modèle Sequelize de référence relie livres et utilisateurs par `Loan`, avec une date de départ et une date de retour. Pour UCT, `pret` relie le **dossier d’emprunt** à la **copie physique**. Cette granularité permet de retrouver la copie précise et d’en protéger l’unicité du prêt actif. [Associations dans `models/Loan.js`](references/library_management_system/models/Loan.js)

## 7. Pourquoi ce modèle convient à la bibliothèque UCT

```text
CORRIGER UN TITRE      SCANNER UN LIVRE      SUIVRE UN EMPRUNT
      notice              exemplaire               pret
         └────────────────────┴────────────────────┘
           Une fiche commune, une identité par objet,
                   une trace par opération.
```

- **Le fonds est identifiable.** Avec trois copies, on sait laquelle est libre, laquelle est prêtée et laquelle demande une réparation.
- **Le comptoir dispose de garanties.** Les clés empêchent les liens orphelins et l’index du prêt actif protège la même copie lors d’écritures concurrentes.
- **La file suit une règle lisible.** Les lecteurs attendent une édition. Une copie est mise de côté pour le prochain lecteur quand elle se libère.
- **L’historique reste exploitable.** Une clôture, un retrait ou un archivage préservent les relations utiles au suivi. Les réglages de prêt peuvent évoluer entre deux opérations.
- **Le coût est maîtrisable.** Le modèle demande des jointures et des contrôles à la lecture. Les index servent les parcours fréquents et les agrégats quotidiens servent les graphiques.

> **Conclusion prête à dire.** « Avec *Les Misérables*, j’ai une fiche et trois copies. Je peux corriger le titre une fois, réparer une copie sans bloquer les autres et retrouver l’emprunt grâce au code-barres. Quand un livre revient, je ferme son prêt et la file peut l’attribuer au prochain lecteur. Le modèle a la précision dont cette bibliothèque a besoin, du rayon jusqu’à l’historique. »
