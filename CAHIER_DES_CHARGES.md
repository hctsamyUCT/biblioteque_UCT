# Bibliothèque UCT — Dossier de conception

**Application de gestion de bibliothèque avec statistiques d'emprunt**

| | |
| :--- | :--- |
| **Formation** | BUT 2 Science des Données — IUT d'Aurillac — UCA 2026/2027 |
| **Encadrant** | Ramzi Benali |
| **Équipe** | Deborah CYUZUZO · M'mahawa Doss CAMARA · Olanike Oriane AGBATCHI · Celine YANINA · Samy HOUCHAT |
| **Version du document** | 2.1 — conservation des dossiers et remise en état des exemplaires |
| **Statut** | Conception validée, développement non commencé |
| **Contenu** | Fusion et mise à jour de `PTUD.md` (énoncé initial) et `CAHIER_DES_CHARGES_V1.md` (version 1.0) |

> Ce document est **la seule référence du projet**. Toute fonctionnalité développée doit porter un identifiant présent ici (`F-CIR-02`, `RM-09`, `NF-SEC-03`…). Si une fonctionnalité n'a pas d'identifiant, elle n'entre pas dans la version en cours.

---

## Sommaire

**Partie I — Comprendre le projet**
1. [Le projet en une page](#1-le-projet-en-une-page)
2. [Périmètre : ce qui est dans la v1, ce qui n'y est pas](#2-périmètre--ce-qui-est-dans-la-v1-ce-qui-ny-est-pas)
3. [Analyse critique de l'énoncé initial](#3-analyse-critique-de-lénoncé-initial)
4. [Les acteurs et ce qu'ils peuvent faire](#4-les-acteurs-et-ce-quils-peuvent-faire)

**Partie II — Comment fonctionne le site**
5. [Les cinq objets du système](#5-les-cinq-objets-du-système)
6. [Le cycle de vie des objets](#6-le-cycle-de-vie-des-objets)
7. [Les fonctionnalités, module par module](#7-les-fonctionnalités-module-par-module)
8. [Les 19 règles métier](#8-les-19-règles-métier)
9. [Les parcours de référence](#9-les-parcours-de-référence)
10. [Les fonctionnalités différenciantes](#10-les-fonctionnalités-différenciantes)

**Partie III — Les données**
11. [Comment la donnée circule](#11-comment-la-donnée-circule)
12. [Les données à garder pour construire la base](#12-les-données-à-garder-pour-construire-la-base)
13. [Les indicateurs (KPI) et leurs formules](#13-les-indicateurs-kpi-et-leurs-formules)

**Partie IV — Construire**
14. [Architecture technique](#14-architecture-technique)
15. [Qualité et tests](#15-qualité-et-tests)
16. [Besoins non fonctionnels mesurables](#16-besoins-non-fonctionnels-mesurables)
17. [Ce qu'il reste à faire](#17-ce-quil-reste-à-faire)
18. [Risques et parades](#18-risques-et-parades)
19. [Livrables](#19-livrables)
20. [Kit GitHub Copilot](#20-kit-github-copilot)
21. [Glossaire](#21-glossaire)

---

# PARTIE I — COMPRENDRE LE PROJET

## 1. Le projet en une page

### 1.1 Contexte

La bibliothèque universitaire est une structure centrale de l'établissement : elle accompagne les étudiants et les enseignants vers la réussite académique en mettant à disposition un catalogue fiable, une information de disponibilité transparente et un suivi rigoureux des mouvements d'ouvrages. Au-delà des opérations quotidiennes, l'activité de prêt produit une quantité importante de **données d'usage** : bien exploitées, elles permettent de comprendre le comportement des lecteurs, d'anticiper les pics d'affluence et d'adapter l'offre documentaire aux besoins réels.

### 1.2 Le problème

Une gestion manuelle, ou appuyée sur un outil obsolète, produit quatre freins majeurs :

| Frein | Traduction concrète |
| :--- | :--- |
| **Redondance et erreurs de saisie** | La même information est recopiée plusieurs fois ; les incohérences apparaissent et la centralisation se fragilise |
| **Visibilité limitée sur le stock** | Ni l'usager ni le bibliothécaire ne savent en temps réel si un ouvrage est disponible |
| **Suivi complexe des échéances** | Les retards ne sont pas pilotés : pas d'alerte, pas de relance, pas de priorisation |
| **Sous-exploitation des données** | Les historiques de prêt dorment ; impossible d'identifier les tendances de lecture, les titres plébiscités ou les profils les plus actifs |

### 1.3 La solution

Une **application web unique**, utilisable au comptoir sur PC, en rayon sur tablette et par l'étudiant sur smartphone. Elle associe la gestion courante de la bibliothèque à un module décisionnel d'analyse statistique, autour de quatre sous-systèmes :

1. **Un catalogue interactif** — consultation fluide et interrogation de tout le fonds documentaire.
2. **Un module d'adhérents** — administration et suivi individuel des dossiers d'usagers.
3. **Un module de circulation** — enregistrement des emprunts, retours, prolongations et réservations.
4. **Un tableau de bord statistique** — indicateurs clés d'activité pour orienter la politique documentaire.

Six modules d'interface en découlent : Catalogue, Adhérents, Circulation, Réservations, Décisionnel, Administration — plus un portail lecteur.

### 1.4 Ce que le site sait faire, en résumé

| Le bibliothécaire peut… | Le lecteur peut… | L'administrateur peut… |
| :--- | :--- | :--- |
| Enregistrer un prêt ou un retour en scannant deux codes | Chercher un livre sans même se connecter | Gérer les comptes du personnel et les rôles |
| Voir en un écran si un usager peut emprunter | Voir la disponibilité réelle des exemplaires | Modifier les règles de prêt sans redéployer |
| Sortir la liste des retards et relancer en un clic | Réserver un ouvrage et suivre sa position dans la file | Consulter le journal d'audit |
| Ajouter un livre en scannant son ISBN | Prolonger un prêt en deux clics | Exporter les statistiques annuelles |
| Importer le fonds existant depuis un fichier Excel | Voir son historique de lecture et ses échéances | Sauvegarder et restaurer les données |

### 1.5 Les trois décisions qui structurent tout le reste

| Décision | Recommandation | Pourquoi c'est vital |
| :--- | :--- | :--- |
| **Notice ≠ Exemplaire** | Deux entités distinctes dès le premier jour | Impossible sinon de gérer 4 exemplaires des *Misérables* dont 1 à remettre en état. C'est la colonne vertébrale du modèle. |
| **Rien ne se supprime** | Archivage logique (`statut`) partout | Les statistiques historiques doivent rester justes même après retrait d'un livre du fonds. |
| **Toute règle de prêt est un paramètre** | Table `parametre` + écran d'administration | La question « et si on passe le prêt à 21 jours ? » doit être un champ à modifier, pas un redéploiement. |

---

## 2. Périmètre : ce qui est dans la v1, ce qui n'y est pas

### 2.1 Dans la v1

Catalogue (notices + exemplaires), adhérents, prêt/retour/prolongation, réservations avec file d'attente, retards, suspensions automatiques, tableau de bord et graphiques, notifications e-mail et in-app, quatre rôles, import CSV et fiche ISBN automatique, interface responsive installable (PWA).

### 2.2 Hors v1 — documenté et assumé

| Exclusion | Raison |
| :--- | :--- |
| Paiement d'amendes en ligne | Aucun besoin exprimé, complexité bancaire inutile ici |
| Prêt entre bibliothèques (PEB) | Dépend d'un réseau d'établissements, hors du périmètre d'un projet de 8 semaines |
| Application mobile native | La PWA couvre le besoin sans double développement |
| Gestion des périodiques (revues, fascicules) | Modèle documentaire différent : mérite une version dédiée |
| OCR de couverture, vote communautaire | Confort, jamais bloquant |

**Le dire clairement en soutenance vaut mieux que livrer six modules à moitié.** Un périmètre assumé est un signe de maîtrise ; un périmètre flou est un signe d'improvisation.

---

## 3. Analyse critique de l'énoncé initial

Le document `PTUD.md` décrivait correctement le **pourquoi** mais restait insuffisant sur le **comment**. Treize lacunes ont été identifiées et corrigées dans ce dossier.

| # | Lacune de l'énoncé initial | Conséquence si non traitée | Correction apportée |
| :--- | :--- | :--- | :--- |
| 1 | Aucune règle métier chiffrée (durée, quota, prolongations) | Chaque développeur invente sa propre règle | §8 : 19 règles `RM-xx` paramétrables |
| 2 | Les **réservations** n'apparaissent que dans les notifications | Fonction attendue par tout lecteur, absente du modèle | §7.4 : module `F-RES` avec file d'attente |
| 3 | Aucune gestion des **sanctions** en cas de retard | Le bibliothécaire bloque les prêts à la main | `RM-09` + `F-ADH-07` : suspension calculée |
| 4 | Le cycle de vie de l'**exemplaire** n'est pas défini | Impossible de distinguer perdu / à remettre en état / en rayon | §6 : machine à états à 7 statuts |
| 5 | Les besoins non fonctionnels ne sont **pas mesurables** (« réactivité rapide ») | Impossible de valider ou refuser une livraison | §16 : chaque `NF-xx` a une cible chiffrée |
| 6 | Ni **sauvegarde**, ni restauration, ni audit | Perte de données = projet perdu | `NF-DIS-01→03`, `F-ADM-04` |
| 7 | Aucune mention du **RGPD** alors que des données personnelles circulent | Non-conformité, point faible en soutenance | `NF-RGPD-01→05` |
| 8 | Aucune stratégie de **tests** ni de qualité | Régressions en chaîne, dette technique | §15 : pyramide de tests, seuils de couverture |
| 9 | Aucun **import de l'existant** | Le bibliothécaire devrait ressaisir 8 000 notices | `F-INT-01`, `F-INT-02` |
| 10 | Aucune exigence d'**accessibilité** | Interface inutilisable pour une partie des usagers | `NF-ERG-03` : RGAA 4.1 AA |
| 11 | Aucun **parcours utilisateur** décrit | L'interface est inventée au fil de l'eau | §9 : 4 parcours de référence |
| 12 | Ni livrables, ni planning, ni risques | Pilotage impossible | §17, §18, §19 |
| 13 | Le mode **hors ligne** au comptoir n'est pas envisagé | Une coupure réseau bloque tout le service | `F-INN-07` |

---

## 4. Les acteurs et ce qu'ils peuvent faire

### 4.1 Les quatre profils

| Acteur | Description | Ce qu'il voit |
| :--- | :--- | :--- |
| **Invité** | Visiteur non connecté | Catalogue public uniquement |
| **Lecteur** | Étudiant, enseignant ou externe inscrit | Catalogue, ses emprunts, ses réservations, son historique |
| **Bibliothécaire** | Agent de service au comptoir | Toutes les opérations quotidiennes |
| **Administrateur** | Responsable du système | Tout, plus les comptes, les paramètres et l'audit |

Deux nuances ajoutées à l'énoncé : l'**invité** (si le catalogue exige un compte, il ne sert à rien) et le **lecteur externe** (inscrit non étudiant), qui est un *type d'adhérent* et non un rôle.

### 4.2 Matrice de permissions

Légende : ✅ autorisé · 👁 lecture seule · ❌ interdit · 🔒 uniquement sur son propre dossier

| Action | Invité | Lecteur | Bibliothécaire | Admin |
| :--- | :-: | :-: | :-: | :-: |
| Consulter le catalogue | ✅ | ✅ | ✅ | ✅ |
| Voir la disponibilité en temps réel | ✅ | ✅ | ✅ | ✅ |
| Réserver un ouvrage | ❌ | ✅ | ✅ (au nom du lecteur) | ✅ |
| Emprunter / rendre au comptoir | ❌ | ❌ | ✅ | ✅ |
| Prolonger un prêt | ❌ | 🔒 | ✅ | ✅ |
| Voir l'historique d'un autre lecteur | ❌ | ❌ | ✅ | ✅ |
| Créer / modifier un adhérent | ❌ | ❌ | ✅ | ✅ |
| Désactiver un dossier | ❌ | ❌ | ❌ | ✅ |
| Créer / modifier une notice | ❌ | ❌ | ✅ | ✅ |
| Archiver une notice | ❌ | ❌ | ❌ | ✅ |
| Déclarer un exemplaire perdu | ❌ | ❌ | ✅ | ✅ |
| Lever une sanction | ❌ | ❌ | ❌ | ✅ |
| Tableau de bord global | ❌ | ❌ | ✅ | ✅ |
| Exporter des données nominatives | ❌ | ❌ | ❌ | ✅ |
| Paramétrer les règles de prêt | ❌ | ❌ | ❌ | ✅ |
| Gérer les comptes du personnel | ❌ | ❌ | ❌ | ✅ |
| Consulter le journal d'audit | ❌ | ❌ | ❌ | ✅ |

### 4.3 La règle d'or de sécurité

Le contrôle d'accès est appliqué **côté serveur, à chaque requête** (`NF-SEC-02`). Masquer un bouton dans l'interface est un confort d'ergonomie, **jamais** une mesure de sécurité : une requête forgée à la main doit être refusée.

---

# PARTIE II — COMMENT FONCTIONNE LE SITE

## 5. Les cinq objets du système

Tout le site repose sur cinq objets. Les comprendre, c'est comprendre 80 % du projet.

### 5.1 Le vocabulaire

| Objet | Ce que c'est | Exemple |
| :--- | :--- | :--- |
| **Notice** | La description d'une œuvre (le livre en tant que titre) | *Les Misérables*, Victor Hugo, 1862, ISBN 978-2-07-040850-4 |
| **Exemplaire** | L’objet physique posé sur l’étagère, identifié par son code d’exemplaire | EX-0001, EX-0002, EX-0003… |
| **Adhérent** | La personne inscrite, avec son type et son quota | Étudiant n° C-2026-0142 |
| **Prêt** | Le lien temporaire entre un exemplaire et un adhérent, avec une date d'échéance | EX-0002 prêté jusqu'au 24/12 |
| **Réservation** | La demande d'un adhérent sur un ouvrage indisponible, dans une file d'attente | 3ᵉ dans la file |

### 5.2 Le schéma mental à retenir

```
NOTICE  (l'œuvre)                     EXEMPLAIRE (l'objet physique)
────────────────────────              ─────────────────────────────────
Les Misérables, Hugo, 1862      1 ──▶ EX-0001   rayon A3   DISPONIBLE
ISBN 978-2-07-040850-4          1 ──▶ EX-0002   rayon A3   DISPONIBLE (prêt en cours)
genre : Classique               1 ──▶ EX-0003   rayon A3   A_REMETTRE_EN_ETAT
```

### 5.3 Les trois conséquences directes

1. **La disponibilité n'est jamais saisie à la main.** Elle est calculée depuis l'état physique, les prêts ouverts et les réservations affectées (`fn_exemplaire_disponible`). Un compteur modifiable manuellement est un compteur faux.
2. **Un prêt porte sur un exemplaire, jamais sur une notice.** « J'ai emprunté *Les Misérables* » signifie en réalité « j'ai emprunté l'exemplaire EX-0002 ».
3. **Une réservation porte sur une notice.** On ne réserve pas un objet précis mais « le prochain exemplaire de ce titre qui revient ».

---

## 6. Le cycle de vie des objets

Le statut de l'exemplaire décrit son **état physique**. Les états de circulation sont conservés dans `pret` et `reservation`, pas recopiés sur l'exemplaire ; la disponibilité est calculée depuis ces sources.

### 6.1 L'exemplaire

```
État physique : acquisition ──▶ DISPONIBLE
                                ├──▶ A_REMETTRE_EN_ETAT
                                ├──▶ EN_TRANSFERT
                                ├──▶ PERDU
                                └──▶ RETIRE

État de circulation (stocké séparément) :
  prêt ouvert ──▶ indisponible jusqu'au retour
  réservation PRETE ──▶ copie affectée et indisponible pendant 48 h
```

**Invariant fondateur :** un exemplaire ne peut être l'objet que d'**au plus un prêt actif** à un instant donné. Cette règle doit être portée par la base (contrainte d'unicité partielle), pas seulement par le code.
La disponibilité exige le statut physique `DISPONIBLE`, aucun prêt `EN_COURS` et aucune réservation `PRETE` affectée.

### 6.2 Le prêt

| Statut | Signification | Comment on y entre |
| :--- | :--- | :--- |
| `EN_COURS` | Le livre est chez le lecteur, échéance à venir | Création du prêt |
| `EN_RETARD` | Échéance dépassée, non rendu | **Calculé à l'affichage** : `date_echeance < aujourd'hui` |
| `TERMINE` | Rendu | Retour enregistré |
| `PERDU` | Non rendu et déclaré perdu | Décision du bibliothécaire |

> Le passage en retard n'est **pas** un traitement de nuit : c'est une comparaison de dates. Un prêt « devient » en retard tout seul à minuit, sans qu'aucun job n'ait à tourner.

### 6.3 La réservation

`EN_ATTENTE` → `PRETE` (l'exemplaire attend au comptoir, 48 h) → `RETIREE` (transformée en prêt) · `EXPIREE` (non retirée) · `ANNULEE` (par le lecteur).

L'ordre FIFO est calculé par `date_demande`, puis par `id` pour départager les demandes simultanées. La position visible est calculée dans la vue, pas stockée dans chaque réservation.

### 6.4 L'adhérent

`ACTIF` → `SUSPENDU` (retard ou abus, avec date de fin) → `ACTIF` · `INACTIF` (dossier désactivé par l'admin) · `EXPIRE` (date de validité dépassée).

La suspension est **calculée**, pas décidée à la main : 1 jour de suspension par jour de retard, plafonnée à 15 jours (`RM-09`).

---

## 7. Les fonctionnalités, module par module

Chaque module est présenté de la même façon : **à quoi il sert**, **comment ça se passe en pratique**, puis le **tableau des fonctions** avec leur priorité et leur critère d'acceptation.

Priorités : `MUST` (v1 bloquante) · `SHOULD` (v1 si le temps le permet) · `COULD` (v1.1) · `WON'T` (hors périmètre).

### 7.1 Catalogue — `F-CAT`

**À quoi ça sert :** tenir le fonds documentaire à jour et permettre de retrouver un ouvrage en quelques secondes.

**Comment ça se passe :** le bibliothécaire saisit l'ISBN, la fiche se remplit automatiquement (`F-INT-02`), il ajoute le nombre d'exemplaires physiques, chacun reçoit un code d’exemplaire imprimable en code-barres. Côté usager, la recherche accepte les fautes de casse et d'accents : « miserables » trouve « Les Misérables ».

| ID | Fonction | Description | Priorité | Critère d'acceptation |
| :--- | :--- | :--- | :-: | :--- |
| `F-CAT-01` | Créer une notice | Titre, auteur(s), ISBN, éditeur, année, genre(s), langue, résumé, cote, couverture | MUST | La notice est trouvable immédiatement après validation |
| `F-CAT-02` | Valider l'ISBN | Contrôle de la clé ISBN-10/13 ; refus si l'ISBN existe déjà | MUST | Un ISBN invalide est refusé avec un message explicite |
| `F-CAT-03` | Ajouter des exemplaires | 1 notice → N exemplaires, chacun avec un code unique | MUST | La disponibilité se recalcule sans action manuelle |
| `F-CAT-04` | Rechercher | Plein texte sur titre, auteur, ISBN, cote, résumé ; insensible à la casse et aux accents | MUST | « miserables » trouve « Les Misérables » |
| `F-CAT-05` | Filtrer et trier | Genre, langue, disponibilité, année, rayon, popularité | MUST | Trois filtres combinés restent cohérents avec le compteur affiché |
| `F-CAT-06` | Modifier une notice | Mise à jour sans casser les prêts en cours | MUST | Changer un titre ne réécrit pas l'historique des prêts |
| `F-CAT-07` | Archiver une notice | Bloqué si un exemplaire est emprunté ou réservé | MUST | Disparaît du catalogue public, reste dans les statistiques |
| `F-CAT-08` | Gérer les auteurs | Entité auteur distincte, normalisée | SHOULD | Cliquer sur un auteur liste toutes ses œuvres |
| `F-CAT-09` | Suivre l'état d'un exemplaire | Statut, état physique, localisation, date d’acquisition, prix facultatif | MUST | Un exemplaire à remettre en état n'est jamais proposé au prêt |
| `F-CAT-10` | Déclarer perdu ou retiré | Sortie d'inventaire motivée, historique conservé | SHOULD | Le total du fonds diminue, l'historique reste lisible |
| `F-CAT-11` | Historique de la notice | Qui a modifié quoi et quand | COULD | Journal consultable notice par notice |

### 7.2 Adhérents — `F-ADH`

**À quoi ça sert :** centraliser les dossiers et contrôler les droits d'emprunt.

**Comment ça se passe :** à l'inscription, un numéro de carte unique est généré. Le type (étudiant / enseignant / externe) détermine le quota et la durée de prêt. L'écran de dossier répond à une seule question, mais elle est posée vingt fois par jour : **« est-ce que je peux lui prêter ce livre ? »**

| ID | Fonction | Description | Priorité | Critère d'acceptation |
| :--- | :--- | :--- | :-: | :--- |
| `F-ADH-01` | Inscrire un adhérent | Nom, prénom, e-mail, téléphone, type, filière, date de validité | MUST | Numéro de carte unique généré automatiquement |
| `F-ADH-02` | Identifier sans ambiguïté | Recherche par nom, e-mail ou scan de carte | MUST | Deux homonymes restent distinguables |
| `F-ADH-03` | Voir le dossier | Emprunts, retards, réservations, historique, quota restant, suspension | MUST | Un seul écran répond à la question ci-dessus |
| `F-ADH-04` | Modifier un dossier | Coordonnées, type, date de validité | MUST | Le nouveau quota s'applique aux **nouveaux** prêts |
| `F-ADH-05` | Désactiver un dossier | Passage en `INACTIF`, prêts en cours conservés | MUST | Plus d'emprunt ni de réservation, dossier toujours consultable |
| `F-ADH-06` | Renouveler l'adhésion | Prolongation de validité + alertes | SHOULD | Notifications à J-30 et J-7 |
| `F-ADH-07` | Gérer les suspensions | Automatique (retard) ou manuelle (abus), avec motif et dates | MUST | Le comptoir refuse et affiche la date de fin |
| `F-ADH-08` | Conserver le dossier après désactivation | Garder les coordonnées et l’historique pour les besoins autorisés | MUST | La désactivation bloque les nouveaux prêts et réservations sans modifier l’identité |
| `F-ADH-09` | Importer des adhérents | CSV de la scolarité | SHOULD | Rapport : créés / ignorés / rejetés avec motif |
| `F-ADH-10` | Carte imprimable | Carte avec QR code du numéro | COULD | Scanner le QR au comptoir ouvre le dossier |

### 7.3 Circulation — `F-CIR`

**À quoi ça sert :** c'est le cœur du métier. **C'est là que le bibliothécaire passe sa journée.**

**Comment ça se passe (un prêt, cible 10 secondes) :**

1. Scan de la carte de l'étudiant (ou saisie des trois premières lettres du nom).
2. L'écran affiche immédiatement le dossier : quota utilisé (2/3), retards, suspension éventuelle.
3. Scan du code-barres de l'exemplaire.
4. Si tout est bon : prêt créé, échéance affichée en gros, curseur ramené au champ de scan.
5. Si refus : **un** message rouge, précis, qui dit la cause exacte et l'action à faire.

| ID | Fonction | Description | Priorité | Critère d'acceptation |
| :--- | :--- | :--- | :-: | :--- |
| `F-CIR-01` | Enregistrer un prêt | Scan carte + scan exemplaire → prêt et échéance | MUST | Moins de 10 s, réalisable sans souris |
| `F-CIR-02` | Vérifier l'éligibilité | Contrôles bloquants dans un ordre défini | MUST | Chaque refus nomme **la** cause |
| `F-CIR-03` | Calculer l'échéance | Date de prêt + durée du type d'adhérent, jours ouvrés gérés | MUST | Jamais codé en dur : lu dans les paramètres |
| `F-CIR-04` | Enregistrer un retour | Scan exemplaire → prêt clôturé, exemplaire disponible | MUST | Pas de scan de carte : on rend un livre, pas une carte |
| `F-CIR-05` | Prolonger | 1 fois, +7 j, refusée si réservation en attente | MUST | Message explicite en cas de refus |
| `F-CIR-06` | Classifier automatiquement | `EN_COURS`, `EN_RETARD`, `TERMINE` | MUST | Le retard se calcule à l'affichage |
| `F-CIR-07` | Lister les retards | Vue triée par ancienneté, avec contact | MUST | Liste obtenue en un clic |
| `F-CIR-08` | Prêter en lot | Mode « rentrée » : N exemplaires vers N adhérents | SHOULD | Utilisé pour les prêts de masse |
| `F-CIR-09` | Gérer une perte | Exemplaire sorti du fonds, lecteur sanctionné | SHOULD | L'exemplaire perdu ne peut plus être retourné |
| `F-CIR-10` | Prêt inter-bibliothèques | Vers une autre institution | WON'T | Hors périmètre v1 |
| `F-CIR-11` | Ticket de prêt | Reçu avec la date d'échéance | SHOULD | Envoi par e-mail par défaut |

#### Les sept contrôles d'éligibilité — dans cet ordre exact

1. Le dossier existe et est `ACTIF`.
2. L'adhésion n'est pas expirée.
3. Aucune suspension en cours.
4. Quota non atteint.
5. Aucun prêt en retard sur le dossier (paramétrable).
6. L'exemplaire est `DISPONIBLE`.
7. Aucun prêt actif déjà ouvert sur cet exemplaire.

L'ordre n'est pas cosmétique : **il détermine le message affiché**. Un bibliothécaire derrière vingt étudiants a besoin de la cause exacte, pas d'un « refusé ».

### 7.4 Réservations — `F-RES`

**À quoi ça sert :** permettre à un lecteur d'obtenir un ouvrage momentanément indisponible, dans un ordre équitable.

**Comment ça se passe :**

1. Le lecteur réserve depuis la fiche (l'ouvrage est emprunté) → il entre dans la file avec un rang.
2. Un exemplaire revient → le premier de la file reçoit un e-mail et l'ouvrage est mis de côté 48 h.
3. Il vient l'emprunter → la réservation devient un prêt. Sinon, elle expire et passe au suivant.

| ID | Fonction | Description | Priorité |
| :--- | :--- | :--- | :-: |
| `F-RES-01` | Réserver un ouvrage indisponible | File d'attente FIFO par notice | MUST |
| `F-RES-02` | Prévenir le suivant | Réservation suivante en `PRETE`, 48 h de mise à disposition | MUST |
| `F-RES-03` | Expirer automatiquement | Réservation non retirée annulée, passage au suivant | MUST |
| `F-RES-04` | Annuler sa réservation | Par le lecteur ou le bibliothécaire | MUST |
| `F-RES-05` | Afficher la position | « Vous êtes 3ᵉ — date estimée : 12/01 » | SHOULD |
| `F-RES-06` | Estimer la date de retour | D'après l'échéance du prêt en cours le plus proche | COULD |

**Règle `RM-12` :** un ouvrage réservé ne peut pas être prolongé par son emprunteur actuel. Sans cette règle, la file ne se vide jamais.

### 7.5 Notifications — `F-NOT`

**À quoi ça sert :** réduire les retards sans que personne n'ait à téléphoner.

**Comment ça se passe :** un traitement planifié tourne chaque matin, regarde les échéances et les retards, et envoie les messages. Chaque envoi est tracé pour ne jamais doublonner.

| ID | Fonction | Description | Priorité |
| :--- | :--- | :--- | :-: |
| `F-NOT-01` | Alerte avant échéance | J-3 et J-1 (`RM-14`), avec bouton « prolonger » | MUST |
| `F-NOT-02` | Relance après retard | J+1, J+7, J+15 (`RM-15`), avec la suspension encourue | MUST |
| `F-NOT-03` | Ouvrage réservé disponible | Notification immédiate + rappel 12 h avant expiration | MUST |
| `F-NOT-04` | Expiration d'adhésion | J-30 puis J-7 | MUST |
| `F-NOT-05` | Centre de notifications in-app | Cloche, compteur, lu/non lu, 90 jours d'historique | SHOULD |
| `F-NOT-06` | Préférences par canal | E-mail, in-app ; désinscription des rappels non essentiels | MUST |
| `F-NOT-07` | Traçabilité des envois | Destinataire, type, statut, horodatage | MUST |
| `F-NOT-08` | Anti-spam (digest) | Un seul message hebdomadaire au lieu de cinq | SHOULD |
| `F-NOT-09` | Modèles personnalisables | Textes éditables sans toucher au code | COULD |

**Distinction à ne pas rater :** une alerte d'échéance est **transactionnelle** (liée au prêt) ; une recommandation de lecture est **marketing** et exige un consentement (`NF-RGPD-04`).

**`RM-19` :** un même type d'alerte n'est envoyé qu'une fois par prêt et par jour. Sans cette idempotence, un job relancé inonde 200 adhérents.

### 7.6 Portail lecteur — `F-LEC`

**À quoi ça sert :** donner au lecteur l'autonomie qui désengorge le comptoir.

| ID | Fonction | Description | Priorité |
| :--- | :--- | :--- | :-: |
| `F-LEC-01` | Mon dossier | Type, quota utilisé, suspension éventuelle, validité | MUST |
| `F-LEC-02` | Mes emprunts | Échéances en gros, code couleur (vert / orange J-3 / rouge retard), bouton prolonger | MUST |
| `F-LEC-03` | Mes réservations | Position dans la file et date limite de retrait | MUST |
| `F-LEC-04` | Mon historique | Prêts passés, paginés, exportables | MUST |
| `F-LEC-05` | Mes préférences | Canaux et fréquences de notification | MUST |
| `F-LEC-06` | Catalogue ouvert | Recherche sans compte | MUST |
| `F-LEC-07` | Mot de passe oublié | Lien à durée limitée (30 min, usage unique) | MUST |
| `F-LEC-08` | Mon carnet | Historique de lecture et suggestions sur accord du lecteur | SHOULD |
| `F-LEC-09` | Mes favoris | Ajouter ou retirer une notice avec le cœur de sa couverture et retrouver sa liste privée, paginée, du plus récent au plus ancien | SHOULD |

**Parcours du lecteur.** Sur chaque couverture du catalogue, dans les suggestions et sur la fiche du livre, un bouton accessible au clavier indique « Ajouter aux favoris » (♡) ou « Retirer des favoris » (♥). Il expose son état avec `aria-pressed`. Sans session, le clic propose la connexion. Après confirmation du serveur, toutes les vues reflètent le même choix. En cas d’échec, conserver l’état précédent et proposer de réessayer. Une notice archivée reste visible dans la liste avec la mention « Indisponible » et peut en être retirée.

**Droits et effets.** L’API vérifie le rôle `LECTEUR` et retrouve le dossier depuis le compte connecté. Le cœur ne bloque aucun exemplaire, ne modifie aucun quota et ne crée aucune réservation. Le lecteur choisit ensuite de réserver selon les règles de circulation ou d’emprunter au comptoir.

**Suggestions.** Sur accord explicite, croiser les favoris actifs, les titres empruntés et les réservations non annulées. Compter une fois chaque titre connu et proposer d’autres notices actives ayant au moins un exemplaire et un auteur ou un genre en commun. Afficher la raison. Le retrait de l’accord désactive les suggestions et conserve la liste. Le top 10 du mois reste consultable par tous, même sans historique. Aucun courriel ne part automatiquement.

**Frontière de droits :** le lecteur ne modifie pas son type d'adhérent, son quota ni son numéro de carte — il gère ses coordonnées, ses favoris et son choix de personnalisation. Toute autre conception ouvre une fraude au quota.

### 7.7 Statistiques — `F-STA`

**À quoi ça sert :** transformer l'historique de prêt en décisions documentaires.

Le serveur contrôle les droits et la période. PostgreSQL calcule les indicateurs demandés directement à partir des opérations (§11.4).

| ID | Fonction | Description | Priorité |
| :--- | :--- | :--- | :-: |
| `F-STA-01` | KPI de synthèse | Voir les formules au §13 | MUST |
| `F-STA-02` | Top des titres | Classement par période et top 10 du mois civil, toutes copies d’une notice confondues | MUST |
| `F-STA-03` | Segmentation | Croisement type d'adhérent × genre | MUST |
| `F-STA-04` | Séries temporelles | Emprunts par jour / semaine / mois, comparatif N-1 | MUST |
| `F-STA-05` | Filtres temporels | 7 j, 30 j, année civile, année universitaire, personnalisé | MUST |
| `F-STA-06` | Graphiques | Histogrammes, camemberts, courbes (Chart.js), titres et légendes explicites | MUST |
| `F-STA-07` | Export | CSV et PDF pour le rapport annuel | SHOULD |
| `F-STA-08` | Occupation | Taux de rotation par rayon, détection des rayons morts | SHOULD |
| `F-STA-09` | Rapport mensuel automatique | Synthèse envoyée à l'administrateur | COULD |
| `F-STA-10` | Comparaison de périodes | « Ce mois-ci vs le même mois l'an dernier » | COULD |

### 7.8 Administration — `F-ADM`

**À quoi ça sert :** gouverner l'outil sans intervention technique.

| ID | Fonction | Description | Priorité |
| :--- | :--- | :--- | :-: |
| `F-ADM-01` | Comptes du personnel | Création, désactivation et réinitialisation du mot de passe | MUST |
| `F-ADM-02` | Rôles et permissions | Attribution, contrôle serveur systématique | MUST |
| `F-ADM-03` | Paramétrer les règles | Édition des `RM-01` à `RM-19` avec **aperçu de l'impact** | MUST |
| `F-ADM-04` | Journal d'audit | Consultation filtrable, **non modifiable** | MUST |
| `F-ADM-05` | Sauvegarde et export | Export complet à la demande | SHOULD |
| `F-ADM-06` | Page de santé | Version, état de la base, du job d'alertes, de la dernière sauvegarde | SHOULD |
| `F-ADM-07` | Calendrier d'ouverture | Jours fériés et fermetures (utilisés par `RM-13`) | SHOULD |
| `F-ADM-08` | Jeu de démonstration | Réinitialisation avec données réalistes, **développement uniquement** | MUST (dev) |

**Exigence forte :** modifier un paramètre **ne réécrit jamais les prêts en cours**. L'aperçu affiche « S'applique aux nouveaux prêts. 47 prêts en cours conservent leur échéance. »

### 7.9 Import et interopérabilité — `F-INT`

**À quoi ça sert :** décider si le bibliothécaire adopte l'outil ou le rejette. Personne ne ressaisit 8 000 notices.

| ID | Fonction | Description | Priorité |
| :--- | :--- | :--- | :-: |
| `F-INT-01` | Importer le fonds | CSV/Excel avec **mode simulation** avant écriture | SHOULD |
| `F-INT-02` | Fiche ISBN automatique | ISBN saisi → titre, auteur, éditeur, année, couverture | SHOULD |
| `F-INT-03` | Exporter | CSV notices / prêts / retards, encodage compatible Excel FR | SHOULD |
| `F-INT-04` | Importer des adhérents | Fichier de la scolarité | SHOULD |
| `F-INT-05` | API de lecture | Catalogue accessible depuis le site de l'université | COULD |
| `F-INT-06` | MARC / OAI-PMH | Échange avec le SUDOC ou un autre logiciel métier | WON'T |

**Qualité d'import obligatoire :** idempotence (réimporter ne crée pas de doublons), rapport ligne par ligne, import transactionnel (jamais de base à moitié remplie), détection d'encodage UTF-8 / ISO-8859-1 — cause n°1 d'échec des imports réels.

---

## 8. Les 19 règles métier

Toutes ces valeurs vivent dans la table `parametre` et sont modifiables par l'administrateur **sans redéploiement**.

| ID | Règle | Valeur par défaut |
| :--- | :--- | :--- |
| `RM-01` | Durée de prêt — étudiant | **14 jours** |
| `RM-02` | Durée de prêt — enseignant | **30 jours** |
| `RM-03` | Durée de prêt — externe | **14 jours** |
| `RM-04` | Quota d'emprunts simultanés — étudiant | **3** |
| `RM-05` | Quota d'emprunts simultanés — enseignant | **6** |
| `RM-06` | Quota d'emprunts simultanés — externe | **2** |
| `RM-07` | Prolongation | **1 par prêt, +7 jours** |
| `RM-08` | Blocage si prêt en retard | **Oui** |
| `RM-09` | Suspension automatique | **1 jour par jour de retard, plafonnée à 15 jours** |
| `RM-10` | Réservations simultanées par lecteur | **3** |
| `RM-11` | Délai de retrait d'une réservation | **48 heures** |
| `RM-12` | Réservation en attente ⇒ prolongation interdite | **Oui** |
| `RM-13` | Jours ouvrés | Échéance recalculée si elle tombe un jour de fermeture |
| `RM-14` | Alerte avant échéance | **J-3 et J-1** |
| `RM-15` | Relance après retard | **J+1, J+7, J+15** |
| `RM-16` | Validité d'une adhésion étudiante | **1 année universitaire** |
| `RM-17` | Conservation des dossiers et des prêts | La désactivation conserve le dossier et son historique. L’établissement fixe les durées, les accès et le traitement de fin de conservation avant mise en production. |
| `RM-18` | Exemplaire « à remettre en état » | Jamais prêté ni mis de côté pour une réservation tant que la copie est dans cet état |
| `RM-19` | Idempotence des notifications | Un type d'alerte au plus une fois par prêt et par jour |

**Où ces règles vivent :** dans la couche `service` de l'API, jamais dans un contrôleur ni dans un composant React. C'est ce qui les rend testables et modifiables.

---

## 9. Les parcours de référence

Ces quatre parcours servent de base aux tests de bout en bout. Si l'un d'eux casse, la livraison est bloquée.

### 9.1 Un prêt au comptoir — cible : 15 secondes

```mermaid
sequenceDiagram
    participant L as Bibliothécaire
    participant UI as Écran de prêt
    participant API as API
    participant DB as Base

    L->>UI: scan carte adhérent
    UI->>API: GET /adherents/carte/C-2026-0142
    API->>DB: dossier + prêts en cours + sanctions
    DB-->>API: quota 2/3, aucun retard
    API-->>UI: dossier affiché
    L->>UI: scan de l’étiquette, qui renvoie EX-0002
    UI->>API: POST /prets
    API->>API: 7 contrôles d'éligibilité
    API->>DB: INSERT pret (date_echeance = +14 j)
    DB-->>API: OK
    API-->>UI: prêt créé, échéance 24/12
    UI-->>L: échéance affichée en gros, curseur au champ scan
```

### 9.2 Les retards du lundi matin

1. Tableau de bord → carte « 12 prêts en retard ».
2. Clic → liste triée par ancienneté, avec e-mail et téléphone.
3. Sélection multiple → « Envoyer une relance » → e-mail groupé et journalisé.
4. Les compteurs se mettent à jour sans recharger la page.

### 9.3 Un lecteur trouve et réserve

1. Catalogue public, sans connexion.
2. Recherche « hugo miserables » → 1 résultat, 3 exemplaires, 2 disponibles.
3. Fiche : résumé, cote, rayon, disponibilité en temps réel.
4. « Réserver » → connexion → « à retirer sous 48 h à partir du 15/12 ».
5. E-mail de confirmation, puis rappel 12 h avant expiration.

### 9.4 L'administrateur change une règle

1. Admin → Paramètres → « Durée de prêt étudiant : 14 → 21 ».
2. Confirmation : « S'applique aux nouveaux prêts. Les 47 prêts en cours conservent leur échéance. »
3. L'action est inscrite au journal d'audit, avec l'ancienne et la nouvelle valeur.

---

## 10. Les fonctionnalités différenciantes

Réponse à la question « en quoi ce site est meilleur qu'un tableur ou qu'un logiciel de 2005 ? ». Toutes sont réalisables dans le cadre du BUT.

| ID | Fonctionnalité | Ce que ça change | Effort | Priorité |
| :--- | :--- | :--- | :-: | :-: |
| `F-INN-01` | **Guichet Scan & Go** — QR/NFC sur la carte et l'exemplaire ; un prêt = deux scans | File d'attente divisée à la rentrée | Moyen | SHOULD |
| `F-INN-02` | **Borne d'auto-prêt** — le même écran en PWA sur tablette publique | Le bibliothécaire devient conseiller au lieu d'être un lecteur de codes-barres | Moyen | COULD |
| `F-INN-03` | **Sentinelle de rupture** — alerte quand un titre cumule des réservations : « acheter 2 exemplaires » | Le budget d'acquisition devient piloté par la donnée | Faible | SHOULD |
| `F-INN-04` | **Carte du savoir** — graphe de co-emprunts : « les lecteurs de ce livre empruntent aussi… » | Découverte documentaire, valorisation du fonds | Moyen | COULD |
| `F-INN-05` | **Indice de santé du fonds (ISF)** — % de notices jamais empruntées, âge par rayon, liste de désherbage | Fin du « on ne sait pas quoi retirer » | Faible | SHOULD |
| `F-INN-06` | **Où est mon livre ?** — localisation rayon/étagère + plan interactif | Le lecteur trouve seul, moins d'interruptions au comptoir | Moyen | COULD |
| `F-INN-07` | **Mode comptoir hors ligne** — prêts et retours enregistrés localement, synchronisés ensuite | Le service continue pendant une coupure réseau | Élevé | COULD |
| `F-INN-08` | **Heatmap d'affluence** — jours et heures de pointe | Planning du personnel fondé sur des faits | Faible | SHOULD |
| `F-INN-09` | **Assistant « Demande au catalogue »** — question en langage naturel traduite en filtres | Recherche accessible aux non-initiés | Moyen | COULD |
| `F-INN-10` | **Mon carnet** — favoris, emprunts et réservations pour suggérer des titres du même auteur ou genre | Fidélise le lecteur | Faible | SHOULD |
| `F-INN-11` | **Mode Silence** — un seul e-mail hebdomadaire au lieu de cinq | Fin du spam, meilleure délivrabilité | Faible | SHOULD |
| `F-INN-12` | **Détection d'abus** — retards récurrents, pertes répétées | Protège le fonds documentaire | Faible | COULD |

**Ordre de livraison conseillé :** `F-INN-05` et `F-INN-08` (effort faible, effet immédiat en soutenance), puis `F-INN-01`, la plus démonstrative. Le reste en v1.1.

---

# PARTIE III — LES DONNÉES

## 11. Comment la donnée circule

### 11.1 Le principe en une phrase

**Chaque action du bibliothécaire crée une ligne dans une table, et cette ligne ne sera jamais effacée.**

Un prêt écrit une ligne dans `pret`. Un retour remplit deux champs sur cette même ligne (`date_retour`, statut). Un retard n'écrit rien : il se déduit de la date d'échéance. Les statistiques ne sont pas saisies : elles se calculent à partir de ces lignes.

C'est ce qui rend la boucle vertueuse : **plus le bibliothécaire travaille, plus les statistiques deviennent justes**, sans qu'il ait à tenir de tableau à part.

### 11.2 Le flux d'un prêt

| Étape | Qui agit | Ce qui est lu | Ce qui est écrit |
| :--- | :--- | :--- | :--- |
| 1. Scan de la carte | Bibliothécaire | `adherent` par `numero_carte` | — |
| 2. Affichage du dossier | API | `pret` en cours, `sanction`, `parametre` | — |
| 3. Scan de l'exemplaire | Bibliothécaire | `exemplaire` par `code_exemplaire` | — |
| 4. Sept contrôles | API | `parametre` (quota, durée), `sanction`, `pret` | — |
| 5. Création du prêt | API | — | `pret` (1 ligne) + `journal_audit` ; la disponibilité est recalculée depuis le prêt |
| 6. Échéance | API | `parametre` RM-01 | `pret.date_echeance` |

### 11.3 Le flux d'un retour

| Étape | Ce qui est lu | Ce qui est écrit |
| :--- | :--- | :--- |
| 1. Scan de l'exemplaire | `pret` actif sur cet exemplaire | — |
| 2. Clôture | — | `pret.date_retour = aujourd'hui`, statut `TERMINE` ; la disponibilité est recalculée |
| 3. Réservation en attente ? | `reservation` de la notice, triée par `date_demande`, puis `id` | La première passe en `PRETE`, `date_expiration = +48 h`, et reçoit l'`exemplaire_id` |
| 4. Retard constaté ? | `date_echeance` | `sanction` créée (`RM-09`) |
| 5. Notification | — | `notification` + `journal_audit` |

### 11.4 Le flux vers les statistiques

Le responsable choisit une période. Après contrôle du rôle et des dates, l’API appelle `fn_statistiques_periode($1, $2)` avec deux dates incluses et renvoie la série à Chart.js. Aucun total journalier n’est enregistré.

| Mesure | Source et calcul |
|---|---|
| Prêts et cumul | Départs par date et somme progressive depuis le début de la période. Les jours sans mouvement restent visibles. |
| Retours et demandes | Retours terminés par date de retour, demandes par date de création en heure de Paris. Les pertes sont exclues des retours. |
| Retards | Échéance dépassée et prêt encore ouvert à la fin de la journée étudiée. |
| Usagers actifs | Emprunteurs distincts sur les douze mois précédant chaque fin de journée. |
| Situation actuelle et classement | `vue_kpi` donne les compteurs instantanés. `fn_top_notices` classe les titres sur la période. |

### 11.5 Les traitements planifiés

| Traitement | Fréquence | Ce qu'il fait |
| :--- | :--- | :--- |
| Alertes d'échéance | Quotidien, 8 h | Envoie J-3 et J-1 |
| Relances de retard | Quotidien, 8 h | Envoie J+1, J+7, J+15 |
| Expiration des réservations | Toutes les heures | Passe `PRETE` → `EXPIREE` après 48 h |
| Calcul des suspensions | À la clôture d'un prêt en retard | Crée la `sanction` |

### 11.6 Trois règles qui protègent la donnée

1. **On archive, on ne supprime pas** — une notice retirée du fonds garde son historique (`F-CAT-07`).
2. **Le dossier désactivé reste consultable par le personnel autorisé.** L’établissement définit la durée de conservation et le traitement à son terme pour les dossiers, comptes et traces associés (`RM-17`, `NF-RGPD-02`).
3. **On trace tout ce qui est sensible** — le journal d'audit est en ajout seul : ni modification, ni suppression, même par l'administrateur (`F-ADM-04`).

---

## 12. Les données à garder pour construire la base

> **Statut :** cette section est le **dictionnaire de données**. C'est la matière première directe du MCD, du MLD et du script SQL. Aucun code SQL n'est écrit ici.
>
> **Suite :** le MCD formel est dans [`MCD.md`](MCD.md) et sa traduction exécutable dans [`database/schema.sql`](database/schema.sql). En cas d'écart, c'est le §12 qui fait foi pour les besoins, et `MCD.md` §9 qui documente les choix d'implémentation.

### 12.1 Vue d'ensemble du modèle

![MCD Merise de la bibliothèque UCT](MCD_UCT_Merise.svg)

[Image haute définition](MCD_UCT_Merise.png) · [Dossier de soutenance avec MCD et MLD](MCD_MLD_Biblioteque_Favoris.docx) · [Version PDF](MCD_MLD_Biblioteque_Favoris.pdf)

Le **MCD** présente **14 entités et 20 associations**. Les identifiants propres à chaque entité sont soulignés. Les ovales indiquent les associations et chaque cardinalité se lit du côté de l’entité concernée. L’ordre de signature appartient à l’association **Signer**.

Le **MLD** répartit les **17 tables** en trois familles. Les trois tables de liaison traduisent les associations Signer, Classer et Aimer.

| Famille | Tables | Rôle |
| :--- | :--- | :--- |
| **Référentiel documentaire** | `notice`, `auteur`, `notice_auteur`, `genre`, `notice_genre`, `exemplaire` | Ce que possède la bibliothèque |
| **Usagers et circulation** | `utilisateur`, `adherent`, `favori`, `pret`, `reservation`, `sanction`, `notification` | Ce qui se passe au quotidien |
| **Pilotage et technique** | `parametre`, `journal_audit`, `jour_fermeture`, `suggestion_acquisition` | Ce qui fait fonctionner et décider |

### 12.2 Dictionnaire détaillé — les 8 tables essentielles

#### `adherent` — le dossier d'emprunt

| Champ | Type | Contrainte | Rôle |
| :--- | :--- | :--- | :--- |
| `id` | `uuid` | clé primaire | Identifiant technique |
| `numero_carte` | `varchar(20)` | unique, non nul | Identifiant lisible et scannable (QR) |
| `nom`, `prenom` | `varchar(80)` | non nuls | Identification |
| `type` | `enum` | `ETUDIANT` / `ENSEIGNANT` / `EXTERNE` | Détermine quota et durée (`RM-01→06`) |
| `email` | `varchar(180)` | unique, format validé | Notifications et connexion |
| `telephone` | `varchar(20)` | nullable | Relance téléphonique |
| `filiere` | `varchar(120)` | nullable | Segmentation statistique |
| `date_inscription` | `date` | non nul | Ancienneté |
| `date_validite` | `date` | non nul, > `date_inscription` | Déclenche les alertes d'expiration |
| `statut` | `enum` | `ACTIF` / `SUSPENDU` / `INACTIF` / `EXPIRE` | Droit d'emprunter |
| `utilisateur_id` | `uuid` | clé étrangère, nullable | Compte de connexion associé |
| `personnalisation_le` | `timestamptz` | nullable | Date de l’accord pour les suggestions. Vide par défaut et après révocation. |

#### `notice` — l'œuvre

| Champ | Type | Contrainte | Rôle |
| :--- | :--- | :--- | :--- |
| `id` | `uuid` | clé primaire | — |
| `isbn` | `varchar(17)` | **unique si renseigné**, clé ISBN-10/13 valide | Anti-doublon + fiche automatique |
| `titre` | `varchar(255)` | non nul | Recherche principale |
| `sous_titre` | `varchar(255)` | nullable | Précision bibliographique |
| `editeur` | `varchar(120)` | nullable | Filtre |
| `annee` | `smallint` | `1500 ≤ annee ≤ année+1` | Filtre, statistiques par époque |
| `langue` | `varchar(5)` | code ISO (`fr`, `en`…) | Filtre |
| `resume` | `text` | nullable | Affichage fiche + recherche plein texte |
| `cote` | `varchar(30)` | nullable | Cote de classement du titre |
| `couverture_url` | `varchar(500)` | nullable | Affichage |
| `statut` | `enum` | `ACTIVE` / `ARCHIVE` | Archivage logique (`F-CAT-07`) |
| `cree_le`, `modifie_le` | `timestamptz` | non nuls | Audit |

#### `exemplaire` — l'objet physique

| Champ | Type | Contrainte | Rôle |
| :--- | :--- | :--- | :--- |
| `id` | `uuid` | clé primaire | — |
| `code_exemplaire` | `varchar(30)` | **unique**, non nul | Identifie la copie. Le personnel peut saisir ce code ou scanner son étiquette. |
| `notice_id` | `uuid` | clé étrangère, non nul | Rattachement à l'œuvre |
| `statut` | `enum` | `DISPONIBLE` / `A_REMETTRE_EN_ETAT` / `EN_TRANSFERT` / `PERDU` / `RETIRE` | État physique uniquement ; prêt et réservation sont déduits de leurs tables |
| `etat` | `enum` | `NEUF` / `BON` / `USE` / `DEGRADE` | État physique, pour le désherbage |
| `localisation` | `varchar(60)` | nullable | Rayon / étagère (`F-INN-06`) |
| `date_acquisition` | `date` | nullable | Ancienneté du fonds |
| `prix` | `numeric(8,2)` | nullable, ≥ 0 | Valeur de remplacement en cas de perte |

> **Aucun champ `disponible` ni `nombre_exemplaires` sur `notice`.** La disponibilité se calcule. C'est le point le plus important de tout le modèle.

#### `pret` — le cœur du système

| Champ | Type | Contrainte | Rôle |
| :--- | :--- | :--- | :--- |
| `id` | `uuid` | clé primaire | — |
| `exemplaire_id` | `uuid` | clé étrangère, non nul | Quel objet physique |
| `adherent_id` | `uuid` | clé étrangère, non nul | Quel usager |
| `date_pret` | `date` | non nul, défaut aujourd'hui | Début du prêt |
| `date_echeance` | `date` | non nul, **> `date_pret`** | Déclenche alertes et retards |
| `date_retour` | `date` | nullable, **≥ `date_pret`** | Clôture |
| `nb_prolongations` | `smallint` | `0 ≤ x ≤ 1` (`RM-07`) | Limite les abus |
| `agent_id` | `uuid` | clé étrangère | Qui a enregistré le prêt |
| `statut` | `enum` | `EN_COURS` / `TERMINE` / `PERDU` | `EN_RETARD` n'est **pas** stocké |
| `notes` | `text` | nullable | Commentaire libre |

**À retenir :** le statut `EN_RETARD` est absent de la table, volontairement. Un statut stocké devrait être mis à jour par un traitement, donc il pourrait être faux. Une date comparée à aujourd'hui ne se trompe jamais.

#### `reservation` — la file d'attente

| Champ | Type | Contrainte | Rôle |
| :--- | :--- | :--- | :--- |
| `id` | `uuid` | clé primaire | — |
| `notice_id` | `uuid` | clé étrangère | On réserve un **titre**, pas un exemplaire |
| `adherent_id` | `uuid` | clé étrangère | — |
| `date_demande` | `timestamptz` | non nul | Ordre d'arrivée |
| `statut` | `enum` | `EN_ATTENTE` / `PRETE` / `RETIREE` / `EXPIREE` / `ANNULEE` | Cycle de vie |
| `date_expiration` | `timestamptz` | nullable | 48 h après passage en `PRETE` |
| `exemplaire_id` | `uuid` | clé étrangère, nullable | L'exemplaire mis de côté |

**Contrainte :** une seule réservation active par couple (`notice_id`, `adherent_id`).
La position affichée (`F-RES-05`) est calculée par classement des réservations actives selon `date_demande`, puis `id`. Elle n'est pas persistée : la sortie d'une réservation ne déclenche pas la réécriture des rangs suivants.

#### `parametre` — les règles du jeu

| Champ | Type | Contrainte | Rôle |
| :--- | :--- | :--- | :--- |
| `cle` | `varchar(50)` | **clé primaire** | `duree_pret_etudiant`, `quota_etudiant`… |
| `valeur` | `varchar(100)` | non nul | Stocké en texte, converti typé à la lecture |
| `type` | `enum` | `ENTIER` / `DUREE_JOURS` / `BOOLEEN` / `TEXTE` | Comment interpréter la valeur |
| `description` | `varchar(255)` | non nul | Affiché à l'administrateur |
| `modifie_par` | `uuid` | clé étrangère | Traçabilité |
| `modifie_le` | `timestamptz` | non nul | Traçabilité |

#### `utilisateur` — les comptes

| Champ | Type | Contrainte | Rôle |
| :--- | :--- | :--- | :--- |
| `id` | `uuid` | clé primaire | — |
| `email` | `varchar(180)` | unique, non nul | Identifiant de connexion |
| `mot_de_passe_hash` | `varchar(255)` | non nul | **Argon2id**, jamais en clair |
| `role` | `enum` | `LECTEUR` / `BIBLIOTHECAIRE` / `ADMIN` | RBAC |
| `statut` | `enum` | `ACTIF` / `INACTIF` / `VERROUILLE` | Sécurité |
| `derniere_connexion` | `timestamptz` | nullable | Détection d'anomalies |

#### `journal_audit` — la mémoire du système

| Champ | Type | Contrainte | Rôle |
| :--- | :--- | :--- | :--- |
| `id` | `bigserial` | clé primaire | Ordre chronologique |
| `acteur_id` | `uuid` | clé étrangère | Qui |
| `action` | `varchar(50)` | non nul | `CREATION_PRET`, `ARCHIVAGE_NOTICE`… |
| `entite` | `varchar(50)` | non nul | Table concernée |
| `entite_id` | `uuid` | nullable | Identifiant si disponible, sinon clé ou date dans les valeurs auditées |
| `valeur_avant` | `jsonb` | nullable | État précédent |
| `valeur_apres` | `jsonb` | nullable | Nouvel état |
| `ip` | `inet` | nullable | Origine de la requête |
| `horodatage` | `timestamptz` | non nul | Quand |

**Contrainte forte :** cette table n'accepte que des `INSERT`. Aucune route de l'API ne la modifie, aucune ne la supprime.

### 12.3 Dictionnaire abrégé — les 9 tables secondaires

| Table | Champs principaux | Rôle |
| :--- | :--- | :--- |
| `auteur` | `id`, `nom`, `prenom`, `cree_le` | Auteurs normalisés, un auteur → N notices |
| `notice_auteur` | `notice_id`, `auteur_id`, `ordre` | Association N-N, avec ordre de signature |
| `genre` | `id`, `libelle`, `cree_le` | Liste commune des genres proposés dans les filtres |
| `notice_genre` | `notice_id`, `genre_id` | Une ligne par genre choisi pour une notice |
| `favori` | `adherent_id`, `notice_id`, `ajoute_le`, `retire_le` | Couple unique adhérent–notice. Le retrait date le lien et un nouvel ajout le réactive. |
| `sanction` | `id`, `adherent_id`, `pret_id`, `motif`, `type`, `date_debut`, `date_fin`, `levee_par` | Suspensions, calculées ou manuelles |
| `notification` | `id`, `adherent_id`, `empreinte`, `canal`, `type`, `statut_envoi`, `date_envoi`, `jour_envoi`, `contenu` | Destinataire unique. L’empreinte du prêt distingue les rappels du même jour (`RM-19`). |
| `jour_fermeture` | `jour`, `libelle`, `modifie_par` | Dernier administrateur ayant validé la date, obligatoire (`RM-13`, `F-ADM-07`) |
| `suggestion_acquisition` | `id`, `notice_id`, `motif`, `nb_reservations`, `statut` | File d'achat (`F-INN-03`) |

### 12.4 Les relations et leurs cardinalités

| Relation | Cardinalité | Contrainte notable |
| :--- | :--- | :--- |
| `notice` — `exemplaire` | 1 → 0..N | Une notice sans exemplaire est possible (notice en préparation) |
| `notice` — `auteur` | N ↔ N | Un livre peut avoir plusieurs auteurs |
| `adherent` — `notice` | 0..N ↔ 0..N | Aimer une notice indépendamment des prêts et des réservations (`F-LEC-09`) |
| `adherent` — `pret` | 1 → 0..N | Un adhérent sans prêt est normal |
| `exemplaire` — `pret` | 1 → 0..N *historique* | **Au plus 1 prêt actif à la fois** |
| `adherent` — `reservation` | 1 → 0..N | Max 3 simultanées (`RM-10`) |
| `notice` — `reservation` | 1 → 0..N | Ordre FIFO par `date_demande`, puis `id` |
| `adherent` — `sanction` | 1 → 0..N | Une sanction par prêt pour le motif de retard |
| `utilisateur` — `adherent` | 0..1 ↔ 0..1 | Le personnel n'est pas nécessairement adhérent |
| `adherent` — `notification` | 1 → 0..N | Le seul lien de la notification est son destinataire |
| `utilisateur` — `jour_fermeture` | 1 → 0..N | Une date est validée par un administrateur actif et son changement est audité |
| `exemplaire` — `reservation` | 0..1 → 0..N | Une demande peut attendre sans copie. Une copie peut être attribuée plusieurs fois dans son historique. |
| `pret` — `sanction` | 0..1 → 0..N | Le prêt est obligatoire pour un retard et doit appartenir à l’adhérent sanctionné. |

### 12.5 Les contraintes à porter en base

Ces règles doivent être garanties par la base de données, pas seulement par le code : un script maladroit ou une requête manuelle ne doit pas pouvoir casser le système.

1. **ISBN unique** lorsqu'il est renseigné (index partiel, car toutes les notices anciennes n'ont pas d'ISBN).
2. **Code d’exemplaire unique.**
3. **Pas deux prêts actifs sur le même exemplaire** (unicité partielle sur `exemplaire_id` filtrée sur `statut = 'EN_COURS'`).
4. `date_echeance > date_pret`.
5. `date_retour >= date_pret` lorsqu'elle existe.
6. **Aucune suppression** d'une notice référencée par un prêt ou une réservation.
7. **Suppression logique uniquement** : jamais de `DELETE` sur les entités historiques.
8. **Une seule réservation active** par couple (`notice_id`, `adherent_id`).

9. **Attribution cohérente**. La copie appartient à la notice réservée. Aucune copie ni date limite en attente. Une seule réservation prête par copie, sans prêt ouvert. Seul le bénéficiaire peut retirer la copie attribuée dans le délai.
10. **Sanction cohérente**. Le prêt éventuel et la sanction portent sur le même adhérent.
11. **Notifications**. L’unicité de l’empreinte, du type et du jour de mise en file protège les alertes et relances par prêt.
12. **Calendrier**. Toute modification exige un administrateur actif identifié par le serveur et fait l’objet d’une trace.

Les trois premières sont les plus difficiles à rattraper plus tard : les oublier oblige à nettoyer des données incohérentes à la main.

### 12.6 Les index à prévoir dès le départ

| Index | Justification |
| :--- | :--- |
| `adherent(numero_carte)` | Scan au comptoir, chaque prêt |
| `adherent(nom, prenom)` | Recherche au comptoir |
| `exemplaire(code_exemplaire)` | Chaque prêt et chaque retour |
| `pret(exemplaire_id)` partiel `EN_COURS` | Contrôle d'unicité + disponibilité |
| `pret(adherent_id, statut)` | Dossier adhérent, quota |
| `pret(date_echeance)` partiel `EN_COURS` | Liste des retards, alertes |
| `reservation(notice_id, date_demande, id)` partiel sur `EN_ATTENTE` / `PRETE` | Parcours FIFO sans stocker ni recalculer le rang |
| Recherche plein texte sur `notice(titre, resume)` | `F-CAT-04`, `NF-PERF-01` |

### 12.7 Ce qu'on ne stocke pas — et pourquoi

| Ce qui serait tentant de stocker | Pourquoi c'est une erreur |
| :--- | :--- |
| `notice.nombre_disponible` | Deviendrait faux dès le premier prêt non synchronisé. Se calcule. |
| `pret.statut = 'EN_RETARD'` | Doit être recalculé chaque jour ; une écriture ratée fausse durablement les chiffres. Se calcule. |
| `adherent.nb_emprunts_en_cours` | Même problème, et le quota doit être vérifié en temps réel. Se compte. |
| `exemplaire.statut = 'EMPRUNTE'` ou `'RESERVE'` | Duplique les tables `pret` et `reservation`, avec risque de désynchronisation. Le statut de l'exemplaire reste physique ; la disponibilité est calculée. |
| `reservation.rang` | Dérivable de `date_demande` et `id`. Le calcul évite des mises à jour en cascade à chaque sortie de file. |
| Date de naissance, photo, adresse postale | Non nécessaires au service : contraire à la minimisation RGPD (`NF-RGPD-01`) |
| Mot de passe en clair, même « temporairement » | Une fuite de base devient une fuite de comptes |

---

## 13. Les indicateurs (KPI) et leurs formules

| KPI | Formule | Piège à éviter |
| :--- | :--- | :--- |
| **Notices actives** | `COUNT(notice) WHERE statut = 'ACTIVE'` | Ne pas inclure les archives : le fonds réel diminue, c'est normal |
| **Exemplaires du fonds** | `COUNT(exemplaire) WHERE statut NOT IN ('PERDU','RETIRE')` | Un exemplaire perdu n'est plus un exemplaire |
| **Usagers actifs** | Adhérents avec au moins 1 prêt sur 12 mois | « Actif » ≠ « inscrit » : distinguer sauve un KPI |
| **Volume d'emprunts** | `COUNT(pret)` sur la période | Compter les prêts, pas les retours |
| **Taux d'emprunt mensuel** | `prêts du mois / exemplaires disponibles` | Préciser le dénominateur dans le libellé du graphique |
| **Taux de rotation** | `prêts sur 12 mois / nombre d'exemplaires` | Indicateur d'utilité d'un rayon |
| **Taux d'occupation** | `exemplaires empruntés / exemplaires totaux` (instant T) | Instantané, pas cumulatif |
| **Taux de retard** | `prêts en retard / prêts en cours` | Toujours en pourcentage, jamais en valeur seule |
| **Durée moyenne de conservation** | `AVG(date_retour − date_pret)` sur prêts clôturés | Exclure les prêts en cours, sinon la moyenne est faussée |
| **Indice de santé du fonds** | `% de notices jamais empruntées en 3 ans` | Indicateur de désherbage (`F-INN-05`) |

---

# PARTIE IV — CONSTRUIRE

## 14. Architecture technique

### 14.1 Vue d'ensemble

```mermaid
flowchart LR
    A["Frontend React + Vite<br/>Chart.js · PWA"] -->|HTTPS JSON| B["API REST Node.js<br/>Express + Zod"]
    B -->|SQL| C[("PostgreSQL 16<br/>+ vues materialisees")]
    D["Worker planifie<br/>node-cron"] --> C
    D --> E["Alertes · expirations"]
```

Cohérent avec l'énoncé initial (PostgreSQL, Node.js, React, Chart.js) : **aucune technologie supplémentaire n'est imposée**, ce qui limite le risque projet et la charge d'apprentissage.

### 14.2 Organisation du dépôt (monorepo)

```
bibliotheque/
├─ apps/
│  ├─ api/            # Node.js : routes, services, accès données
│  └─ web/            # React : pages, composants, hooks
├─ packages/
│  └─ shared/         # types TypeScript partagés, schémas Zod, constantes métier
├─ db/
│  ├─ migrations/     # SQL versionné
│  └─ seeds/          # jeu de démonstration réaliste
├─ docs/
│  ├─ adr/            # décisions d'architecture
│  ├─ api/            # OpenAPI
│  └─ guide/          # guide utilisateur
└─ .github/
   └─ copilot-instructions.md
```

### 14.3 Les quatre couches de l'API

```
route  →  controller  →   service   →  repository  →  PostgreSQL
(HTTP)    (validation,    (RÈGLES       (SQL          (données,
           RBAC)           MÉTIER)       paramétré)     contraintes)
```

**Exigence :** toute règle de `RM-xx` vit dans la couche `service`, jamais dans un contrôleur ni dans un composant React. C'est ce qui les rend testables sans base, et donc réellement vérifiables.

---

## 15. Qualité et tests

| Niveau | Cible | Outil | Ce qu'on y teste |
| :--- | :--- | :--- | :--- |
| **Unitaire** | Règles métier (`service`) | Vitest | Éligibilité, calcul d'échéance, sanctions, FIFO |
| **Intégration** | Routes + base réelle | Supertest | RBAC par rôle, contraintes d'unicité, transactions |
| **Bout en bout** | Les 4 parcours du §9 | Playwright | Prêt complet, réservation, retour, changement de règle |
| **Charge** | `NF-PERF-07` | k6 | 50 utilisateurs simultanés |

**Les huit tests qui bloquent une mise en production :**

1. Prêt refusé si quota atteint.
2. Prêt refusé si suspension active.
3. Retour d'un livre réservé → notification au suivant.
4. Prolongation refusée si réservation en attente.
5. Notice non archivable si un exemplaire est emprunté.
6. Un lecteur ne peut pas lire le dossier d'un autre lecteur.
7. Un bibliothécaire ne peut pas gérer les comptes du personnel.
8. Deux prêts simultanés sur le même exemplaire → un seul réussit.

**Couverture exigée :** ≥ 70 % sur la couche métier, ≥ 50 % global (`NF-MNT-06`).

---

## 16. Besoins non fonctionnels mesurables

### 16.1 Sécurité — `NF-SEC`

| ID | Exigence | Cible mesurable |
| :--- | :--- | :--- |
| `NF-SEC-01` | Authentification | Mot de passe haché **Argon2id**, jamais en clair, jamais en log |
| `NF-SEC-02` | Autorisation | RBAC vérifié **à chaque requête serveur**, testé par rôle |
| `NF-SEC-03` | Sessions | JWT court (15 min) + refresh token révocable, déconnexion globale |
| `NF-SEC-04` | Comptes | Verrouillage après 5 échecs |
| `NF-SEC-05` | Failles web | OWASP Top 10 : requêtes paramétrées, CSRF, en-têtes (CSP, HSTS) |
| `NF-SEC-06` | Transport | HTTPS obligatoire, redirection HTTP→HTTPS |
| `NF-SEC-07` | Secrets | Aucun secret dans Git ; `.env` ignoré, `.env.example` documenté |
| `NF-SEC-08` | Limitation de débit | 10 req/min sur `/auth/*`, 100 req/min par utilisateur ailleurs |
| `NF-SEC-09` | Données personnelles en logs | Interdites : nom et e-mail masqués en production |

### 16.2 Ergonomie et accessibilité — `NF-ERG`

| ID | Exigence | Cible mesurable |
| :--- | :--- | :--- |
| `NF-ERG-01` | Responsive | Utilisable de 320 px à 2560 px ; PC, tablette, smartphone testés |
| `NF-ERG-02` | Comptoir clavier-first | Prêt et retour réalisables **sans souris** |
| `NF-ERG-03` | Accessibilité | **RGAA 4.1 AA** : contrastes ≥ 4,5:1, navigation clavier, labels explicites |
| `NF-ERG-04` | Fluidité perçue | Actions fréquentes sans rechargement de page |
| `NF-ERG-05` | Messages d'erreur | Toujours : ce qui s'est passé, pourquoi, quoi faire |
| `NF-ERG-06` | Apprentissage | Un prêt réalisable par un novice **en moins de 2 minutes** |
| `NF-ERG-07` | Internationalisation | Chaînes externalisées (FR par défaut, EN préparé) |
| `NF-ERG-08` | Thème | Clair / sombre, préférence mémorisée |
| `NF-ERG-09` | Confirmation | Toute action irréversible demande une confirmation explicite |

### 16.3 Performance — `NF-PERF`

| ID | Exigence | Cible mesurable |
| :--- | :--- | :--- |
| `NF-PERF-01` | Recherche catalogue | **P95 < 300 ms** sur 100 000 notices |
| `NF-PERF-02` | Tableau de bord | **< 1,5 s** avec 12 mois d'historique |
| `NF-PERF-03` | Transaction de prêt | **< 500 ms** côté API |
| `NF-PERF-04` | Chargement | Lighthouse Performance **≥ 90** |
| `NF-PERF-05` | Pagination | **Aucune** liste non paginée |
| `NF-PERF-06` | Requêtes N+1 | Interdites |
| `NF-PERF-07` | Charge | k6 : 50 utilisateurs simultanés, 0 erreur, P95 < 1 s |

### 16.4 Disponibilité et traçabilité — `NF-DIS`

| ID | Exigence | Cible mesurable |
| :--- | :--- | :--- |
| `NF-DIS-01` | Sauvegarde | Dump quotidien chiffré, **RPO ≤ 24 h** |
| `NF-DIS-02` | Restauration | Procédure documentée et **testée**, **RTO ≤ 4 h** |
| `NF-DIS-03` | Audit | Toute action sensible journalisée, **immuable** |
| `NF-DIS-04` | Observabilité | Logs structurés + `/health` |
| `NF-DIS-05` | Migrations | Versionnées, réversibles, testées en CI |

### 16.5 RGPD — `NF-RGPD`

| ID | Exigence |
| :--- | :--- |
| `NF-RGPD-01` | **Minimisation** : ne collecter que ce qui sert au service |
| `NF-RGPD-02` | **Conservation** : durées documentées par finalité, accès limité au personnel habilité et traitement de fin de conservation défini avant mise en production (`RM-17`). [Principe de conservation limitée, CNIL](https://www.cnil.fr/fr/les-durees-de-conservation-des-donnees) |
| `NF-RGPD-03` | **Accès et rectification** : export des données d'un adhérent par l'admin |
| `NF-RGPD-04` | **Consentement** : accord pour les notifications non transactionnelles et accord distinct, facultatif et révocable, pour les suggestions personnalisées |
| `NF-RGPD-05` | **Registre des traitements** dans la documentation technique |

### 16.6 Maintenabilité — `NF-MNT`

| ID | Exigence | Cible mesurable |
| :--- | :--- | :--- |
| `NF-MNT-01` | Documentation API | OpenAPI 3.1 servi sur `/api/docs` |
| `NF-MNT-02` | Dictionnaire de données | Tables et colonnes commentées en base |
| `NF-MNT-03` | Décisions d'architecture | Fichiers ADR dans `docs/adr/` |
| `NF-MNT-04` | Guide utilisateur | Un parcours illustré par rôle |
| `NF-MNT-05` | Qualité de code | Linter + formateur en CI, zéro avertissement sur le code neuf |
| `NF-MNT-06` | Couverture | ≥ 70 % métier, ≥ 50 % global |
| `NF-MNT-07` | CI/CD | Lint + typecheck + tests + build à chaque push |

---

## 17. Ce qu'il reste à faire

### 17.1 Où en est le projet aujourd'hui

| Étape | État |
| :--- | :--- |
| Cahier des charges et périmètre | ✅ Fait (ce document) |
| Analyse critique de l'énoncé, règles métier | ✅ Fait (§3, §8) |
| Rôles et matrice de permissions | ✅ Fait (§4) |
| Dictionnaire de données (entités, champs, contraintes) | ✅ Fait (§12) |
| MCD formel et MLD | ✅ Fait ([`MCD.md`](MCD.md)) |
| Script de création de la base | ✅ Fait ([`database/schema.sql`](database/schema.sql)) |
| Jeu de données de démonstration | ❌ À faire |
| Développement de l'application | ❌ À faire |
| Documentation utilisateur et technique finale | ❌ À faire |

### 17.2 Les cinq étapes avant la première ligne de code applicatif

À faire **dans cet ordre**, sans exception : chaque étape sert de fondation à la suivante.

1. **Valider ce document** avec l'encadrant, en particulier le §8 (règles de prêt) et le §12 (données).
2. ✅ **MCD formel et MLD** — fait dans `MCD.md` (14 entités, 20 associations, 17 tables).
3. ✅ **Script PostgreSQL** — fait dans `database/schema.sql` : tables, types, clés étrangères, contraintes du §12.5, index du §12.6, déclencheurs, vues et paramètres.
4. **Construire le jeu de démonstration** : `500 notices, `200 adhérents, 2 ans d'historique de prêts. Sans lui, les statistiques resteront vides en soutenance.
5. **Créer `.github/copilot-instructions.md`** (§20.1) avant de générer le moindre fichier de code.

> **Pourquoi cet ordre :** retoucher le modèle de données après le début du développement est la première cause de retard sur ce type de projet. Le MCD coûte deux jours à ce stade, et deux semaines plus tard.

### 17.3 Les huit sprints

| Sprint | Objectif | Livrable démontrable |
| :--- | :--- | :--- |
| **S1** | Socle | MCD validé, schéma SQL, squelette monorepo, CI verte |
| **S2** | Authentification et rôles | Connexion, RBAC, écran de compte |
| **S3** | Catalogue | CRUD notice, exemplaires, recherche, filtres |
| **S4** | Adhérents | Dossiers, quotas, recherche, désactivation |
| **S5** | Circulation | Prêt, retour, prolongation, échéances |
| **S6** | Réservations et notifications | File d'attente, alertes J-3/J-1, relances |
| **S7** | Décisionnel | Tableau de bord, KPI, graphiques, exports |
| **S8** | Finition | Accessibilité, tests de bout en bout, documentation, démonstration |

**Jalon de sécurité :** à la fin de S5, le parcours « prêt → retour » doit fonctionner de bout en bout. Si ce n'est pas le cas, on réduit le périmètre ailleurs — **jamais sur la circulation**.

### 17.4 Priorisation MoSCoW

| Priorité | Contenu |
| :--- | :--- |
| **MUST (v1)** | `F-CAT-01→07,09` · `F-ADH-01→05,07,08` · `F-CIR-01→07` · `F-RES-01→04` · `F-NOT-01→04,06,07` · `F-ADM-01→04` · `F-LEC-01→07` · `F-STA-01→06` · `NF-SEC-01→08` · `NF-PERF-01→05` · `NF-DIS-01,03` · `NF-RGPD-01,02` · `NF-MNT-01,07` |
| **SHOULD (v1 si possible)** | `F-CAT-08,10` · `F-ADH-06,09` · `F-CIR-08,09,11` · `F-RES-05` · `F-NOT-05,08` · `F-ADM-05,06,07` · `F-LEC-08,09` · `F-STA-07,08` · `F-INT-01→04` · `F-INN-01,03,05,08,10,11` |
| **COULD (v1.1)** | `F-CAT-11` · `F-ADH-10` · `F-RES-06` · `F-STA-09,10` · `F-INN-02,04,06,07,09,12` · Exports PDF |
| **WON'T** | `F-CIR-10` (PEB) · paiement d'amendes · application mobile native · périodiques |

---

## 18. Risques et parades

| Risque | Probabilité | Impact | Parade |
| :--- | :--- | :--- | :--- |
| Modèle de données retravaillé trop tard | Moyenne | **Élevé** | Valider le MCD (§12) avant S3, avec l'encadrant |
| Périmètre qui gonfle (les 12 innovations) | **Élevée** | Élevé | MoSCoW appliqué : la v1 se limite au MUST |
| Données de démonstration pauvres → KPI vides en soutenance | Moyenne | Moyen | Jeu de seed de 500 notices et 2 ans d'historique |
| Statistiques lentes | Moyenne | Moyen | Indexer les dates et mesurer les requêtes sur les périodes usuelles |
| Un membre bloqué sur une technologie | Moyenne | Moyen | Binômes par module, revue croisée hebdomadaire |
| Secrets poussés sur GitHub | Faible | **Élevé** | `.gitignore` dès S1, `.env.example`, scan en CI |
| Dépendance à l'IA sans esprit critique | Moyenne | Moyen | Chaque code généré est relu et couvert par un test |
| Tests de bout en bout écrits trop tard | Moyenne | Moyen | Dès S2, un parcours par sprint |

---

## 19. Livrables

| Livrable | Format | Échéance |
| :--- | :--- | :--- |
| Dossier de conception consolidé **(ce document)** | Markdown | S0 |
| MCD + MLD + dictionnaire de données validé | Diagramme + Markdown | S1 |
| Script de création de la base + jeu de démonstration | SQL | S1 |
| Documentation API | OpenAPI 3.1 | S2 → S7 |
| Application fonctionnelle | Dépôt Git | S8 |
| Guide utilisateur (bibliothécaire + lecteur) | Markdown illustré | S8 |
| Documentation technique (dont registre RGPD) | Markdown | S8 |
| Support de soutenance + démonstration | Diaporama | S8 |

---

## 20. Kit GitHub Copilot

L'IA génère du code plausible ; elle ne connaît ni vos règles métier ni votre modèle. Ce fichier sert à les lui donner une fois pour toutes, plutôt qu'à les répéter dans chaque prompt.

### 20.1 `/.github/copilot-instructions.md` — contenu recommandé

```markdown
# Contexte du projet
Application de gestion de bibliothèque universitaire (BUT 2 SD).
Stack : PostgreSQL 16, Node.js 20 (Express), React 18 (Vite), Chart.js.
Architecture : monorepo apps/api + apps/web + packages/shared.

# Conventions
- Identifiants de code en anglais ; libellés utilisateur en français via i18n.
- TypeScript strict, jamais de `any`.
- Validation d'entrée avec Zod côté API ; types partagés dans packages/shared.
- Nommage : tables et colonnes en snake_case, fichiers React en PascalCase,
  fonctions métier en camelCase préfixées par le verbe (canBorrow, computeDueDate).
- Aucune règle métier dans les composants React ni dans les contrôleurs.
- Aucune requête SQL non paramétrée. Aucune donnée personnelle dans les logs.
- Toute liste est paginée. Toute action destructrice demande confirmation.

# Règles métier
Dans CAHIER_DES_CHARGES.md §8 (RM-01 à RM-19) et dans la table `parametre`.
Ne jamais coder une durée de prêt ou un quota en dur : lire le paramètre.

# Style de réponse attendu
- Code complet et exécutable, sans TODO ni placeholders.
- Tests unitaires fournis avec chaque service métier.
- Commentaires en français pour les règles métier non évidentes uniquement.

# Interdits
- Ne pas installer de bibliothèque absente du package.json.
- Ne pas modifier le schéma sans migration versionnée.
- Ne pas désactiver une règle de lint ou un test pour faire passer la CI.
```

### 20.2 Prompts réutilisables

| Objectif | Prompt type |
| :--- | :--- |
| Fonctionnalité | « Implémente `F-RES-03` (expiration des réservations après 48 h) selon `RM-11`. Fournis le service, le job planifié, la migration et les tests : réservation expirée, réservation valide, passage au suivant. » |
| Endpoint | « Crée `POST /api/prets` : validation Zod, RBAC `BIBLIOTHECAIRE`, appel du service `createLoan`, erreurs métier en 409 avec un code explicite. Fournis le test d'intégration du refus par quota. » |
| Écran | « Crée l'écran de prêt au comptoir : champ de scan autofocus, raccourci Entrée, affichage du dossier et du quota, message d'erreur rouge précis, accessible au clavier (RGAA AA). » |
| Revue | « Relis ce fichier et liste uniquement : les règles métier codées en dur, les risques de requêtes N+1, les manques de contrôle d'accès. » |

### 20.3 Definition of Done — à cocher pour chaque ticket

- [ ] Identifiant du cahier des charges respecté (`F-CIR-02`, `RM-09`…)
- [ ] Critère d'acceptation **démontré**, pas seulement affirmé
- [ ] Tests unitaires du service métier présents et verts
- [ ] RBAC vérifié côté serveur
- [ ] Aucune règle métier en dur (paramètre lu en base)
- [ ] Messages d'erreur explicites et en français
- [ ] Responsive vérifié (mobile + desktop)
- [ ] Aucun secret ajouté au dépôt
- [ ] Documentation API à jour
- [ ] Relecture par un autre membre de l'équipe

### 20.4 Les dépôts de référence — et comment s'en servir

Six dépôts publics sont clonés dans `references/` (dossier non versionné, recréé par `scripts/fetch-references.sh`).
L'index détaillé, fichier par fichier, est dans `references/README.md` ; les consignes permanentes données à
l'IA sont dans `AGENTS.md`. Principe : **un dépôt de référence est une inspiration, pas une vérité.**
Le modèle de données de référence reste le §12 ; les règles restent les `RM-01` à `RM-19` du §8.

| Ce qu'on doit produire | Dépôt à consulter | Fichier de départ |
| :--- | :--- | :--- |
| Script PostgreSQL, contraintes, triggers | `lucasfhs/library-manager-app` | `backend/database/init.sql` (798 lignes, 9 fonctions, 8 triggers) |
| API Express, découpage des routes | `demirelfth/library-management-system` | `backend/config`, `backend/controllers`, collection Postman |
| Relations et validations côté serveur | `dawoodmuzammil/library_management_system` | `models/Book.js`, `models/Loan.js`, `models/User.js` |
| Graphiques et KPI du §13 | `reactchartjs/react-chartjs-2` | `src/typedCharts.ts` |
| Interface et tableaux de bord | `shadcn-ui/ui` | `table`, `badge`, `alert-dialog`, `sheet`, `form`, `sonner` |
| Jobs quotidiens du §11.5 | `node-cron/node-cron` | `src/node-cron.ts` |

**Trois pièges à ne pas recopier** depuis ces dépôts, parce qu'ils contredisent nos décisions structurantes :

1. **Le compteur de stock.** `library-manager-app` maintient une colonne `Quantidade_Disponivel`
   décrémentée par trigger. Chez nous la disponibilité se **calcule** (§5), sinon un incident en
   cours d'opération fait dériver le compteur sans que personne ne le voie.
2. **Le livre sans exemplaire.** Ces trois projets confondent l'œuvre et l'objet physique : impossible
   d’y suivre un code propre à chaque copie, une cote ou un exemplaire à remettre en état. Notre §5.1 existe pour ça.
3. **Les règles en dur.** Quotas et durées vivent dans leurs fonctions ou leur code applicatif ;
   chez nous ils sont lus dans la table `parametre` (§12), pour être modifiables sans redéploiement.

---

## 21. Glossaire

| Terme | Définition |
| :--- | :--- |
| **Notice** | Description bibliographique d'une œuvre. Ne correspond pas à un objet physique. |
| **Exemplaire** | L’objet physique en rayon, identifié par un code d’exemplaire unique. |
| **Cote** | Référence de classement (ex. Dewey `843.7`). |
| **Adhérent** | Usager inscrit ayant le droit d'emprunter. |
| **Circulation** | Ensemble des opérations de prêt, retour, prolongation et réservation. |
| **Désherbage** | Retrait du fonds des documents obsolètes ou inutilisés. |
| **Récolement** | Inventaire physique du fonds. |
| **KPI** | Indicateur clé de performance. |
| **RPO / RTO** | Perte de données maximale acceptable / durée maximale d'indisponibilité. |
| **RBAC** | Contrôle d'accès basé sur les rôles. |
| **MoSCoW** | Priorisation Must / Should / Could / Won't. |
| **PWA** | Application web installable, fonctionnant partiellement hors ligne. |
| **MCD / MLD** | Modèle conceptuel de données / modèle logique de données. |
| **ADR** | Architecture Decision Record : note courte justifiant un choix technique. |

---

## Note finale

La valeur de ce projet ne réside pas dans le CRUD. Elle réside dans trois points, et c'est eux qu'il faut mettre en avant en soutenance :

1. La **séparation notice / exemplaire**, qui rend la disponibilité juste par construction.
2. Les **règles métier paramétrables**, qui rendent le logiciel adaptable sans intervention technique.
3. Le **module décisionnel alimenté par un historique fiable**, qui transforme l'activité quotidienne en décisions documentaires.

La prochaine étape consiste à intégrer les fonctions PostgreSQL aux services de l’API et à vérifier les permissions côté serveur.

