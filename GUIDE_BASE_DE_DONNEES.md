# Guide de la base de données · Bibliothèque UCT

Ce guide sert à expliquer le projet à quelqu’un qui découvre les bases de données. Il montre **les 17 tables, cinq exemples de lignes par table, puis les parcours qui font circuler ces informations**. Les exemples sont fictifs et les tableaux montrent les colonnes utiles à la lecture. Les colonnes restantes sont expliquées sous chaque tableau.

- [1. Lire une ligne et suivre ses liens](#1-lire-une-ligne-et-suivre-ses-liens)
- [2. Comptes et dossiers d’adhésion](#2-comptes-et-dossiers-dadhésion)
- [3. Catalogue et copies physiques](#3-catalogue-et-copies-physiques)
- [4. Prêts, réservations et sanctions](#4-prêts-réservations-et-sanctions)
- [5. Notifications, réglages, suivi, achats et favoris](#5-notifications-réglages-suivi-achats-et-favoris)
- [6. Suivre tous les parcours](#6-suivre-tous-les-parcours)
- [7. Ce que la base fait déjà et ce qui reste à intégrer](#7-ce-que-la-base-fait-déjà-et-ce-qui-reste-à-intégrer)

## 1. Lire une ligne et suivre ses liens

Une **table** regroupe des choses du même genre. Une ligne dans `adherent` décrit un dossier. Une ligne dans `pret` décrit un emprunt. La colonne `id` sert à retrouver une ligne précise. Par exemple, `pret.adherent_id` contient le numéro interne du dossier qui a emprunté. C’est un **lien vers une autre table**, qu’on appelle aussi clé étrangère.

Dans ce guide, `A17`, `P81` ou `E03` sont des raccourcis pour lire les exemples. Dans le script, ce sont des UUID. `C-2026-0142` et `EX-0003` sont des **codes de bibliothèque** lisibles au comptoir. Ils ont un usage différent des identifiants internes. « — » signifie que la case est vide (`NULL`). Les dates sans année sont en décembre 2026, sauf indication contraire. Les tableaux sont des extraits, pas une liste complète du fonds.

```mermaid
flowchart LR
    U["utilisateur<br/>Compte pour se connecter"] --- A["adherent<br/>Dossier pour emprunter"]
    A --- P["pret<br/>Qui a pris quelle copie ?"]
    P --- E["exemplaire<br/>Le livre physique"]
    E --- N["notice<br/>La fiche de cette édition"]
    A --- R["reservation<br/>Qui attend ce livre ?"]
    R --- N
```

**Exemple.** Pour afficher « Lina a emprunté *Les Misérables* », le serveur suit le compte `U17` jusqu’au dossier `A17`, puis lit le prêt `P83`. Ce prêt pointe vers la copie `E03`, qui pointe vers la notice `N42`. C’est la notice qui fournit le titre.

## 2. Comptes et dossiers d’adhésion

### `utilisateur` — une ligne pour chaque compte

**À quoi sert la table ?** À se connecter et à savoir ce que le compte a le droit de faire. Les administrateurs, les bibliothécaires et les lecteurs sont dans la même table. Leur rôle permet de les distinguer.

| `id` | `email` | `role` | `statut` |
|---|---|---|---|
| `U01` | `nadia@example.invalid` | `ADMIN` | `ACTIF` |
| `U02` | `mariam@example.invalid` | `BIBLIOTHECAIRE` | `ACTIF` |
| `U17` | `lina@example.invalid` | `LECTEUR` | `ACTIF` |
| `U18` | `noe@example.invalid` | `LECTEUR` | `ACTIF` |
| `U23` | `diallo@example.invalid` | `LECTEUR` | `ACTIF` |

**Quand la lire ou l’écrire ?** Le serveur lit le compte à la connexion et vérifie ses droits pour chaque action. L’administrateur gère les comptes du personnel. Pour un lecteur, le parcours prévu crée et lie le compte lors de l’inscription. `mot_de_passe_hash` contient une version protégée du mot de passe. `derniere_connexion` peut rester vide avant le premier accès. `cree_le` et `modifie_le` datent la création et les changements.

Le schéma ne stocke actuellement pas les noms et prénoms du personnel dans `utilisateur`. Nadia et Mariam sont les noms fictifs de nos exemples. Leur compte suffit pour gérer la bibliothèque. Si une personne du personnel veut aussi emprunter et y a droit, elle a besoin d’un dossier d’emprunt lié. [Table des comptes](database/schema.sql#L139) · [F-ADM-01](CAHIER_DES_CHARGES.md#L441)

### `adherent` — une ligne pour chaque dossier d’emprunt

**À quoi sert la table ?** À retrouver la personne au comptoir et à savoir à quelles règles elle est soumise. **Le rôle `LECTEUR` donne accès au portail ; le type `ETUDIANT` ou `ENSEIGNANT` détermine les règles de prêt.**

| `id` | Nom et prénom | `type` | `numero_carte` | `email` | `date_validite` | `statut` | `utilisateur_id` |
|---|---|---|---|---|---|---|---|
| `A17` | Lina Martin | `ETUDIANT` | `C-2026-0142` | `lina@example.invalid` | 31 août 2027 | `ACTIF` | `U17` |
| `A18` | Noé Bernard | `ETUDIANT` | `C-2026-0143` | `noe@example.invalid` | 31 août 2027 | `SUSPENDU` | `U18` |
| `A19` | Aya Robert | `ETUDIANT` | `C-2026-0144` | `aya@example.invalid` | 31 août 2027 | `ACTIF` | — |
| `A20` | Samir Petit | `ETUDIANT` | `C-2026-0145` | `samir@example.invalid` | 31 août 2027 | `ACTIF` | — |
| `A23` | Amadou Diallo | `ENSEIGNANT` | `C-2026-0146` | `diallo@example.invalid` | 31 août 2027 | `ACTIF` | `U23` |

**Quand la lire ou l’écrire ?** Le personnel crée le dossier à l’inscription, l’ouvre avant un prêt et le retrouve lors d’un renouvellement. Le serveur génère le numéro de bibliothèque. La carte étudiante peut justifier l’inscription. L’INE et le numéro de dossier de la scolarité ne figurent pas dans le modèle actuel. Le téléphone et la filière sont facultatifs. `date_inscription` garde la date d’entrée à la bibliothèque. Les dossiers d’exemple sans compte lié illustrent ce que le script actuel accepte.

Lina donne **une adresse e-mail**. La base a actuellement un champ dans chaque table et le parcours prévu maintient la même adresse dans les deux. Un dossier peut être actif au comptoir alors que son compte attend l’activation. Si Noé change de statut ou de coordonnées, on met à jour son dossier. Ses prêts restent reliés au même identifiant `A18`.

**Et « subscription » ?** Dans ce projet, on parle d’**adhésion à la bibliothèque**. Sa validité est dans `adherent.date_validite`. Un renouvellement met cette date à jour sur le même dossier. Le schéma actuel n’a ni table `subscription`, ni système de paiement d’abonnement. [F-ADH-01 à F-ADH-06](CAHIER_DES_CHARGES.md#L292)

## 3. Catalogue et copies physiques

### `notice` — une ligne pour décrire une édition

**À quoi sert la table ?** À enregistrer une seule fois les informations communes aux copies d’une édition. Le catalogue affiche ces informations.

| `id` | `titre` | `langue` | `cote` | `statut` |
|---|---|---|---|---|
| `N42` | Les Misérables | `fr` | `843 HUG` | `ACTIVE` |
| `N73` | Notre-Dame de Paris | `fr` | `843 HUG` | `ACTIVE` |
| `N74` | Dune | `fr` | `843 HER` | `ACTIVE` |
| `N75` | Le Petit Prince | `fr` | `843 SAI` | `ACTIVE` |
| `N76` | Astérix le Gaulois | `fr` | `BD GOS` | `ACTIVE` |

**Quand la lire ou l’écrire ?** Le personnel crée ou corrige la fiche, et l’application la lit en cherchant un titre ou en affichant un emprunt. L’ISBN, l’éditeur, l’année de cette édition, le sous-titre, le résumé et l’image de couverture sont des informations de la fiche. Une notice peut être préparée avant l’arrivée de la première copie. Les auteurs et les genres sont reliés par les tables ci-dessous.

Le champ automatique `recherche` prépare, dans un format prévu pour la recherche, des mots du titre, du sous-titre, du résumé et de la cote. On garde le titre complet *Les Misérables* dans `titre`. Quand une personne tape « miserables », le serveur doit normaliser la saisie et interroger la base pour retrouver la fiche. Le cahier prévoit également la recherche par auteur et par ISBN, que le serveur devra couvrir en complément du champ actuel. [F-CAT-01 et F-CAT-04](CAHIER_DES_CHARGES.md#L280)

### `exemplaire` — une ligne pour chaque copie physique

**À quoi sert la table ?** À suivre le livre précis que quelqu’un prend ou rend.

| `id` | `code_exemplaire` | `notice_id` | `localisation` | `statut` | `prix` |
|---|---|---|---|---|---|
| `E01` | `EX-0001` | `N42` | A3, étagère 02 | `DISPONIBLE` | — |
| `E02` | `EX-0002` | `N42` | A3, étagère 02 | `DISPONIBLE` | 18,50 |
| `E03` | `EX-0003` | `N42` | A3, étagère 03 | `DISPONIBLE` | 18,50 |
| `E10` | `EX-0101` | `N73` | A3, étagère 04 | `DISPONIBLE` | — |
| `E30` | `EX-0300` | `N74` | B2, étagère 01 | `DISPONIBLE` | 24,90 |

**Quand la lire ou l’écrire ?** À la réception d’un livre physique, le personnel l’enregistre et lui donne un code unique. Le code-barres est le dessin de l’étiquette qui encode ce code. On peut scanner l’étiquette ou saisir la valeur. Si la copie change de rayon, on met à jour `localisation`. La cote sur la notice sert de repère de rangement et peut rester la même. La date d’acquisition et le prix sont facultatifs ; un prix inconnu reste vide. La colonne `etat` peut par exemple indiquer `BON`.

**Attention au mot `DISPONIBLE` dans cette colonne.** Il décrit la situation de la copie dans le fonds. Pour savoir si elle est **libre tout de suite**, le système doit vérifier qu’aucun prêt en cours et aucune mise de côté ne la bloquent. Une copie `A_REMETTRE_EN_ETAT`, par exemple si sa couverture se détache, reste hors du prêt et de l’attribution d’une réservation. Un déplacement, une perte ou un retrait ont aussi leurs états. [F-CAT-03, F-CAT-09 et RM-18](CAHIER_DES_CHARGES.md#L282)

### `auteur` — une ligne pour chaque auteur

**À quoi sert la table ?** À saisir le nom une fois, même si plusieurs livres ont été écrits par la même personne.

| `id` | `nom` | `prenom` | `cree_le` |
|---|---|---|---|
| `AU1` | Hugo | Victor | 20 nov., 9 h |
| `AU2` | Herbert | Frank | 20 nov., 9 h 01 |
| `AU3` | de Saint-Exupéry | Antoine | 20 nov., 9 h 02 |
| `AU4` | Goscinny | René | 20 nov., 9 h 03 |
| `AU5` | Uderzo | Albert | 20 nov., 9 h 04 |

**Quand la lire ou l’écrire ?** Le personnel la consulte en préparant la notice. S’il trouve Victor Hugo, il réutilise `AU1`. S’il ne trouve pas l’auteur, il crée sa fiche. Le prénom peut être vide. La colonne nationalité a été retirée. [F-CAT-08](CAHIER_DES_CHARGES.md#L287) · [Migration 006](database/migrations/006_retirer_nationalite_auteur.sql)

### `notice_auteur` — une ligne par auteur associé à une notice

**À quoi sert la table ?** À dire **qui a écrit quelle édition** sans dupliquer les fiches d’auteur. `ordre` sert à afficher les auteurs dans l’ordre choisi.

| `notice_id` | `auteur_id` | `ordre` | Lecture |
|---|---|---:|---|
| `N42` | `AU1` | 1 | Les Misérables → Victor Hugo |
| `N73` | `AU1` | 1 | Notre-Dame de Paris → Victor Hugo |
| `N74` | `AU2` | 1 | Dune → Frank Herbert |
| `N76` | `AU4` | 1 | Astérix le Gaulois → René Goscinny |
| `N76` | `AU5` | 2 | Astérix le Gaulois → Albert Uderzo |

**Quand la lire ou l’écrire ?** À l’enregistrement de la notice, on ajoute ses liens d’auteur. À la lecture, on suit chaque lien pour afficher les noms. La dernière colonne explique les données et ne fait pas partie de la table. Le lien du *Petit Prince* avec `AU3` n’est pas montré dans cet extrait. L’association d’un même auteur à une même notice est unique.

### `genre` — une ligne pour chaque choix du filtre

**À quoi sert la table ?** À proposer une liste commune, par exemple « Historique », sans variantes de saisie d’une fiche à l’autre.

| `id` | `libelle` | `cree_le` |
|---|---|---|
| `G1` | Roman | 20 nov., 10 h |
| `G2` | Historique | 20 nov., 10 h 01 |
| `G3` | Science-fiction | 20 nov., 10 h 02 |
| `G4` | Jeunesse | 20 nov., 10 h 03 |
| `G5` | Bande dessinée | 20 nov., 10 h 04 |

**Quand la lire ou l’écrire ?** Le personnel choisit dans la liste en classant une notice. Le catalogue la lit pour afficher les filtres. Un changement de libellé se fait sur une seule ligne. Le genre « Roman » représente un choix du catalogue. Un éventuel code Dewey peut entrer dans la cote de la notice et le projet l’a retiré du genre.

### `notice_genre` — une ligne par genre choisi pour une notice

**À quoi sert la table ?** À classer un livre dans plusieurs genres. Le nombre de choix de la liste peut être petit, même si chaque livre peut avoir plusieurs genres.

| `notice_id` | `genre_id` | Lecture |
|---|---|---|
| `N42` | `G1` | Les Misérables est un roman. |
| `N42` | `G2` | On le retrouve aussi dans Historique. |
| `N73` | `G1` | Notre-Dame de Paris réutilise le choix Roman. |
| `N74` | `G3` | Dune est classé en Science-fiction. |
| `N76` | `G5` | Astérix le Gaulois est classé en Bande dessinée. |

**Quand la lire ou l’écrire ?** Quand le personnel coche « Roman » et « Historique », le serveur enregistre deux liens. Quand Lina filtre par « Historique », le serveur utilise les liens pour retrouver les notices. La colonne Lecture est explicative. Si l’équipe imposait un seul genre par livre, un lien unique dans `notice` serait une autre conception. Le projet retient le classement multiple. [F-CAT-01 et F-CAT-05](CAHIER_DES_CHARGES.md#L280)

## 4. Prêts, réservations et sanctions

Les exemples de circulation ci-dessous se placent le **23 décembre à 10 h 30**, après le retrait par Lina de la copie qu’elle attendait. Les achats, les notifications et les chiffres journaliers sont des extraits de suivi.

### `pret` — une ligne pour chaque emprunt

**À quoi sert la table ?** À dire **qui a pris quelle copie, quand et avec quelle échéance**. Au retour, le personnel complète la même ligne.

| `id` | `adherent_id` | `exemplaire_id` | `date_pret` | `date_echeance` | `date_retour` | `nb_prolongations` | `statut` |
|---|---|---|---|---|---|---:|---|
| `P81` | `A17` · Lina | `E10` | 1ᵉʳ déc. | 31 déc. | 18 déc. | 1 | `TERMINE` |
| `P82` | `A18` · Noé | `E03` | 1ᵉʳ déc. | 21 déc. | 22 déc. | 0 | `TERMINE` |
| `P83` | `A17` · Lina | `E03` | 23 déc. | 14 janv. 2027 | — | 0 | `EN_COURS` |
| `P84` | `A20` · Samir | `E02` | 4 déc. | 24 déc. | — | 0 | `EN_COURS` |
| `P85` | `A19` · Aya | `E01` | 4 déc. | 24 déc. | — | 0 | `EN_COURS` |

**Quand la lire ou l’écrire ?** Le serveur ouvre le prêt après ses contrôles. Il lit cette table quand Lina consulte son historique ou quand le personnel veut savoir combien de livres elle a déjà chez elle. Il la met à jour au retour, lors d’une prolongation accordée ou si la copie est déclarée perdue. `agent_id` garde le compte qui a enregistré le départ, s’il est renseigné. `notes` est facultatif. `cree_le` et `modifie_le` datent les écritures.

Noé et Lina ont emprunté la même copie `E03` à des moments différents. La base interdit deux prêts ouverts simultanément pour cette copie. L’état « en retard » est calculé d’après l’échéance et l’état du prêt. Il ne devient pas un statut stocké. Les dates illustrent le calcul du script en jours ouverts, avec les samedis, dimanches, Noël et le 1ᵉʳ janvier fermés. [F-CIR-01 à F-CIR-07](CAHIER_DES_CHARGES.md#L325)

### `reservation` — une ligne pour chaque place demandée dans une file

**À quoi sert la table ?** À retenir quel dossier attend quelle édition. Au départ, le lecteur réserve le titre. La copie est choisie quand une copie se libère.

| `id` | `adherent_id` | `notice_id` | `date_demande` | `statut` | `exemplaire_id` | `date_expiration` |
|---|---|---|---|---|---|---|
| `R21` | `A17` · Lina | `N42` | 14 déc., 9 h | `RETIREE` | `E03` | 24 déc., 10 h |
| `R22` | `A23` · M. Diallo | `N42` | 16 déc., 10 h | `EN_ATTENTE` | — | — |
| `R23` | `A19` · Aya | `N74` | 17 déc., 11 h | `PRETE` | `E30` | 24 déc., 11 h |
| `R24` | `A20` · Samir | `N73` | 16 déc., 14 h | `EXPIREE` | `E10` | 20 déc., 10 h |
| `R25` | `A20` · Samir | `N75` | 20 déc., 14 h | `ANNULEE` | — | — |

**Quand la lire ou l’écrire ?** On la crée quand le lecteur réserve une édition indisponible. On la lit pour savoir qui est le premier et pour afficher la position. La date de demande classe la file, puis l’identifiant départage les demandes à la même heure. Le rang est calculé et n’est pas écrit dans la table. La base vérifie que la copie appartient à la notice et qu’elle est libre. Elle complète la copie et la date limite quand la demande passe à `PRETE`. Une copie est alors mise de côté pour le lecteur désigné. Les valeurs d’une attribution passée peuvent rester visibles sur la ligne expirée ou retirée. `cree_le` et `modifie_le` datent les écritures.

Pour Lina, la demande du 14 décembre n’a pas choisi la copie. Le 22 à 10 h, Noé rend `E03`. Lina est la première, donc le délai de 48 heures commence le 22 à 10 h. Elle vient le 23. Le nouveau prêt `P83` commence et la réservation passe à `RETIREE`. [F-RES-01 à F-RES-05, RM-10 et RM-11](CAHIER_DES_CHARGES.md#L349)

### `sanction` — une ligne pour chaque période de blocage motivée

**À quoi sert la table ?** À dire **qui est bloqué, pourquoi et pendant quelle période**. Le serveur consulte ces dates lorsqu’un lecteur veut emprunter ou réserver.

| `id` | `adherent_id` | `pret_id` | `type` | `motif` | `date_debut` | `date_fin` | `levee_par` |
|---|---|---|---|---|---|---|---|
| `S01` | `A18` · Noé | `P82` | `RETARD` | Un jour de retard | 22 déc. | 23 déc. | — |
| `S02` | `A19` · Aya | — | `ABUS` | décision manuelle motivée | 1ᵉʳ nov. | 4 nov. | — |
| `S03` | `A20` · Samir | — | `PERTE` | décision documentée par le personnel | 8 nov. | 15 nov. | — |
| `S04` | `A17` · Lina | — | `AUTRE` | décision manuelle de démonstration | 2 oct. | 3 oct. | — |
| `S05` | `A23` · M. Diallo | — | `ABUS` | dossier examiné puis levée enregistrée | 12 oct. | 13 oct. | `U01` |

**Quand la lire ou l’écrire ?** Quand Noé rend le livre en retard, la base connaît la durée totale du retard, lit le barème dans `parametre` et crée `S01`. Une sanction manuelle peut exister sans prêt associé. `cree_le` date l’enregistrement. `levee_par` indique qui a levé la sanction, mais le parcours doit aussi faire cesser le blocage en cohérence avec la période. Le script contrôle une fenêtre avec les bornes incluses. La date du jour décide si une sanction s’applique encore. Le statut `SUSPENDU` du dossier sert aussi à l’affichage. Le retard d’un prêt encore dehors peut déjà bloquer selon `RM-08`, avant la création d’une sanction au retour. [RM-09 et F-ADH-07](CAHIER_DES_CHARGES.md#L481) · [Calcul de la sanction](database/schema.sql#L1201)

## 5. Notifications, réglages, suivi, achats et favoris

### `notification` — une ligne pour chaque message à traiter

**À quoi sert la table ?** À se souvenir de **qui prévenir, à quel sujet et où en est l’envoi**. Une réservation peut être prête alors que son e-mail attend encore.

| `id` | `adherent_id` | `type` | `canal` | `statut_envoi` | Mise en file |
|---|---|---|---|---|---|
| `M01` | `A17` | `RESERVATION_DISPONIBLE` | `EMAIL` | `ENVOYE` | 22 déc., 10 h |
| `M02` | `A18` | `ALERTE_J1` | `EMAIL` | `ENVOYE` | 20 déc., 8 h |
| `M03` | `A18` | `SANCTION_RETARD` | `EMAIL` | `ECHEC` | 22 déc., 10 h |
| `M04` | `A19` | `RESERVATION_DISPONIBLE` | `EMAIL` | `EN_ATTENTE` | 22 déc., 11 h |
| `M05` | `A20` | `RESERVATION_RAPPEL` | `EMAIL` | `ANNULE` | 19 déc., 22 h |

`adherent_id` suffit à retrouver le destinataire. Le système prépare le texte dès qu’il connaît l’opération. Pour les alertes et relances de prêt, `empreinte` distingue deux emprunts du même lecteur le même jour. Elle sert au contrôle des doublons et ne permet pas de naviguer vers un prêt ou une réservation.

**Quand la lire ou l’écrire ?** Le script prépare déjà certains rappels et messages de disponibilité, de sanction ou de perte. Le rappel `M05` illustre un parcours prévu à intégrer. Un programme Node.js doit lire les messages à envoyer, trouver l’adresse via `adherent_id` et les remettre à la messagerie. Un message `IN_APP` est destiné au portail. `contenu` garde le texte si besoin et `cree_le` date la création. `date_envoi` porte actuellement la date de mise en file. `jour_envoi` en déduit la date en heure de Paris pour empêcher le même type d’alerte sur le même prêt le même jour. `ENVOYE` signifie que le service de messagerie a accepté le message, pas que le lecteur l’a ouvert. [F-NOT-01 à F-NOT-07, RM-19](CAHIER_DES_CHARGES.md#L378) · [Détail des douze types et de l’envoi SMTP](NOTIFICATIONS_ET_GRAPHIQUES.md#3-toutes-les-valeurs-possibles-de-la-colonne-type)

### `parametre` — une ligne pour chaque réglage

**À quoi sert la table ?** À modifier les règles sans modifier le programme. Une règle s’applique aux opérations concernées, sans être recopiée dans chaque dossier.

| `cle` | `valeur` | `type` | `description` |
|---|---|---|---|
| `quota_pret_etudiant` | `3` | `ENTIER` | Nombre maximal de prêts étudiants en même temps |
| `duree_pret_etudiant` | `14` | `DUREE_JOURS` | Durée du prêt étudiant en jours ouverts dans le script |
| `prolongations_max` | `1` | `ENTIER` | Nombre maximal de prolongations d’un prêt |
| `reservation_delai_retrait_heures` | `48` | `ENTIER` | Nombre d’heures pour retirer une réservation prête |
| `jours_fermeture_hebdomadaire` | `6,7` | `TEXTE` | Samedi et dimanche fermés |

**Quand la lire ou l’écrire ?** La base lit la clé dont elle a besoin. Par exemple, pour Lina, elle choisit le quota étudiant, convertit le texte `3` en nombre et compare ce nombre à ses prêts ouverts. `modifie_par` et `modifie_le` indiquent qui a modifié la règle et quand, si le compte a été renseigné. On lit aussi des réglages pour le barème des sanctions et la durée de prolongation. Quand l’administrateur passe le quota de 3 à 4, une seule valeur change. Le prochain prêt utilise le nouveau plafond. Les échéances déjà données restent enregistrées. [F-ADM-03](CAHIER_DES_CHARGES.md#L443) · [Accès aux paramètres](database/schema.sql#L530)

### `journal_audit` — une ligne pour chaque changement suivi

**À quoi sert la table ?** À expliquer **qui a changé quoi, sur quelle ligne et quand**. Les exemples ci-dessous n’affichent que les morceaux utiles des valeurs avant et après.

| `id` | `acteur_id` | `action` | `entite` / `entite_id` | Avant | Après | `horodatage` |
|---|---|---|---|---|---|---|
| `1040` | `U02` | `CREATION` | `adherent` / `A17` | — | Dossier de Lina `ACTIF` | 1ᵉʳ déc., 9 h |
| `1042` | `U02` | `MODIFICATION` | `pret` / `P81` | Échéance le 21 déc., 0 prolongation | Échéance le 31 déc., 1 prolongation | 3 déc., 15 h |
| `1045` | `U02` | `MODIFICATION` | `pret` / `P82` | `EN_COURS` | `TERMINE` | 22 déc., 10 h |
| `1046` | `U02` | `CREATION` | `sanction` / `S01` | — | Sanction de retard pour Noé | 22 déc., 10 h |
| `1049` | `U01` | `MODIFICATION` | `parametre` / — | Quota enseignant : 5 | Quota enseignant : 6 | 22 déc., 11 h |

**Quand la lire ou l’écrire ?** Après une modification sur l’une des tables suivies, PostgreSQL ajoute automatiquement une trace dans la même opération. Les tables suivies sont `adherent`, `notice`, `exemplaire`, `pret`, `sanction`, `parametre` et `jour_fermeture`. Le serveur doit transmettre l’identité du compte à la base pour remplir `acteur_id`. La fonction actuelle ne renseigne pas `ip`. `valeur_avant` et `valeur_apres` peuvent contenir des lignes complètes ; le filtrage des données sensibles reste à faire. Pour un réglage ou une fermeture, `entite_id` est vide. La clé ou la date figure dans les valeurs auditées. Une trace existante ne se corrige pas directement : un nouveau changement métier crée une nouvelle trace. [F-ADM-04](CAHIER_DES_CHARGES.md#L444) · [Écritures suivies et exemples détaillés](GUIDE_REVISION_UCT.md#journal_audit--qui-a-fait-quoi-)

### `jour_fermeture` — une ligne pour chaque date fermée par exception

**À quoi sert la table ?** À signaler une date précise où la bibliothèque est fermée. Les fermetures habituelles de la semaine se trouvent dans `parametre`.

| `jour` | `libelle` | `modifie_par` |
|---|---|---|
| 25 déc. 2026 | Noël | `U01` |
| 1ᵉʳ janv. 2027 | Jour de l’An | `U01` |
| 15 janv. 2027 | Inventaire | `U01` |
| 29 mars 2027 | Fermeture de printemps | `U01` |
| 14 juil. 2027 | Fermeture de juillet | `U01` |

Le compte `U01` est celui de Nadia, administratrice. La base vérifie le rôle et l’état du compte transmis par le serveur. Elle conserve le dernier responsable dans `modifie_par` et l’historique des changements dans `journal_audit`.

**Quand la lire ou l’écrire ?** Un administrateur renseigne le calendrier dans le parcours d’administration prévu. Le calcul du prêt ou de la prolongation teste la date et les fermetures hebdomadaires. Exemple avec un prêt d’essai de trois jours ouverts le 31 décembre : le système saute le vendredi 1ᵉʳ janvier et le week-end, puis compte lundi 4, mardi 5 et mercredi 6. La date enregistrée est le 6 janvier. Ajouter une fermeture ne recalcule pas les échéances déjà données. Les 48 heures de retrait d’une réservation suivent leur propre calcul. [RM-13 et F-ADM-07](CAHIER_DES_CHARGES.md#L447) · [Calendrier SQL](database/schema.sql#L569)

### `suggestion_acquisition` — une ligne pour chaque proposition d’achat

**À quoi sert la table ?** À suivre une idée d’achat du signalement jusqu’à la décision et à la commande. Cette ligne ne représente aucune copie physique.

| `id` | `notice_id` | `motif` | `nb_reservations` | `statut` | `traite_par` | `traite_le` |
|---|---|---|---:|---|---|---|
| `ACH01` | `N42` | Plus de copie libre | 2 | `COMMANDEE` | `U01` | 18 déc. |
| `ACH02` | `N74` | File d’attente persistante | 3 | `VALIDEE` | `U01` | 22 déc. |
| `ACH03` | `N75` | Réservations sans copie libre | 2 | `NOUVELLE` | — | — |
| `ACH04` | `N76` | Plusieurs demandes | 4 | `REJETEE` | `U01` | 16 déc. |
| `ACH05` | `N73` | Nombre de demandes élevé au repérage | 3 | `REJETEE` | `U01` | 12 déc. |

**Quand la lire ou l’écrire ?** Le système crée une ligne en repérant le manque. Le personnel la consulte et enregistre la décision dans le parcours prévu. `cree_le` date la proposition. `nb_reservations` garde le chiffre observé au moment du signalement. Il ne dit pas combien de livres acheter. `traite_par` et `traite_le` peuvent dater le traitement. Aucun état « reçu » ni lien vers un exemplaire acheté n’est prévu dans la table actuelle. La copie physique est enregistrée séparément quand elle arrive. [F-INN-03](CAHIER_DES_CHARGES.md#L557) · [Règle de détection](database/schema.sql#L1360)

### `favori` — les livres que le lecteur souhaite retrouver

**Un cœur sur chaque couverture.** Dans le portail prévu, le lecteur clique sur ♡ pour garder un titre dans **Mes favoris**. Le cœur devient ♥. Le livre reste disponible pour les autres lecteurs. Le lecteur peut le réserver ou l’emprunter plus tard selon les conditions habituelles.

| `adherent_id` | `notice_id` | `ajoute_le` | `retire_le` |
|---|---|---|---|
| `A17` · Lina | `N74` · Dune | 2 déc., 10 h | — |
| `A17` · Lina | `N75` · Le Petit Prince | 3 déc., 14 h | 6 déc., 9 h |
| `A18` · Noé | `N74` · Dune | 4 déc., 11 h | — |
| `A23` · Amadou | `N73` · Notre-Dame de Paris | 5 déc., 16 h | — |
| `A23` · Amadou | `N75` · Le Petit Prince | 6 déc., 10 h | — |

**Pourquoi deux clés étrangères ?** Lina et Noé ont tous les deux choisi *Dune*. La première colonne indique à qui appartient le cœur, la deuxième désigne la notice du livre. Ensemble, elles forment la clé primaire. Lina ne peut donc pas ajouter deux fois le même titre. Aucune copie physique ne lui est attribuée.

**Que se passe-t-il au retrait ?** Lina a retiré *Le Petit Prince* le 6 décembre. Il disparaît de sa liste, mais reste chez Amadou. Si elle le remet en favori, la base actualise la date d’ajout de la même ligne et vide la date de retrait.

### Comment proposer d’autres livres ?

**Avec l’accord du lecteur**, la base compare les auteurs et les genres des favoris actifs, des emprunts et des réservations non annulées. Par exemple, un nouveau lecteur qui aime *Les Misérables* peut découvrir *Notre-Dame de Paris*, également de Victor Hugo. Les titres déjà connus ne sont pas proposés.

**Sans cet accord**, le lecteur conserve ses favoris. Le champ `adherent.personnalisation_le` reste vide ou redevient vide au retrait de l’accord. Aucun courriel n’est envoyé.

**Le top 10 du mois** est commun à tous. Il compte les prêts de chaque titre, toutes copies confondues, sur le mois civil choisi. Ni les cœurs ni les réservations ne gonflent ce classement.

## 6. Suivre tous les parcours

[Schémas par parcours avec les tables et colonnes lues ou modifiées](SCHEMAS_PARCOURS_BDD.md).

### A. Ajouter au catalogue ou importer des livres

Saisir une notice à la main et importer le fonds ont la même destination : **une fiche par édition, une ligne par copie physique**. La recherche par ISBN peut proposer le titre, l’auteur, l’éditeur et l’année. Le personnel vérifie la proposition avant enregistrement.

```mermaid
flowchart TD
    M["Saisie manuelle ou recherche par ISBN"] --> V["Contrôler la fiche et ses copies"]
    I["Importer le fonds depuis un CSV ou un fichier Excel"] --> S["Simuler l’import<br/>Montrer créations, doublons et erreurs"]
    S --> C["Le personnel confirme le lot"]
    C --> V
    V --> N["Créer ou retrouver la notice de l’édition"]
    N --> G["Réutiliser auteurs et genres<br/>Enregistrer leurs liens"]
    N --> E["Créer une ligne exemplaire par copie reçue"]
    E --> K["Le catalogue affiche les copies et calcule le nombre de copies libres"]
```

**Exemple d’import.** Deux lignes du fichier désignent la même édition des *Misérables*, l’une avec le code `EX-0001`, l’autre `EX-0002`. La simulation propose **une notice à retrouver ou à créer et deux exemplaires**. Si `EX-0001` existe déjà, elle signale le doublon. Une édition incertaine sans ISBN peut être revue par le personnel. La simulation ne modifie aucune table ; la confirmation déclenche l’enregistrement des lignes acceptées. Après confirmation, un même identifiant de copie ne peut pas être utilisé pour deux livres. L’interface d’import et la recherche ISBN sont prévues, elles ne sont pas livrées par le SQL seul. [F-INT-01 et F-INT-02](CAHIER_DES_CHARGES.md#L458)

Un fichier d’import pourrait être présenté comme ceci. Le format exact des colonnes reste à définir avec l’équipe.

```csv
titre;editeur;code_exemplaire;localisation
Les Misérables;Éditeur démo;EX-0001;A3 étagère 02
Les Misérables;Éditeur démo;EX-0002;A3 étagère 02
```

**Autres actions catalogue.** Un invité peut chercher et filtrer sans compte. Le serveur lit les notices, leurs auteurs et genres, puis calcule leur disponibilité. Au comptoir, une copie abîmée passe à `A_REMETTRE_EN_ETAT` puis redevient prêtable après remise en état. Une copie déplacée change d’emplacement. Pour une copie retirée ou une notice archivée, le parcours conserve l’historique et vérifie les prêts et réservations concernés avant l’action. [Catalogue et archivage](CAHIER_DES_CHARGES.md#L272) · [Catalogue ouvert, F-LEC-06](CAHIER_DES_CHARGES.md#L403)

### B. Capter une adhésion au comptoir ou importer depuis la scolarité

```mermaid
flowchart TD
    A["Au comptoir : le personnel saisit un dossier"] --> C["Le serveur contrôle identité, type, validité et doublons"]
    B["La scolarité fournit un fichier CSV"] --> S["Prévisualiser les dossiers à créer, ignorer ou rejeter"]
    S -->|Lot validé| C
    C -->|Dossier accepté| D["Créer adherent et générer un numéro de bibliothèque"]
    C -->|Dossier à corriger| X["Donner le motif sans créer de doublon"]
    D --> U["Créer et relier le compte lecteur dans le parcours prévu"]
    U --> E["Envoyer le lien d’activation"]
    E --> P["Le lecteur choisit son mot de passe puis accède au portail"]
    D --> K["Le dossier peut déjà servir au prêt au comptoir"]
```

1. **Au comptoir**, Lina montre sa carte étudiante. Le personnel renseigne son identité, son e-mail, sa catégorie et la fin de validité. La date de départ est enregistrée. L’INE et le numéro de dossier scolarité ne figurent pas dans le modèle actuel.
2. **Par import**, le serveur valide les colonnes attendues, la catégorie, les dates et les règles de doublon. Par exemple, il peut afficher « Lina existe déjà, dossier ignoré », « Amadou Diallo, dossier créé après confirmation » et « adresse e-mail manquante, ligne rejetée ». L’import doit produire un rapport avec les motifs.
3. **À la validation**, le serveur enregistre le dossier. Dans le parcours prévu, il crée le compte lecteur avec la même adresse e-mail, relie les deux lignes, puis déclenche l’envoi du lien. L’envoi a lieu après validation de l’enregistrement. Lina choisit son mot de passe via un lien limité dans le temps et à usage unique. En cas d’expiration, un renouvellement du lien vise le même compte.
4. **Dès le comptoir**, le dossier sert à enregistrer un prêt. Le bibliothécaire agit avec son propre compte. Après activation, Lina se connecte et voit son propre dossier. L’identifiant d’un autre lecteur fourni par un navigateur ne doit donner aucun accès à ses données.

Exemple de fichier de la scolarité à simuler avant confirmation. Il suffit que Lina existe déjà dans la base pour que sa ligne soit signalée comme un doublon.

```csv
nom;prenom;email;type;date_validite
Martin;Lina;lina@example.invalid;ETUDIANT;2027-08-31
Diallo;Amadou;diallo@example.invalid;ENSEIGNANT;2027-08-31
Robert;Aya;;ETUDIANT;2027-08-31
```

**Personnel et enseignants.** Un administrateur gère les comptes du personnel, dont le rôle est `ADMIN` ou `BIBLIOTHECAIRE`. Un professeur qui emprunte est inscrit comme `ENSEIGNANT` dans `adherent`. Son accès portail est un accès lecteur. Les valeurs initiales prévoient six prêts simultanés et trente jours de durée pour un enseignant. **Personnes extérieures.** Le périmètre souhaité limite les nouveaux dossiers aux personnes rattachées à l’établissement. Le schéma prévoit encore `EXTERNE` ; cette restriction reste à aligner au cahier et à vérifier côté serveur. Les invités peuvent consulter le catalogue. Le rattachement et la nationalité sont des notions différentes. [F-ADH-01, F-ADH-09, F-INT-04 et F-ADM-01](CAHIER_DES_CHARGES.md#L292) · [Rôles et exemples](GUIDE_REVISION_UCT.md#où-sont-les-administrateurs-les-bibliothécaires-et-les-enseignants-)

### C. Renouveler une adhésion et gérer l’accès

```mermaid
flowchart LR
    A["Date de validité proche"] --> N["Alerter à J-30 puis J-7<br/>Tâches à brancher"]
    N --> V["Le personnel vérifie que la personne est toujours éligible"]
    V -->|Renouveler| D["Modifier la date de validité du même dossier"]
    V -->|Pas de renouvellement| E["À l’échéance, le dossier expire"]
    D --> H["Même carte et même historique"]
    I["Désactivation décidée par le personnel autorisé"] --> X["Dossier INACTIF<br/>Nouveaux prêts et réservations bloqués"]
```

**Exemple.** Le dossier `A17` de Lina arrive à échéance le 31 août 2027. S’il est renouvelé et reste éligible, le personnel met à jour `date_validite`, par exemple vers le 31 août 2028. Lina garde son numéro et ses anciens prêts. Les notifications prévues à J-30 et J-7 doivent être branchées. Un changement de mot de passe modifie l’accès au compte, pas la validité de l’adhésion. La désactivation du dossier garde ses coordonnées et l’historique ; l’établissement doit fixer les durées et les traitements de fin de conservation avant usage réel. Il n’y a pas de nouvelle ligne `subscription` à créer. [F-ADH-05 et F-ADH-06](CAHIER_DES_CHARGES.md#L304) · [RM-17](CAHIER_DES_CHARGES.md#L491) · [Mot de passe oublié, F-LEC-07](CAHIER_DES_CHARGES.md#L404)

### D. Enregistrer un prêt puis demander une prolongation

```mermaid
flowchart TD
    D["Ouvrir le dossier du lecteur"] --> V["Vérifier dossier, quota, suspension et retard"]
    E["Scanner ou saisir le code de la copie"] --> V
    V -->|Refus| F["Afficher le motif"]
    V -->|Accord et copie prêtable| H["Calculer la date limite avec les réglages et le calendrier"]
    H --> P["Créer une ligne pret"]
    P --> L["Le lecteur retrouve son prêt dans Mes emprunts"]
    P --> R["Demande de prolongation"]
    R --> T{"Prêt ouvert et à temps<br/>Prolongation restante<br/>File compatible ?"}
    T -->|Oui| J["Modifier l’échéance et augmenter le compteur sur le même prêt"]
    T -->|Non| U["Expliquer le refus et garder le prêt tel quel"]
```

**Exemple du prêt.** Le 1ᵉʳ décembre, le bibliothécaire ouvre le dossier `A17`, scanne `EX-0101` et enregistre le prêt `P81`. La base sait qu’il s’agit de la copie `E10`. Elle choisit le quota étudiant, compte les prêts déjà ouverts et vérifie que la copie est prêtable. Elle enregistre la date du prêt et la date à laquelle le livre est attendu. Si le quota est atteint, elle refuse l’écriture et le serveur explique la cause.

**Exemple de la prolongation.** Le 3 décembre, Lina clique sur **« Prolonger »** dans *Mes emprunts*. Le serveur vérifie que `P81` lui appartient. La base lit `nb_prolongations = 0` et le réglage `prolongations_max = 1`. Elle vérifie aussi le retard, l’état du prêt et si la règle interdit de prolonger une édition déjà demandée. Si les vérifications passent, elle ajoute la durée réglée et passe le compteur à `1` sur `P81`. Pour la date d’exemple, l’échéance passe du 21 au 31 décembre. Un second clic peut être refusé parce que la prolongation a déjà été utilisée. [Prêt et échéance](CAHIER_DES_CHARGES.md#L325) · [Contrôle de la prolongation](database/schema.sql#L997)

### E. Réserver un titre, attendre, retirer ou annuler

```mermaid
flowchart TD
    A["Lina se connecte et choisit Les Misérables"] --> B["Le serveur retrouve son dossier et contrôle la demande"]
    B -->|Demande recevable| C["EN_ATTENTE<br/>Dossier plus notice, aucune copie attribuée"]
    B -->|Demande refusée| F["Afficher le motif et garder la file telle quelle"]
    C -->|Une copie prêtable se libère et Lina est première| D["PRETE<br/>Attribuer la copie, fixer la limite de retrait et prévenir Lina"]
    C -->|Lina annule| H["ANNULEE"]
    D -->|Lina vient au comptoir| E["Créer un prêt pour la copie<br/>Réservation RETIREE"]
    D -->|Lina annule| H
    D -->|Délai dépassé lors du contrôle| I["EXPIREE"]
    H --> J["Réexaminer la file si une copie a été libérée"]
    I --> J
```

Au départ, le système ne sait pas si `EX-0001`, `EX-0002` ou `EX-0003` se libérera en premier. La ligne `R21` n’indique donc aucune copie. Quand `EX-0003` revient réellement et que Lina est première, la ligne reçoit `E03` et une date limite de retrait. Le retrait déclenche un **nouveau prêt** et clôture la réservation. L’annulation et l’expiration libèrent une copie mise de côté pour la rendre à la file. Le script réexamine la file à l’expiration et à l’annulation. Le parcours de réception doit aussi le faire à l’arrivée d’une copie. Le passage horaire d’expiration est prévu au cahier. [F-RES-01 à F-RES-05](CAHIER_DES_CHARGES.md#L349) · [Attribution et expiration](database/schema.sql#L1127)

### F. Retourner un livre, traiter un retard ou déclarer une perte

```mermaid
flowchart TD
    A["Scanner ou saisir le code du livre rendu"] --> B["Retrouver l’unique prêt en cours de cette copie"]
    B --> C["Compléter le même prêt<br/>Date de retour et TERMINE"]
    C --> D{"Retour après la date prévue ?"}
    D -->|Oui| S["Lire le barème dans parametre<br/>Créer sanction et préparer un message"]
    D -->|Non| R["Examiner la file de la notice"]
    S --> R
    R -->|Quelqu’un attend et la copie est prêtable| P["Mettre la copie de côté et préparer un message"]
    R -->|Personne n’attend| L["La copie peut redevenir libre"]
```

**Que devient le retard ?** Tant que le livre est dehors, le système compare l’échéance à la date du jour. Le réglage peut bloquer un autre prêt. Au retour, le système peut calculer le retard total. Noé devait rendre `E03` le 21 et le rend le 22. Le système lit le barème de suspension et crée `S01`. Si le personnel constate une perte, le parcours enregistre une clôture `PERDU` et la copie passe à `PERDU` ; elle ne revient pas en rayon. La procédure de sanction pour perte reste à intégrer côté métier. Le journal garde les écritures couvertes, par exemple la clôture du prêt et la création de la sanction. [F-CIR-04, F-CIR-06 et F-CIR-09](CAHIER_DES_CHARGES.md#L328) · [Effets d’une clôture](database/schema.sql#L928)

### G. Détecter un manque, acheter et recevoir une copie

```mermaid
flowchart LR
    T["Tâche de nuit prévue"] --> V{"Au moins deux demandes actives<br/>Aucune copie libre<br/>Aucune proposition ouverte ?"}
    V -->|Oui| N["Suggestion NOUVELLE"]
    V -->|Non| Z["Ne rien créer"]
    N --> A["Une personne habilitée examine la demande"]
    A -->|Budget approuvé| B["VALIDEE"]
    A -->|Refus| R["REJETEE"]
    B --> C["Commande passée · COMMANDEE"]
    C --> D["Le livre arrive réellement"]
    D --> E["Le bibliothécaire crée exemplaire<br/>La copie rejoint sa notice"]
```

**Exemple avec Les Misérables.** Lina et M. Diallo ont une demande active et les trois copies sont prises. Au passage prévu de nuit, la fonction peut créer `ACH01`. La personne habilitée vérifie le budget. Le rôle exact de validation n’est pas défini dans le cahier. Pour l’exemple, l’administratrice Nadia approuve et le service d’achat passe la commande. Après la commande, la bibliothèque a toujours trois copies. Quand la quatrième arrive, le bibliothécaire la réceptionne sous `EX-0004` et crée une ligne liée à `N42`. Si une demande attend encore, le parcours de réception doit relancer l’attribution de la file. Le traitement ne commande jamais un livre à lui seul. [F-INN-03](CAHIER_DES_CHARGES.md#L557) · [Déclencheur planifié et règle SQL](database/schema.sql#L1360)

### H. Préparer un e-mail ou un message du portail

```mermaid
flowchart LR
    A["Une copie est attribuée<br/>ou une tâche détecte un rappel"] --> B["Créer une notification EN_ATTENTE"]
    B --> C["Le programme Node.js lit le message et retrouve le dossier"]
    C -->|EMAIL| D["Remettre le message au serveur SMTP"]
    C -->|IN_APP| E["Rendre le message consultable sur le portail"]
    D --> F["Mettre à jour le résultat : ENVOYE ou ECHEC"]
```

**Exemple.** `R21` passe à `PRETE`, donc la base prépare `M01` avec l’adresse à retrouver via le dossier de Lina. Le message reste en attente jusqu’à ce qu’un programme Node.js le traite. Pour un e-mail, ce programme utilise un serveur de messagerie SMTP et met à jour le résultat. Un rappel de prêt à J-1 peut être préparé à 8 h par une tâche planifiée. La règle `RM-19` évite deux lignes du même type, pour le même prêt et le même jour. Le script ne branche pas l’envoi réel ni le suivi « lu ou non lu » du portail. [Voir les douze types et le trajet de l’e-mail](NOTIFICATIONS_ET_GRAPHIQUES.md)

### I. Modifier une règle, consulter les traces et afficher les graphiques

```mermaid
flowchart LR
    A["Admin · règle ou calendrier"] --> B["Express vérifie les droits"]
    B --> C["PostgreSQL met à jour la règle"]
    C -->|Écritures suivies| J["journal_audit<br/>avant, après, auteur, date"]
    C -->|Nouvelle opération| P["Contrôles du prêt ou de la réservation"]
    T["Période demandée et droits vérifiés"] --> S["PostgreSQL regroupe les opérations par date"]
    S --> X["Express renvoie les chiffres autorisés"]
    X --> R["React affiche les filtres et reçoit les données"]
    R --> G["Chart.js dessine le graphique"]
```

- **Règle ou calendrier.** Nadia fait passer le quota de trois à quatre en changeant une ligne de `parametre`. Le prochain prêt lit ce plafond. Pour une fermeture exceptionnelle, elle enregistre la date dans `jour_fermeture`. Les échéances déjà enregistrées ne sont pas recalculées.
- **Audit.** Le serveur renseigne le compte courant pour la transaction. Quand une écriture suivie aboutit en base, le déclencheur ajoute une ligne avec l’état avant et après. Une simple lecture ou une transaction annulée ne laisse pas de trace par ce mécanisme. L’administration consulte le journal sans modifier les anciennes traces.
- **Tableau de bord.** PostgreSQL compte, Express contrôle les droits et transmet, React gère la page et la période, Chart.js dessine les courbes ou les barres. Si la responsable sélectionne le 10 et le 11 décembre, l’exemple donne **12** et **18** prêts. L’export doit utiliser les chiffres et les filtres autorisés par le serveur. [F-ADM-03, F-ADM-04, F-STA-01 à F-STA-07](CAHIER_DES_CHARGES.md#L424)

## 7. Ce que la base fait déjà et ce qui reste à intégrer

| Déjà dans PostgreSQL | À mettre en œuvre dans l’application |
|---|---|
| Tables et liens, unicité des codes, protection contre deux prêts ouverts sur la même copie. | Formulaires, scan, recherche, contrôle des droits côté serveur et retours d’erreur clairs. |
| Calcul des échéances et vérifications des prêts, prolongation, retour, retard et sanctions. | Interfaces du comptoir et du portail, activation et récupération du mot de passe, gestion des comptes. |
| File de réservation, attribution, fonctions d’expiration et préparation de certains messages. | Déclenchement après tous les événements concernés, tâches planifiées, service SMTP et préférences de notification. |
| Réglages, calendrier, audit, suggestions d’achat et calcul des statistiques à la demande. | Écrans d’administration et d’achat, imports et simulation, exports, planification et tableaux de bord. |
| Favoris privés, consentement, suggestions par auteur ou genre et top 10 mensuel. | Bouton cœur, liste personnelle, choix de personnalisation et affichage des suggestions. |

Le modèle fait la différence entre **l’état d’une copie** et **sa disponibilité réelle**. Il garde l’historique quand un prêt se termine, quand un dossier est désactivé et quand une fiche est archivée. Le contrôle final de chaque action appartient au serveur, même si le navigateur masque les boutons interdits. Ce guide utilise la convention du script qui compte les jours ouverts un à un. Le cahier formule aussi une règle de report quand une échéance tombe un jour fermé ; les deux approches peuvent donner des dates différentes. Pour choisir la règle à mettre en production, le cahier fait foi.

**Pour continuer :** [Cahier des charges](CAHIER_DES_CHARGES.md) · [Schéma PostgreSQL complet](database/schema.sql) · [Questions du professeur et réponses à l’oral](GUIDE_REVISION_UCT.md#10-réviser-avec-les-questions-du-professeur) · [Guide des notifications et graphiques](NOTIFICATIONS_ET_GRAPHIQUES.md).

**Références consultées.** Le [SQL de library-manager-app](references/library-manager-app/backend/database/init.sql#L48) illustre le contrôle en base, mais utilise un compteur de stock. UCT calcule la disponibilité par copie. Le [modèle Loan](references/library_management_system/models/Loan.js#L37) illustre les liens entre emprunts et lecteurs. Les [composants Chart.js pour React](references/react-chartjs-2/src/typedCharts.ts) et le [planificateur node-cron](references/node-cron/src/node-cron.ts) illustrent l’affichage et les tâches prévues.
