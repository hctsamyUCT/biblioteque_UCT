# Bibliothèque UCT · Guide de révision avec exemples

Ce guide reprend les explications données pendant la préparation de la soutenance. On part d’une visite de Lina au comptoir et on suit ce que fait chaque personne, ce que le système lit et ce qu’il enregistre. Les petits tableaux montrent les valeurs à expliquer à l’oral. Le [dictionnaire complet des colonnes](GUIDE_BASE_DE_DONNEES.md) et les [schémas de soutenance](SOUTENANCE_BASE_DE_DONNEES.md) restent disponibles pour approfondir.

- [1. Inscrire Lina et lui ouvrir le portail](#1-inscrire-lina-et-lui-ouvrir-le-portail)
- [2. Identifier et chercher un livre](#2-identifier-et-chercher-un-livre)
- [3. Prêter un livre et modifier les réglages](#3-prêter-un-livre-et-modifier-les-réglages)
- [4. Prolonger un prêt et enregistrer son retour](#4-prolonger-un-prêt-et-enregistrer-son-retour)
- [5. Réserver un titre et attribuer une copie](#5-réserver-un-titre-et-attribuer-une-copie)
- [6. Comprendre les retards et les sanctions](#6-comprendre-les-retards-et-les-sanctions)
- [7. Suivre une notification jusqu’à l’e-mail](#7-suivre-une-notification-jusquà-le-mail)
- [8. Expliquer les quatre autres tables de suivi](#8-expliquer-les-quatre-autres-tables-de-suivi)
- [9. Suivre un graphique de la base à l’écran](#9-suivre-un-graphique-de-la-base-à-lécran)
- [10. Réviser avec les questions du professeur](#10-réviser-avec-les-questions-du-professeur)

**Point de départ.** Les personnes et les chiffres des exemples sont fictifs. `A17`, `U17` et `P81` remplacent les longs identifiants techniques, appelés UUID, pour que tu puisses suivre le parcours. `EX-0003` et `C-2026-0142` sont des exemples de codes lisibles au comptoir. Une **clé primaire** identifie une ligne. Une **clé étrangère** indique à quelle autre ligne elle est reliée. `NULL` correspond ici à une case vide.

**Ce qui existe aujourd’hui.** Le dépôt contient la conception et le script PostgreSQL. Il sait déjà contrôler des prêts, clôturer un retour, attribuer une copie, préparer certains messages et calculer des totaux. Les écrans, l’API Express, l’activation du compte et la remise effective des e-mails restent à construire. Les étapes qui passent par ces composants décrivent le fonctionnement prévu. [Cahier des charges](CAHIER_DES_CHARGES.md) · [Schéma SQL](database/schema.sql)

## 1. Inscrire Lina et lui ouvrir le portail

### Première visite au comptoir

Le 1ᵉʳ décembre, Lina arrive avec sa carte étudiante. Le bibliothécaire est déjà connecté avec **son propre compte**. Il cherche Lina par son nom ou par son adresse e-mail. Elle vient pour la première fois. Il ouvre le formulaire et renseigne son nom, son prénom, son adresse e-mail, sa catégorie « Étudiante » et la fin de validité de l’adhésion. Le téléphone et la filière sont facultatifs. Le modèle actuel ne prévoit aucun champ pour l’INE ni pour le numéro de dossier de la scolarité.

| Ce que Lina montre ou reçoit | Exemple | À quoi cela sert |
|---|---|---|
| Carte étudiante | Carte remise par son établissement | Elle aide le personnel à vérifier que Lina est étudiante. Le lien avec un scan direct de cette carte reste à définir si l’établissement souhaite le mettre en place. |
| INE ou numéro de dossier | Identifiants de l’enseignement ou de la scolarité | Ils ne sont pas demandés par la bibliothèque dans le parcours actuel. |
| Numéro de bibliothèque | `C-2026-0142` | Le serveur le génère quand le bibliothécaire valide l’inscription. La base en garantit l’unicité. Un éventuel QR code de la bibliothèque peut contenir ce numéro. |
| Numéro interne du dossier | `A17` | La base s’en sert pour relier Lina à ses prêts, réservations et sanctions. Le personnel n’a pas à le saisir. |

### Deux fiches créées ensemble

| Table | Exemple enregistré | À quoi sert cette fiche |
|---|---|---|
| `adherent` | `A17` · Lina Martin · `ETUDIANT` · `C-2026-0142` · `lina@example.invalid` · compte lié `U17` | Dossier tenu par la bibliothèque. C’est le dossier que le bibliothécaire ouvre pour lui prêter un livre. |
| `utilisateur` | `U17` · `lina@example.invalid` · rôle `LECTEUR` · accès en attente d’activation | Compte avec lequel Lina pourra se connecter au portail. Le bibliothécaire possède un autre compte avec son propre rôle. |

Lina donne **une seule adresse e-mail**. La même adresse sert à recevoir les messages et à se connecter. Le schéma actuel la stocke dans deux colonnes et vérifie l’unicité dans chaque table séparément. Dans le parcours prévu, le serveur remplit les deux avec la même valeur et doit les mettre à jour ensemble si l’adresse change. `LECTEUR` décrit **les droits du compte sur le site**. `ETUDIANT` décrit **les règles de prêt du dossier**.

### Quand l’e-mail d’activation intervient

Le parcours prévu crée et relie le dossier et le compte dès que le personnel valide l’inscription. Une fois cet enregistrement réussi, l’application déclenche l’envoi à l’adresse de Lina. Lina clique sur **« Activer mon compte »**, puis choisit son mot de passe. Le lien doit être valable un temps limité et une seule fois. S’il a expiré, l’application doit pouvoir renvoyer un lien pour le même compte. La manière de représenter le compte en attente doit encore être intégrée au script, qui prévoit actuellement un champ de mot de passe obligatoire.

Le serveur conserve une **version protégée du mot de passe** dans `mot_de_passe_hash`. Lors de la connexion suivante, il vérifie que le mot de passe saisi correspond à cette version. Le mot « empreinte » désigne cette valeur calculée. Il ne fait intervenir aucune donnée biométrique.

**Lina peut déjà emprunter au comptoir.** Son dossier d’adhérente est utilisable sous réserve des règles de prêt. Le bibliothécaire agit avec son propre compte. Quand Lina activera le sien, le serveur le retrouvera via l’adresse e-mail, suivra le lien vers `A17` et affichera les prêts déjà enregistrés. Pour consulter ou réserver en ligne, le serveur vérifie qu’elle est connectée et qu’elle agit sur son dossier. [Inscription et droits, F-ADH-01 et F-ADH-02](CAHIER_DES_CHARGES.md#L292) · [Portail lecteur, F-LEC](CAHIER_DES_CHARGES.md#L392)

### Où sont les administrateurs, les bibliothécaires et les enseignants ?

**`utilisateur.role` dit ce que le compte peut faire dans l’application. `adherent.type` dit quelles règles d’emprunt appliquer au dossier.** Ces deux informations peuvent décrire la même personne à des titres différents.

| Personne | Dans `utilisateur` | Dans `adherent` |
|---|---|---|
| Nadia, administratrice | `U01` · `nadia@example.invalid` · rôle `ADMIN` | Aucun dossier nécessaire pour gérer les comptes et les réglages. |
| Mariam, bibliothécaire | `U02` · `mariam@example.invalid` · rôle `BIBLIOTHECAIRE` | Aucun dossier nécessaire pour enregistrer les prêts et les retours des lecteurs. |
| Lina, étudiante | `U17` · rôle `LECTEUR` dans le parcours prévu | `A17` · type `ETUDIANT` · dossier lié à `U17`. |
| M. Diallo, enseignant | `U23` · rôle `LECTEUR` dans le parcours prévu | `A23` · type `ENSEIGNANT` · dossier lié à `U23`. |

Il n’existe pas de table séparée pour les bibliothécaires ou les administrateurs. Pour distinguer les comptes du personnel, le serveur lit leur **rôle**. L’administrateur gère les comptes du personnel (`F-ADM-01`). Aujourd’hui, la fiche `utilisateur` stocke l’adresse e-mail, la version protégée du mot de passe, le rôle, l’état du compte et les dates de suivi. Elle ne contient pas de colonnes nom, prénom ou service. « Mariam » est donc le nom que l’on donne à la personne dans cet exemple. Si l’équipe souhaite afficher les vrais noms du personnel, il faudra prévoir ces champs du côté des comptes ou un profil lié. Créer un faux dossier d’emprunt pour renseigner un nom mélangerait deux usages. [Table des comptes](database/schema.sql#L139) · [Droits et gestion du personnel](CAHIER_DES_CHARGES.md#L432)

**Quand M. Diallo veut emprunter.** Le bibliothécaire recherche son dossier. Pour une première visite, il l’inscrit dans `adherent` avec le type `ENSEIGNANT`, ses coordonnées et la date de validité. Le serveur attribue le numéro de bibliothèque. Le compte portail créé dans le parcours prévu a le rôle `LECTEUR` : être professeur donne accès aux **règles d’emprunt des enseignants**, pas aux réglages de l’application. Le bibliothécaire ouvre le dossier `A23`, scanne la copie et le prêt est enregistré avec `pret.adherent_id = A23`. Avec les réglages initiaux, le système utilise un quota de **six prêts simultanés** et une durée de **trente jours** selon le calendrier de prêt du script. [RM-02 et RM-05](CAHIER_DES_CHARGES.md#L468) · [Choix du quota selon le dossier](database/schema.sql#L635)

**Si la bibliothèque est réservée à l’établissement.** Une personne extérieure désigne ici une personne sans rattachement à l’établissement. La nationalité n’entre pas dans cette distinction : un étudiant ou un enseignant rattaché à l’établissement suit son parcours normal. Dans le périmètre souhaité, une personne extérieure peut consulter le catalogue en invité mais ne reçoit pas de dossier d’emprunt. Le cahier et le schéma actuels prévoient encore le type `EXTERNE`. Il faudra les aligner et faire appliquer l’éligibilité par le serveur pour que cette restriction soit effective. [Consultation publique, F-LEC-06](CAHIER_DES_CHARGES.md#L403) · [Types actuels du schéma](database/schema.sql#L35)

### Si le dossier est désactivé

`INACTIF` bloque les nouveaux prêts et réservations. Le dossier garde les coordonnées de Lina et son historique. Le personnel habilité peut retrouver ses prêts et enregistrer un retour. Le projet a retiré le champ `anonymise_le` et l’ancien traitement automatique après trois ans. Avant d’utiliser de vrais dossiers, l’établissement fixe les durées, les accès et le traitement de fin de conservation. [F-ADH-05](CAHIER_DES_CHARGES.md#L304) · [RM-17](CAHIER_DES_CHARGES.md#L484) · [Migration 002](database/migrations/002_conservation_et_remise_en_etat.sql)

## 2. Identifier et chercher un livre

### Une fiche d’édition, plusieurs copies

La **notice** `N42` décrit une édition des *Misérables*. Elle garde notamment le titre, le résumé, l’ISBN s’il est renseigné et la cote. Les trois copies de cette édition ont chacune une ligne dans **`exemplaire`**.

| Copie physique | Code lisible | Emplacement de rangement | État dans cet exemple |
|---|---|---|---|
| `E01` | `EX-0001` | Rayon A3, étagère 02 | Prêtable si aucune opération en cours ne la bloque |
| `E02` | `EX-0002` | Rayon A3, étagère 02 | Prêtable si aucune opération en cours ne la bloque |
| `E03` | `EX-0003` | Rayon A3, étagère 03 | Prêtable si aucune opération en cours ne la bloque |

- **`notice.cote`**, par exemple `843 HUG`, est le repère sur l’étiquette. Les copies de cette édition partagent la cote. Le code Dewey `843` correspond à la fiction française. Il peut entrer dans la cote si la bibliothèque suit ce classement. [Classification Dewey, OCLC](https://entities.oclc.org/worldcat/ddc/E47HGmR9kmgDmYtGRK4pqK4WRm)
- **`exemplaire.localisation`**, par exemple « Rayon A3, étagère 03 », indique l’emplacement de rangement de cette copie. Si le personnel la déplace vers le rayon B1, il change sa localisation. La cote reste la même.
- **`exemplaire.code_exemplaire`** contient la valeur unique `EX-0003`. Le code-barres est le dessin de l’étiquette qui encode cette valeur. Le scanner la restitue au comptoir et le personnel peut aussi la taper à la main. Le nom de la colonne est devenu `code_exemplaire` dans la [migration 005](database/migrations/005_renommer_code_exemplaire.sql).
- **`exemplaire.prix`** peut rester vide si la bibliothèque ne connaît pas le prix. Une case vide signifie « inconnu ». Une valeur de `0` signifie que la valeur renseignée est zéro.
- **`A_REMETTRE_EN_ETAT`** sert par exemple quand une couverture se détache. La copie reste hors prêt et hors attribution à une réservation jusqu’à sa remise en rayon. Quand une copie est prêtée ou réservée, la base le déduit des tables `pret` et `reservation`. Elle ne modifie pas son état physique pour compter le stock.

**Exemple concret.** Si les trois copies ont un prêt ouvert, le catalogue affiche zéro copie libre. Si `EX-0003` revient et que personne ne l’attend, elle redevient libre si son état le permet. Si elle est mise de côté pour Lina, elle reste indisponible pour les autres lecteurs. Le script calcule ce résultat à partir des copies, des prêts et des réservations. [F-CAT-01 à F-CAT-05, F-CAT-09](CAHIER_DES_CHARGES.md#L279) · [Calcul de la disponibilité](database/schema.sql#L712)

### Les genres servent aux filtres

Dans **`genre`**, chaque choix existe une fois. Le personnel coche des choix dans sa liste, ce qui évite de saisir des variantes du même libellé.

| `id` | `libelle` | `cree_le` |
|---|---|---|
| `G1` | Roman | 20 nov., 10 h |
| `G2` | Historique | 20 nov., 10 h |
| `G3` | Policier | 20 nov., 10 h |
| `G4` | Science-fiction | 21 nov., 9 h |
| `G5` | Biographie | 21 nov., 9 h |

Pour classer *Les Misérables* en **Roman** et **Historique**, la base ajoute deux lignes dans **`notice_genre`**, `N42 + G1` et `N42 + G2`. La date `cree_le` indique quand le genre a été ajouté à la liste. Une autre notice peut réutiliser `G1`. Le nombre de choix dans la liste peut être petit, même si plusieurs choix sont possibles pour un livre. Si l’équipe imposait un seul genre par livre, une colonne `genre_id` directement dans `notice` suffirait. Le projet a gardé le classement multiple et retiré `code_dewey` de `genre`. « Roman » peut désigner des livres dans plusieurs langues. [F-CAT-01 et F-CAT-05](CAHIER_DES_CHARGES.md#L280) · [Migration 003](database/migrations/003_retirer_code_dewey_des_genres.sql)

Le même principe s’applique aux auteurs. **`auteur`** contient par exemple `AU1 · Victor Hugo`. **`notice_auteur`** contient `N42 + AU1` pour *Les Misérables* et `N73 + AU1` pour *Notre-Dame de Paris*. Une fiche d’auteur peut donc être réutilisée et une notice peut référencer plusieurs auteurs.

### Ce que contient notice.recherche

Le vrai titre *Les Misérables* reste dans `notice.titre`. À l’enregistrement de la fiche, PostgreSQL prépare automatiquement une représentation des mots du titre, du sous-titre, du résumé et de la cote. Il retire les accents, transforme les mots en formes utiles à la recherche et donne plus de poids au titre. Par exemple, on peut lire l’idée ainsi : **`miserabl` vient du titre et a une priorité forte**. Le format PostgreSQL de cette représentation s’appelle `tsvector`.

Lina tape « miserables ». Le serveur doit préparer cette saisie de la même façon et demander à PostgreSQL de trouver les fiches correspondantes. Un index aide la base à chercher rapidement. Le bibliothécaire remplit la fiche du livre. Il n’a aucune colonne de recherche à saisir à la main. Le cahier prévoit également la recherche par auteur et par ISBN, que le serveur devra couvrir en complément du champ actuel. [F-CAT-04](CAHIER_DES_CHARGES.md#L283) · [Préparation du champ de recherche](database/schema.sql#L1426)

## 3. Prêter un livre et modifier les réglages

### De l’écran à la ligne de prêt

Le 1ᵉʳ décembre, Lina prend une copie de *Notre-Dame de Paris*. Son compte est encore en attente d’activation. Le bibliothécaire ouvre le dossier `A17`, puis scanne le code `EX-0101`. Le serveur a maintenant les deux informations dont il a besoin : **qui emprunte et quelle copie sort**.

1. Le serveur vérifie les droits du compte du bibliothécaire.
2. La base vérifie le dossier : adhésion active et valide, aucune suspension, une place dans le quota et aucun retard bloquant. Elle vérifie aussi que la copie peut être prêtée et qu’elle n’a pas déjà de prêt actif.
3. Elle calcule l’échéance à partir du type d’adhérent, des réglages et du calendrier. Le jour promis est enregistré dans `pret`.
4. Si les contrôles passent, une nouvelle ligne est créée. Sinon, le comptoir affiche le motif et aucune ligne de prêt n’est ajoutée.

| Lignes de `pret` | Dossier | Copie | Départ | Échéance | Retour | État au 22 déc. à 11 h |
|---|---|---|---|---|---|---|
| `P81` | `A17` · Lina | `E10` · `EX-0101` | 1ᵉʳ déc. | 21 déc., puis 31 déc. après prolongation | 18 déc. | `TERMINE` |
| `P82` | `A18` · Noé | `E03` · `EX-0003` | 1ᵉʳ déc. | 21 déc. | 22 déc. | `TERMINE` |
| `P84` | `A20` · Samir | `E02` · `EX-0002` | 1ᵉʳ déc. | 21 déc. | Vide | `EN_COURS` |

Le même prêt existe au comptoir et dans **« Mes emprunts »**. Pour afficher « *Notre-Dame de Paris* à rendre le 31 décembre », l’application suit **compte `U17` → dossier `A17` → prêt `P81` → copie `E10` → notice `N73`**. `pret` conserve les dates et les liens. Le nom de Lina vient de `adherent` et le titre de `notice`. `agent_id` indique quel compte du personnel a enregistré le départ. `notes` peut rester vide.

**Les dates de cet exemple** suivent le calcul actuel du script en jours ouvrés, avec les week-ends fermés et le 25 décembre enregistré comme fermeture. La formulation du cahier sur le report d’échéance peut donner un résultat différent dans certains cas. À l’oral, annoncer la convention de l’exemple. [Prêt, F-CIR-01 à F-CIR-03](CAHIER_DES_CHARGES.md#L325) · [Calcul de l’échéance](database/schema.sql#L653)

### La table parametre donne les règles du jeu

Une ligne de **`parametre`** correspond à un réglage de la bibliothèque. Les mêmes valeurs s’appliquent à toutes les opérations concernées. Elles ne sont pas recopiées dans chaque dossier.

| `cle` | `valeur` | `type` | Quand la base la lit |
|---|---|---|---|
| `quota_pret_etudiant` | `3` | `ENTIER` | Pour savoir combien de prêts un étudiant peut avoir en même temps. |
| `duree_pret_etudiant` | `14` | `DUREE_JOURS` | Pour calculer l’échéance d’un nouveau prêt étudiant. |
| `prolongations_max` | `1` | `ENTIER` | Pour vérifier si le prêt peut être prolongé. |
| `duree_prolongation_jours` | `7` | `DUREE_JOURS` | Pour calculer la nouvelle échéance quand une prolongation est accordée. |
| `reservation_delai_retrait_heures` | `48` | `ENTIER` | Pour calculer jusqu’à quand une copie mise de côté attend son lecteur. |
| `suspension_jours_par_retard` | `1` | `ENTIER` | Pour calculer la suspension après un retour tardif. |
| `suspension_max_jours` | `15` | `ENTIER` | Pour appliquer un plafond à la suspension. |
| `reservation_bloque_prolongation` | `true` | `BOOLEEN` | Pour bloquer une prolongation si une demande existe sur la notice. |

**Comment PostgreSQL utilise le quota.** Il lit `adherent.type`, trouve `ETUDIANT` et choisit la clé `quota_pret_etudiant`. La fonction `fn_param_int` prend la valeur enregistrée en texte et la convertit en nombre. Elle renvoie une erreur si la clé manque ou si la valeur ne peut pas être lue comme un entier. La base compare ensuite cette limite au nombre de lignes `EN_COURS` du dossier dans `pret`. `type` renseigne la nature du réglage, utile notamment pour l’administration. `description` l’explique, `modifie_par` identifie le compte qui l’a changé si son identité est enregistrée, et `modifie_le` date ce changement.

**Cas à raconter au professeur.** Lina a deux prêts en cours et en demande un troisième. Le quota vaut trois, donc elle a encore une place. Si elle en demande un quatrième sans rien rendre, elle est bloquée. Si l’administrateur passe le quota de trois à quatre pendant les examens, la prochaine demande lit la nouvelle limite. On modifie **une seule ligne**. Les emprunts existants restent ouverts et gardent leurs échéances. Si on change la durée d’un prêt, les dates déjà promises restent stockées, tandis qu’un nouveau prêt utilise le nouveau calcul. [F-ADM-03 et RM-04](CAHIER_DES_CHARGES.md#L436) · [Lecture des paramètres](database/schema.sql#L515) · [Choix du quota selon le dossier](database/schema.sql#L635)

## 4. Prolonger un prêt et enregistrer son retour

Le 3 décembre, Lina ouvre **« Mes emprunts »** et clique sur **« Prolonger »** pour `P81`. Au comptoir, le bibliothécaire pourrait aussi demander l’opération depuis son dossier.

| Avant l’action | Ce que le serveur et la base vérifient | Après l’accord |
|---|---|---|
| `P81` est ouvert et `nb_prolongations = 0`. | Le serveur vérifie le dossier qui demande l’action. La base vérifie que le prêt n’est ni terminé ni en retard, compare `0` au maximum de `1` et contrôle si une réservation sur la notice bloque l’opération. | La même ligne `P81` passe à `nb_prolongations = 1`. Dans cet exemple, son échéance passe du 21 au 31 décembre en ajoutant sept jours ouvrés. |

Si Lina clique encore, la base voit **1 prolongation utilisée sur 1 autorisée** et refuse. Un prochain emprunt du même livre aura une nouvelle ligne avec un compteur à `0`. Le compteur est stocké sur le prêt. Le maximum et la durée sont lus dans `parametre`. [F-CIR-05, F-LEC-02, RM-07 et RM-12](database/schema.sql#L983)

Le 18 décembre, Lina rapporte son livre. Le bibliothécaire scanne la copie. La base retrouve l’unique prêt en cours pour cette copie et **complète la même ligne** avec `date_retour = 18 décembre` et `statut = TERMINE`. Le dossier est déjà lié à ce prêt. Il n’est donc pas nécessaire de scanner la carte de Lina pour retrouver qui a emprunté. Si la même copie est empruntée plus tard, une autre ligne sera créée. [Retour, F-CIR-04](database/schema.sql#L947)

## 5. Réserver un titre et attribuer une copie

Le 2 décembre à 9 h 15, Lina se connecte et trouve *Les Misérables*. `EX-0001`, `EX-0002` et `EX-0003` sont toutes empruntées. Elle clique sur **« Réserver »**. Son compte `U17` l’a authentifiée. Le serveur retrouve son dossier `A17` et vérifie qu’il peut réserver. Il crée ensuite une ligne pour le **dossier et la notice**, sous réserve des règles du catalogue. La réservation n’est pas rangée dans la table des comptes.

| Événement | `reservation.id` | `adherent_id` / `notice_id` | `statut` | `exemplaire_id` | `date_expiration` |
|---|---|---|---|---|---|
| 2 déc., 9 h 15 : demande de Lina | `R21` | `A17` / `N42` | `EN_ATTENTE` | Vide | Vide |
| 22 déc., 10 h : Noé rend `EX-0003` | `R21` | `A17` / `N42` | `PRETE` | `E03` | 24 déc., 10 h |
| 23 déc., 10 h : Lina retire la copie | `R21` | `A17` / `N42` | `RETIREE` | `E03` | Limite enregistrée le 24 déc., 10 h |

- **Quelle copie choisir au départ ?** Aucune. La date de retour prévue donne une indication, mais Lina attend n’importe quelle copie prêtable de cette édition. Si la troisième revient avant la première, c’est la troisième qui peut lui être attribuée. Le `code_exemplaire` se trouve dans `exemplaire`. La réservation garde le lien `exemplaire_id` quand la copie est connue.
- **Qui reçoit la copie ?** Le premier dossier encore en attente, en triant les demandes par `date_demande` puis par identifiant technique en cas d’égalité. Si Aya demande le titre le 3 décembre, Lina passe avant elle. Le rang est calculé à la lecture. Il n’y a pas de colonne à réécrire pour tous les lecteurs quand quelqu’un sort de la file.
- **Quand commencent les 48 heures ?** Le 22 décembre à 10 h, quand la copie est mise de côté. La `date_demande` de Lina reste le 2 décembre à 9 h 15, tandis que `date_expiration` devient le 24 décembre à 10 h.
- **Et ensuite ?** Si Lina vient, le bibliothécaire ouvre un **nouveau prêt `P83`** pour `E03` et la réservation passe à `RETIREE`. Si le délai passe, le traitement d’expiration marque la demande `EXPIREE` et peut proposer la copie à Aya. Le cahier prévoit un contrôle horaire. Une demande annulée passe à `ANNULEE`.

[F-RES-01 à F-RES-05, F-LEC-03 et RM-11](CAHIER_DES_CHARGES.md#L349) · [Attribution d’une copie](database/schema.sql#L1079) · [Expiration](database/schema.sql#L1171)

## 6. Comprendre les retards et les sanctions

Avant que le livre soit rendu, la base **calcule le retard** en comparant la date du jour à l’échéance. Le prêt reste `EN_COURS`. Le réglage `blocage_si_retard` peut déjà empêcher de nouveaux prêts (`RM-08`).

Le 22 décembre, Noé rend *Les Misérables*. `P82` était à rendre le 21 décembre. La base connaît enfin le retard total : **un jour**. Elle lit le barème dans `parametre`, multiplie le retard par le nombre de jours de suspension prévu par jour de retard, puis applique le plafond. Par défaut, cela donne `min(1 × 1, 15) = 1` pour le barème appliqué. Avec vingt jours de retard, le résultat est plafonné à quinze.

| `sanction.id` | `adherent_id` | `pret_id` | `type` | `motif` | `date_debut` | `date_fin` | `levee_par` |
|---|---|---|---|---|---|---|---|
| `S01` | `A18` · Noé | `P82` | `RETARD` | Retard d’un jour | 22 déc. | 23 déc. dans le script actuel | Vide |

La table **`sanction` garde la décision et ses dates**. Si Noé revient demander un livre, la base regarde si la date du jour est couverte par une sanction. Le statut `SUSPENDU` de son dossier peut servir de résumé à l’affichage. La décision repose sur la période de `sanction`. Une décision manuelle peut aussi avoir un motif `ABUS`, `PERTE` ou `AUTRE`, et `pret_id` peut rester vide si la décision ne concerne aucun prêt. `levee_par` permet de noter quel compte a levé la sanction. Le parcours de levée doit aussi rendre le blocage inactif pour le contrôle du prêt.

**Précision si le professeur ouvre le script.** La fin du calcul est `date_debut + durée`, et le contrôle de période inclut la date de fin. Avec la ligne de l’exemple, les 22 et 23 sont donc couverts par le contrôle actuel. Il faut vérifier cette convention si l’on veut que le nombre de dates bloquées corresponde exactement au nombre de jours annoncé par le barème. [RM-09 et F-ADH-07](CAHIER_DES_CHARGES.md#L474) · [Création automatique de la sanction](database/schema.sql#L1126)

## 7. Suivre une notification jusqu’à l’e-mail

### Pourquoi une table pour les messages ?

À 10 h, la base vient de mettre `EX-0003` de côté pour Lina. Le serveur de messagerie peut être momentanément indisponible. `reservation` garde l’attribution de la copie. **`notification` garde le message à envoyer**. La bibliothèque peut finir le retour au comptoir et retrouver plus tard le message qui n’a pas encore été traité.

| `notification.id` | Destinataire | Lien vers le prêt | Lien vers la réservation | `type` | `canal` | `statut_envoi` à la création |
|---|---|---|---|---|---|---|
| `M01` | `A17` · Lina | Vide | `R21` | `RESERVATION_DISPONIBLE` | `EMAIL` | `EN_ATTENTE` |
| `M02` | `A18` · Noé | `P82` | Vide | `ALERTE_J1` | `EMAIL` | `EN_ATTENTE` |
| `M03` | `A18` · Noé | `P82` | Vide | `SANCTION_RETARD` | `EMAIL` | `EN_ATTENTE` |

### Qui déclenche et qui envoie ?

1. **Un événement métier déclenche un message.** Pour `M01`, c’est le passage de la réservation à `PRETE` après le retour. Pour `M03`, c’est la création de la sanction de Noé. La base sait déjà préparer ces lignes.
2. **L’heure déclenche les rappels.** Le 20 décembre à 8 h, une tâche prévue dans le cahier cherche les prêts ouverts à rendre le 21. Elle trouve `P82` et demande à la base de préparer `M02`. `node-cron` est le planificateur prévu côté Node.js. Le script contient la fonction de préparation ; il faut encore brancher son exécution à l’heure prévue, en heure de Paris.
3. **Un programme Node.js lit les messages `EMAIL` en attente.** Il récupère l’adresse via `adherent_id`, puis prépare l’objet, le texte et les renseignements utiles du prêt ou de la réservation. Un premier fonctionnement possible est de lire la file régulièrement, par exemple toutes les 30 secondes, avec un seul programme d’envoi.
4. **Ce programme remet le message au serveur de messagerie.** SMTP est le protocole de remise d’un e-mail. Une option est d’utiliser Nodemailer côté Node.js pour se connecter au serveur SMTP de l’établissement ou d’un prestataire et lui transmettre le message. L’expéditeur et les identifiants sont configurés côté serveur. Le navigateur n’en a pas besoin. [Transport SMTP de Nodemailer](https://nodemailer.com/smtp.html)
5. **Le programme met à jour la même ligne.** `ENVOYE` indique que le service de messagerie a accepté le mail. `ECHEC` indique un échec constaté et `ANNULE` indique que l’envoi a été abandonné. Un échec temporaire peut faire l’objet d’une nouvelle tentative selon la politique à mettre en place. Un message accepté peut finir dans les indésirables. `ENVOYE` n’indique pas que Lina l’a lu.

Pour le canal **`IN_APP`**, le message est destiné au portail et chaque lecteur voit seulement les messages de son dossier. Une cloche et un compteur de non-lus sont prévus. La lecture d’un message doit avoir son propre suivi. `statut_envoi` ne suffit pas à indiquer qu’un message a été lu.

**À quoi sert `jour_envoi` ?** La base le calcule en heure de Paris à partir de `date_envoi`. Malgré son nom, `date_envoi` indique ici la mise en file. Si la tâche est lancée deux fois, PostgreSQL refuse deux messages du **même type pour le même prêt et le même jour** (`RM-19`). Cette protection ne couvre pas à elle seule les rappels par réservation ni un incident après l’acceptation SMTP et avant l’enregistrement de l’état `ENVOYE`. Le suivi exact de l’heure de remise au serveur de messagerie demanderait un champ distinct. [Unicité des messages liés aux prêts](database/schema.sql#L444)

### Les douze raisons possibles d’envoyer un message

Le **type** dit pourquoi le message existe. Le **canal** dit où il doit arriver. `ALERTE_J1` et `EMAIL` répondent donc à deux questions différentes.

| `type` actuel | Ce qui déclenche le message | État du projet |
|---|---|---|
| `ALERTE_J3` | Prêt encore ouvert à rendre dans trois jours. | Le SQL sait préparer la ligne. |
| `ALERTE_J1` | Prêt encore ouvert à rendre demain. | Le SQL sait préparer la ligne. |
| `RELANCE_J1` | Le livre est toujours dehors un jour après l’échéance. | Le SQL sait préparer la ligne. |
| `RELANCE_J7` | Le livre est toujours dehors sept jours après l’échéance. | Le SQL sait préparer la ligne. |
| `RELANCE_J15` | Le livre est toujours dehors quinze jours après l’échéance. | Le SQL sait préparer la ligne. |
| `RESERVATION_DISPONIBLE` | Une copie vient d’être mise de côté pour le lecteur. | Le SQL prépare la ligne à l’attribution. |
| `RESERVATION_RAPPEL` | Une réservation toujours prête arrive à sa limite de retrait dans douze heures. | Le nom est prévu. Le traitement reste à connecter. |
| `ADHESION_J30` | L’adhésion arrive à échéance dans trente jours. | Le nom est prévu. Le traitement reste à connecter. |
| `ADHESION_J7` | L’adhésion arrive à échéance dans sept jours. | Le nom est prévu. Le traitement reste à connecter. |
| `SANCTION_RETARD` | Un retour tardif a déclenché une sanction. | Le SQL prépare la ligne à la création de la sanction. |
| `DOCUMENT_PERDU` | Un prêt est clôturé en `PERDU`. | Le SQL prépare la ligne à la clôture. |
| `BIENVENUE` | Une personne vient d’être inscrite. | Le nom est prévu. Le parcours d’activation et son lien restent à intégrer. Le schéma n’a pas de type distinct pour l’activation. |

**À dire au professeur.** « La base prépare le message au bon moment et garde son état. Le programme Node.js récupère le destinataire, transmet l’e-mail au serveur SMTP et marque le résultat. Si la messagerie est indisponible, la demande d’envoi reste retrouvable. » [F-NOT-01 à F-NOT-07](CAHIER_DES_CHARGES.md#L378) · [Types prévus dans le SQL](database/schema.sql#L104) · [Guide technique, schémas et étapes de mise en œuvre](NOTIFICATIONS_ET_GRAPHIQUES.md)

## 8. Expliquer les quatre autres tables de suivi

### `journal_audit` — qui a fait quoi ?

À 10 h le 22 décembre, le bibliothécaire enregistre le retour du livre de Noé. La colonne `date_retour` dans `pret` garde **le fait métier**. Le journal garde **la trace de l’action**.

| `id` | `acteur_id` | `action` | `entite` / `entite_id` | Avant | Après | `horodatage` |
|---|---|---|---|---|---|---|
| `1042` | `U03` · compte du bibliothécaire | `MODIFICATION` | `pret` / `P82` | `EN_COURS`, retour vide | `TERMINE`, retour le 22 déc. | 22 déc., 10 h |

Le tableau montre seulement les champs utiles à comprendre. Le script peut enregistrer les valeurs avant et après sous forme de données structurées. Le journal est en ajout seul. Si l’identité de l’acteur n’est pas passée par le serveur, `acteur_id` peut être vide. L’adresse IP, si utilisée, est facultative. Avant la production, les données d’audit doivent être minimisées et les secrets exclus. [F-ADM-04](CAHIER_DES_CHARGES.md#L437) · [Écriture du journal](database/schema.sql#L1353)

**Quand le journal se remplit.** Dans le parcours prévu, Express vérifie la connexion et les droits, puis transmet l’identifiant du compte connecté à PostgreSQL pour la transaction en cours (`app.acteur_id`). PostgreSQL exécute ensuite l’opération métier. Juste après une écriture sur une table suivie, le déclencheur `fn_audit_generique` ajoute une ligne par ligne affectée. Il copie les valeurs avant et après en JSON. Le changement métier et sa trace sont validés ensemble. Si la transaction est annulée, les deux sont annulés.

| Opération | `action` enregistrée | Avant | Après |
|---|---|---|---|
| Inscrire Lina, ajouter une notice, créer une copie, ouvrir un prêt ou créer une sanction | `CREATION` | Vide | La nouvelle ligne |
| Rendre un livre, prolonger un prêt, désactiver un dossier, archiver une notice, remettre une copie en état ou changer le quota | `MODIFICATION` | La ligne avant le changement | La ligne après le changement |
| Supprimer physiquement une ligne suivie, si la suppression est permise | `SUPPRESSION` | L’ancienne ligne | Vide |

Aujourd’hui, les tables suivies sont `adherent`, `notice`, `exemplaire`, `pret`, `sanction` et `parametre`. Les suppressions physiques sur les cinq premières sont refusées avant la phase d’audit. Par exemple, archiver une notice constitue une modification de son statut. Une suppression autorisée dans `parametre`, comme le retrait d’un réglage par migration, peut produire `SUPPRESSION`. La clé de `parametre` est un texte, donc `entite_id` reste vide. On retrouve le nom du réglage dans `valeur_avant.cle` ou `valeur_apres.cle`.

Une lecture, une recherche et un refus qui empêche ou annule l’écriture ne créent pas de trace avec ce mécanisme. Les changements sur `utilisateur`, `reservation` ou `notification` n’ont pas de déclencheur d’audit générique dans le script actuel. Les écrire dans le cahier comme actions sensibles ne suffit pas à les tracer en base. `acteur_id` est vide si la transaction ne fournit pas de compte. `ip` est prévue dans la table, mais la fonction actuelle ne la renseigne pas. Les valeurs avant et après sont des **copies complètes** des lignes suivies. Si elles contiennent des coordonnées, il faut filtrer les champs copiés avant la mise en production. [Fonction d’audit](database/schema.sql#L1353) · [Tables et événements couverts](database/schema.sql#L1518)

### `stat_jour` — les totaux d’une date

| `jour` | `nb_prets` | `nb_retours` | `nb_retards` | `nb_adherents_actifs` | `nb_reservations` |
|---|---:|---:|---:|---:|---:|
| 10 déc. | 12 | 9 | 2 | 16 | 3 |
| 11 déc. | 18 | 11 | 3 | 22 | 4 |
| 12 déc. | 9 | 6 | 3 | 19 | 2 |

Ces chiffres sont fictifs. La tâche de calcul regroupe les lignes de `pret` et `reservation`, puis alimente une ligne par date dans `stat_jour`. Par exemple, un emprunt compte à sa date de départ et un retour à sa date de retour. La réservation de Lina compte comme demande du 2 décembre, même si le livre est disponible le 22. `maj_le` indique quand les totaux ont été recalculés. Le compteur d’adhérents du traitement journalier est lié aux prêts couvrant cette date. Le KPI « ayant emprunté sur les douze derniers mois » du cahier demande un autre calcul. Le SQL actuel recalcule les retards à partir des prêts encore ouverts lors du traitement, ce qui a une limite quand on recalcule un ancien jour. [Calcul de la ligne du jour](database/schema.sql#L1245) · [Indicateurs du cahier](CAHIER_DES_CHARGES.md#L856)

### `jour_fermeture` — une exception dans le calendrier

| `jour` | `libelle` |
|---|---|
| 25 déc. 2026 | Noël |
| 1ᵉʳ janv. 2027 | Jour de l’An |
| 15 janv. 2027 | Fermeture exceptionnelle pour inventaire |

Lorsqu’elle calcule une échéance, la base peut écarter ces jours. Une fermeture hebdomadaire comme le dimanche est un réglage dans `parametre`. Noël ou une fermeture d’inventaire correspondent à des dates précises dans `jour_fermeture`. [RM-13 et F-ADM-07](CAHIER_DES_CHARGES.md#L480)

**Exemple de calcul.** Pour suivre le mécanisme, supposons un prêt d’essai de trois jours ouvrés enregistré le jeudi 31 décembre 2026. La base commence à compter le lendemain. Elle saute le vendredi 1ᵉʳ janvier, saisi dans `jour_fermeture`, puis le samedi 2 et le dimanche 3, écartés par le réglage hebdomadaire. Le lundi 4 janvier compte pour un jour, le mardi 5 pour deux et le mercredi 6 pour trois. L’échéance enregistrée est donc le **6 janvier**.

**Comment la base décide.** Pour chaque date, `fn_jour_ouvre` cherche d’abord la date exacte dans `jour_fermeture`. Si elle la trouve, cette journée est fermée. Sinon elle regarde `jours_fermeture_hebdomadaire` dans `parametre`. La valeur `6,7` désigne le samedi et le dimanche. Le texte `libelle` sert à expliquer la fermeture au personnel. Le calcul utilise la date et les jours de semaine.

Le calendrier sert au calcul d’un **nouveau prêt** lorsque la fonction doit établir son échéance et au calcul d’une **prolongation**. Ajouter une date de fermeture n’actualise pas automatiquement les échéances déjà enregistrées. Une limite de retrait de réservation suit son propre réglage de 48 heures et le script actuel ne la repousse pas automatiquement si elle tombe un jour de fermeture.

Le script compte les **jours ouverts** de la durée. Le cahier formule `RM-13` comme un report quand l’échéance tombe sur une fermeture. Ces deux conventions peuvent donner des dates différentes. Pour expliquer le script à l’oral, utiliser la convention du comptage des jours ouverts. [Calendrier et addition des jours ouverts](database/schema.sql#L554)

### `suggestion_acquisition` — de la file d’attente au nouveau livre

**Quand se déclenche la suggestion ?** L’annexe du script prévoit un passage **chaque nuit**. Quand la tâche appelle `fn_generer_suggestions`, la base examine chaque notice. Elle crée une proposition si trois conditions sont réunies au moment de ce passage :

1. La notice a **au moins deux réservations actives**. Le script compte les demandes `EN_ATTENTE` et celles déjà `PRETE`.
2. **Aucune copie n’est libre pour un autre lecteur.** Une copie empruntée ou déjà mise de côté ne compte pas comme libre.
3. Il n’existe pas pour cette notice de proposition `NOUVELLE`, `VALIDEE` ou `COMMANDEE`.

Le clic de Lina sur **Réserver** ajoute sa demande à la file. Il ne lance pas un achat. La fonction de détection existe déjà dans PostgreSQL. Il reste à brancher la tâche nocturne dans l’application. [Fonction de détection](database/schema.sql#L1302) · [Planification prévue](database/schema.sql#L1815)

**Exemple.** Le soir du 3 décembre, les trois copies des *Misérables* sont empruntées et Lina et Aya attendent. Lors du prochain passage de nuit, la base trouve **deux demandes actives et zéro copie libre**. Elle prépare la proposition `ACH01` pour la notice `N42`.

| Moment | Ce qui se passe | Ce qui change dans la base |
|---|---|---|
| Nuit du 3 au 4 décembre | Le système repère le manque. | Il crée `ACH01` avec `notice_id = N42`, `nb_reservations = 2`, un motif et le statut `NOUVELLE`. `traite_par` et `traite_le` sont vides. |
| 4 décembre, examen de la proposition | Le responsable habilité vérifie le budget et approuve l’achat d’une copie. | L’application prévue passe la proposition à `VALIDEE` et peut enregistrer dans `traite_par` et `traite_le` le compte et la date de la décision. Un refus donne `REJETEE`. |
| 5 décembre, commande passée | Le service qui gère les achats commande le livre auprès du fournisseur. | Le personnel peut marquer la proposition `COMMANDEE`. Le fonds compte encore trois copies. |
| 8 décembre, livre reçu | Le bibliothécaire réceptionne la copie, confirme qu’il s’agit de la même édition et l’enregistre sous `EX-0004`. | Il crée une nouvelle ligne dans `exemplaire`, liée à `N42`. Le fonds compte maintenant quatre copies. |

**Qui valide ?** Le cahier ne désigne pas le rôle exact pour `F-INN-03`. Dans cet exemple, on peut confier le bouton **Valider** à l’administrateur ou à la personne que l’établissement habilite à engager le budget. Ce choix doit être défini dans les permissions côté serveur. Les deux réservations justifient d’examiner l’achat. Elles ne fixent pas automatiquement le nombre de copies à commander.

**Quand Lina peut-elle recevoir la nouvelle copie ?** Après sa réception et son enregistrement, si Lina est toujours la première en attente et que la copie est prêtable, le parcours d’ajout devra déclencher l’attribution. Le script sait servir la file, mais l’ajout d’un exemplaire ne déclenche pas automatiquement cette étape aujourd’hui. La proposition elle-même ne crée aucune copie et ne réserve rien. [F-INN-03](CAHIER_DES_CHARGES.md#L550) · [Attribution d’une copie](database/schema.sql#L1079)

**À dire au professeur.** « Le programme de nuit signale un titre qui a au moins deux réservations actives et aucune copie libre. Une personne habilitée décide si on achète. Même après la commande, le catalogue n’a une copie de plus que lorsque le bibliothécaire reçoit le livre et crée son exemplaire. »

## 9. Suivre un graphique de la base à l’écran

La responsable veut afficher les **prêts par jour** du 10 au 12 décembre. Elle choisit les dates et voit trois barres. Voici le parcours des chiffres `12`, `18` et `9`.

| Technologie | Son rôle dans l’exemple |
|---|---|
| **React** | Affiche le filtre de dates. Quand la période change, l’écran envoie une nouvelle demande. |
| **Node.js avec Express** | Reçoit la demande, vérifie les droits, valide les dates et demande à la base les totaux pour la période. Il renvoie les résultats en JSON. |
| **PostgreSQL** | Retrouve dans `stat_jour` les lignes préparées à partir des opérations. Une vue comme `vue_kpi` peut aussi donner des compteurs calculés au moment de la lecture, par exemple les prêts encore en cours. |
| **Chart.js** | Dessine les barres, les axes et la légende dans le navigateur, à partir des dates et des valeurs que lui donne React. |

Concrètement, le serveur pourrait renvoyer **10 déc. → 12**, **11 déc. → 18**, **12 déc. → 9**. React transforme les trois jours en étiquettes et les trois nombres en série. Un composant `<Bar>` de `react-chartjs-2` transmet cette série à Chart.js. On peut dessiner une courbe pour une évolution au fil du temps ou un anneau pour une répartition. Le changement de filtre provoque une nouvelle demande de données. Le graphique se redessine avec la nouvelle réponse.

**Différence avec un e-mail.** La responsable demande un graphique en ouvrant l’écran ou en changeant les dates. Le navigateur reçoit les chiffres. L’e-mail de Lina est déclenché par un événement ou par l’heure prévue. Il peut être envoyé alors que Lina et le bibliothécaire ont fermé la page. [F-STA-01 à F-STA-06](CAHIER_DES_CHARGES.md#L417) · [Flux techniques et exemple JSON](NOTIFICATIONS_ET_GRAPHIQUES.md) · [Graphiques de référence](references/react-chartjs-2/src/typedCharts.ts)

## 10. Réviser avec les questions du professeur

### Raconter le parcours en une minute

> « Lina arrive pour la première fois. Le bibliothécaire l’inscrit. Le système lui attribue un numéro de bibliothèque et crée son dossier. Dans le parcours prévu, il crée aussi son compte lecteur et lui envoie un lien pour l’activer. Pour lui prêter un livre, le bibliothécaire ouvre le dossier et scanne une copie. La base vérifie les règles et enregistre qui prend quoi et jusqu’à quand. Lina active ensuite son compte et retrouve ce prêt en ligne. Elle peut réserver une édition si toutes ses copies sont prises. Sa demande entre dans la file et attend la première copie prêtable. Au retour, le bibliothécaire scanne le livre et la base complète le prêt. Si la copie est attribuée à quelqu’un, elle prépare le message à envoyer. »

### Questions pour s’entraîner

| Question du professeur | Réponse à dire |
|---|---|
| **Quel est le premier geste au comptoir ?** | « Je cherche Lina. Si elle n’a pas de dossier, je l’inscris. Ensuite, j’ouvre son dossier et je scanne le livre. » |
| **Pourquoi un dossier et un compte pour la même personne ?** | « Le dossier garde les prêts et les droits d’emprunt. Le compte lui donne accès en ligne. Son dossier fonctionne au comptoir avant l’activation du portail. » |
| **Où sont stockés les bibliothécaires et les administrateurs ?** | « Dans utilisateur. Leur rôle indique les droits du compte. Ils n’ont besoin d’un dossier adhérent que s’ils empruntent eux-mêmes et sont éligibles. » |
| **Comment un professeur emprunte-t-il ?** | « J’ouvre son dossier de type ENSEIGNANT et je scanne la copie. Le prêt pointe vers son dossier et suit les réglages des enseignants. Son accès au portail est un accès lecteur. » |
| **Qui donne le numéro de carte et quand ?** | « Le serveur fabrique le numéro de bibliothèque quand le bibliothécaire valide l’inscription. La base empêche les doublons. Lina présente sa carte étudiante pour confirmer qu’elle est étudiante. » |
| **Pourquoi voit-on deux colonnes e-mail ?** | « Le schéma actuel enregistre la même adresse dans le dossier et le compte. L’application doit maintenir ces deux valeurs ensemble si l’adresse change. » |
| **Qu’est-ce qu’une empreinte de mot de passe ?** | « C’est une valeur protégée calculée à partir du mot de passe. Le serveur l’utilise pour vérifier ce que Lina saisit à la connexion. » |
| **Comment un lecteur désactivé reste-t-il dans la base ?** | « Ses coordonnées et ses prêts restent dans son dossier. Le statut INACTIF bloque les nouveaux prêts et réservations. Le personnel habilité peut consulter l’historique selon les durées fixées par l’établissement. » |
| **Pourquoi une notice et plusieurs exemplaires ?** | « La notice décrit une édition. Chaque exemplaire désigne l’objet qu’on scanne. Trois copies du même livre partagent un titre et ont trois codes différents. » |
| **Quelle est la différence entre le code, la cote et la localisation ?** | « Le code EX-0003 identifie la copie. La cote 843 HUG sert de repère de rangement. La localisation dit où se trouve cette copie, par exemple au rayon A3. » |
| **Peut-on enregistrer une copie sans prix ?** | « Oui. Si le prix est inconnu, la case reste vide et la copie peut entrer dans le fonds. » |
| **Comment compter les livres libres ?** | « Je regarde les copies prêtables, j’écarte celles déjà empruntées ou mises de côté, puis je compte ce qui reste. » |
| **Pourquoi conserver deux tables pour dix genres ?** | « Même avec dix choix, un livre peut être classé dans Roman et Historique. La table genre garde la liste et notice_genre garde un lien pour chaque choix. » |
| **Que se passe-t-il si on cherche sans accent ?** | « Le serveur prépare la recherche et la base compare avec les mots déjà préparés, ce qui doit permettre à miserables de retrouver Les Misérables. Le titre reste écrit avec son accent. » |
| **Que contient le prêt ?** | « Le dossier qui a pris la copie, l’identifiant de la copie et les dates. Au retour, je complète la même ligne. Si quelqu’un d’autre prend la copie ensuite, je crée un autre prêt. » |
| **Pourquoi garder l’échéance alors qu’elle a été calculée ?** | « C’est la date promise le jour du prêt. Si la règle de durée change, les dates déjà promises restent consultables. » |
| **Changer le quota oblige-t-il à modifier le programme ?** | « La limite est une valeur dans parametre. La prochaine demande lit la nouvelle valeur et la compare au nombre de prêts ouverts. » |
| **À quoi sert le compteur de prolongations ?** | « Il dit combien de fois ce prêt a été prolongé. Le programme le compare au maximum autorisé et, si la demande passe, augmente le compteur sur la même ligne. » |
| **Si Lina réserve et que trois copies sont dehors, laquelle est choisie ?** | « Aucune à ce moment-là. Elle attend une copie de l’édition. Le système lui attribue une copie qui se libère si elle est la première de la file. » |
| **Quand commencent les 48 heures ?** | « Dès que la copie est mise de côté pour Lina. Sa date de demande sert à l’ordre dans la file. La date d’expiration sert au retrait. » |
| **Quelle différence entre un retard et une sanction ?** | « Le retard se calcule pendant le prêt. Au retour, on connaît le retard total. On lit le barème et on enregistre dans sanction les dates de blocage. » |
| **Pourquoi un journal si on garde le prêt ?** | « Le prêt dit quand le livre a été rendu. Le journal permet de retrouver qui a enregistré le retour, à quelle heure et ce qui a changé. » |
| **Est-ce PostgreSQL qui envoie le mail ?** | « PostgreSQL écrit le message à traiter. Le programme Node.js lit ce message et le remet au serveur de messagerie. Ensuite, il met à jour son état dans la base. » |
| **Pourquoi garder des statistiques par jour ?** | « Le tableau de bord peut lire des totaux prêts à afficher. Si on a besoin de retrouver un emprunt précis, on revient à la table pret. » |
| **Qui dessine les graphiques ?** | « PostgreSQL donne les chiffres, Express les transmet, React fournit l’écran et les filtres, et Chart.js dessine le graphique. » |
| **Pourquoi une proposition d’achat ne change-t-elle pas le stock ?** | « Une proposition signale un manque. Une décision ou une commande n’ajoute aucune copie physique au rayon. Une nouvelle ligne exemplaire est créée quand la copie est reçue. » |
| **Qu’est-ce qui a effectivement été construit ?** | « Le schéma et les migrations existent. La base contient déjà le moteur de prêt, de retour, de file et certains calculs. Le compte automatique, le service de messagerie, les tâches branchées et les écrans restent à intégrer. » |

### Les décisions que le guide reprend

| Décision actuelle | Où la retrouver |
|---|---|
| Désactiver conserve le dossier et les opérations existantes. L’établissement doit fixer une politique de conservation avant mise en production. Le traitement automatique historique et `anonymise_le` ont été retirés. | [Cahier, RM-17](CAHIER_DES_CHARGES.md#L484) · [Migration 002](database/migrations/002_conservation_et_remise_en_etat.sql) |
| Pour un livre abîmé, le statut est **« À remettre en état »** dans la présentation et `A_REMETTRE_EN_ETAT` en base. | [Cahier, RM-18](CAHIER_DES_CHARGES.md#L485) · [Migration 002](database/migrations/002_conservation_et_remise_en_etat.sql) |
| Le choix de plusieurs genres est conservé. Le code Dewey n’est plus un champ de `genre`. | [Migration 003](database/migrations/003_retirer_code_dewey_des_genres.sql) |
| L’indicateur de second facteur a été retiré des comptes pour cette version du projet. | [Migration 004](database/migrations/004_retirer_mfa.sql) |
| La valeur inscrite sous l’étiquette s’appelle `code_exemplaire` dans la base. Les valeurs telles que `EX-0003` sont conservées. | [Migration 005](database/migrations/005_renommer_code_exemplaire.sql) |

### Sources du projet et références consultées

- Le [cahier des charges](CAHIER_DES_CHARGES.md) fixe les règles. Le [modèle de données](MCD.md) explique les relations et le [script PostgreSQL](database/schema.sql) permet de vérifier ce qui existe réellement.
- Le [script de référence library-manager-app](references/library-manager-app/backend/database/init.sql#L48) aide à comprendre les contrôles près de la base. Son compteur de stock est un choix différent. UCT calcule la disponibilité depuis les copies et leurs opérations.
- Le [modèle Loan de référence](references/library_management_system/models/Loan.js) illustre le lien entre un livre et un utilisateur. UCT suit une copie physique et lie ses emprunts au dossier d’adhérent.
- Le [planificateur node-cron](references/node-cron/src/node-cron.ts) et les [composants react-chartjs-2](references/react-chartjs-2/src/typedCharts.ts) montrent comment lancer une tâche à heure fixe et passer des données à un graphique React.
