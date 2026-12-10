# Cahier des charges — Plateforme de gestion de bibliothèque

**Version : 1.0 (document de référence, avant toute implémentation)**
**Projet :** Application de gestion de bibliothèque avec statistiques d'emprunt
**Formation :** BUT 2 Science des Données — IUT d'Aurillac — UCA 2026/2027
**Équipe :** Deborah CYUZUZO, M'mahawa Doss CAMARA, Olanike Oriane AGBATCHI, Celine YANINA, Samy HOUCHAT
**Encadrant :** Ramzi Benali
**Document source :** `PTUD.md`

---

## 0. Objet et statut de ce document

Ce document **remplace et complète** `PTUD.md`. Il ne contient volontairement **aucun code SQL et aucune migration** : il décrit *ce que le système doit faire*, *pour qui*, *dans quelles limites*, et *comment on prouve que c'est fait*.

La base de données, le MCD formel et le DDL PostgreSQL viendront dans la version 1.1 (`MCD.md` + `schema.sql`), une fois ce document validé. L'annexe A (§19) en donne déjà la matière première : entités, attributs et cardinalités.

**Règle de gouvernance :** toute fonctionnalité développée doit être rattachée à un identifiant de ce document (`F-CAT-03`, `NF-SEC-02`…). Si une fonctionnalité n'a pas d'identifiant, elle n'entre pas dans la version en cours.

### Notation utilisée

| Colonne | Signification |
| :--- | :--- |
| **ID** | Identifiant stable, référencé dans les tickets et les commits |
| **Priorité** | `MUST` (v1 bloquant) · `SHOULD` (v1 si le temps le permet) · `COULD` (v1.1) · `WON'T` (hors périmètre v1, assumé) |
| **Critère d'acceptation** | Ce qui est vérifié pour clore le ticket |

---

## 1. Synthèse exécutive

### 1.1 Le problème réel

Le `PTUD.md` décrit correctement le **pourquoi** (visibilité du stock, suivi des échéances, exploitation des données). Il est en revanche insuffisant sur le **comment** : pas de règles métier chiffrées, pas de gestion des réservations ni des sanctions, pas d'exigences mesurables, pas de stratégie de tests, pas de reprise après sinistre. Une équipe qui démarre le développement avec ce seul document prendra des décisions contradictoires dès la deuxième semaine.

### 1.2 La proposition

Une application web **unique**, utilisable au comptoir sur PC, sur tablette en rayon et sur smartphone par l'étudiant, articulée autour de six modules :

1. **Catalogue** (notices bibliographiques séparées des exemplaires physiques).
2. **Adhérents** (dossiers, quotas, droits, historique).
3. **Circulation** (prêt, retour, prolongation, retard, perte).
4. **Réservations** (file d'attente, retrait sous 48 h).
5. **Décisionnel** (KPI, graphiques, exports).
6. **Administration** (rôles, paramétrage, audit, sauvegardes).

Plus un **portail lecteur** et un socle de **fonctionnalités différenciantes** (§17) qui répondent à la question « en quoi ce site est meilleur qu'un tableur ou qu'un logiciel de 2005 ? ».

### 1.3 Les trois décisions structurantes à trancher maintenant

| Décision | Recommandation | Pourquoi |
| :--- | :--- | :--- |
| **Notice vs Exemplaire** | Deux entités distinctes dès le premier jour | Sans cela, impossible de gérer 4 exemplaires des *Misérables* dont 1 en réparation. C'est la colonne vertébrale du modèle. |
| **Rien ne se supprime** | Archivage logique (`statut = ARCHIVE`) partout | Les statistiques historiques doivent rester valides même après retrait d'un livre du fonds. |
| **Toute règle de prêt est un paramètre** | Table `parametre` + interface d'admin | Un jury demandera « et si le doyen passe le prêt à 21 jours ? » : la réponse doit être un champ, pas un redéploiement. |

### 1.4 Périmètre de la v1 (assumé)

**Dans la v1 :** catalogue, adhérents, prêt/retour, réservations, retards, sanctions automatiques, tableau de bord, notifications e-mail + in-app, 3 rôles, import CSV/ISBN, PWA responsive.

**Hors v1 (documenté et justifié) :** paiement d'amendes en ligne, prêt entre bibliothèques (PEB), application mobile native, OCR de couverture, vote communautaire, gestion des périodiques (revues) avec fascicules.

---

## 2. Analyse critique du `PTUD.md` — ce qui manque et comment c'est corrigé

| # | Lacune identifiée dans `PTUD.md` | Conséquence si non traitée | Correction apportée |
| :--- | :--- | :--- | :--- |
| 1 | Aucune règle métier chiffrée (durée de prêt, quota, nombre de prolongations) | Chaque développeur invente sa règle | §14 : 19 règles `RM-xx` paramétrables et valeurs par défaut |
| 2 | Les **réservations** ne sont mentionnées que dans les notifications | Fonction attendue par tout lecteur, absente du modèle | §11 : module `F-RES` complet avec file d'attente |
| 3 | Aucune gestion des **sanctions / suspension** de compte en cas de retard | Le bibliothécaire bloque les prêts « à la main » | `RM-06` + `F-ADH-05` : suspension automatique calculée |
| 4 | Le cycle de vie de l'**exemplaire** n'est pas défini | Impossible de distinguer perdu / en réparation / en rayon | §15 : machine à états à 7 statuts |
| 5 | Les besoins non fonctionnels ne sont **pas mesurables** (« réactivité rapide ») | Impossible de valider ou de refuser une livraison | §16 : chaque `NF-xx` a une cible chiffrée et un moyen de mesure |
| 6 | Aucune mention de **sauvegarde, restauration, audit** | Perte de données = projet perdu | `NF-DIS-01/02/03`, `F-ADM-04` (journal immuable) |
| 7 | Aucune mention du **RGPD** alors que des données personnelles sont traitées | Non-conformité, point éliminatoire en soutenance | `NF-RGPD-01/02/03` : minimisation, durée de conservation, anonymisation |
| 8 | Aucune stratégie de **tests** ni de qualité de code | Régressions en chaîne, dette technique | §21 : pyramide de tests + seuils de couverture |
| 9 | Aucun **import de l'existant** (fonds déjà sur Excel) | Le bibliothécaire doit ressaisir 8 000 notices | `F-INT-01` import CSV + `F-INT-02` fiche ISBN automatique |
| 10 | Aucun **accessibilité** ni exigence d'ergonomie mesurable | Interface inutilisable pour une partie des usagers | `NF-ERG-03` : RGAA 4.1 niveau AA |
| 11 | Aucun **parcours utilisateur** décrit | L'UI est inventée au fil de l'eau | §18 : 4 parcours de référence bout en bout |
| 12 | Aucun **livrable, planning, risque** | Pilotage impossible | §23, §24, §25 |
| 13 | Le mode d'accès **hors ligne** au comptoir n'est pas envisagé | Une coupure réseau bloque tout le service | `F-INN-07` : mode dégradé PWA |

---

## 3. Acteurs, rôles et matrice de permissions

### 3.1 Acteurs

| Acteur | Description | Volume attendu |
| :--- | :--- | :--- |
| **Invité** | Visiteur non connecté | Consultation catalogue uniquement |
| **Lecteur** | Étudiant ou enseignant inscrit | Emprunts, réservations, son dossier |
| **Bibliothécaire** | Agent de service au comptoir | Opérations quotidiennes complètes |
| **Administrateur** | Responsable du système / conservateur | Tout + comptes, paramètres, audit |
| *(v1.1)* **Agent de rayon** | Magasinier, équipe de récolement | Scan et mise en rayon seulement, vue réduite |

> Le `PTUD.md` prévoit 3 profils. La matrice ci-dessous les formalise et ajoute deux nuances importantes : l'**invité** (le catalogue est public, sinon aucun intérêt) et le **lecteur « externe »** (inscrit non étudiant), qui doit être modélisé comme un type d'adhérent et non comme un rôle.

### 3.2 Matrice de permissions

Légende : ✅ = autorisé · 👁 = lecture seule · ❌ = interdit · 🔒 = uniquement sur son propre dossier

| Action | Invité | Lecteur | Bibliothécaire | Admin |
| :--- | :-: | :-: | :-: | :-: |
| Consulter le catalogue | ✅ | ✅ | ✅ | ✅ |
| Voir la disponibilité en temps réel | ✅ | ✅ | ✅ | ✅ |
| Réserver un exemplaire | ❌ | ✅ | ✅ (au nom du lecteur) | ✅ |
| Emprunter / rendre (comptoir) | ❌ | ❌ | ✅ | ✅ |
| Prolonger son prêt | ❌ | 🔒 | ✅ | ✅ |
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

### 3.3 Règle d'or de sécurité

Le contrôle d'accès est appliqué **côté serveur** pour chaque requête (`NF-SEC-02`). Le masquage d'un bouton dans l'interface est un confort d'ergonomie, **jamais** une mesure de sécurité.

---

## 4. Besoins fonctionnels — Catalogue

### 4.1 Fonctions

| ID | Fonction | Description | Priorité | Critère d'acceptation |
| :--- | :--- | :--- | :-: | :--- |
| `F-CAT-01` | Créer une notice | Saisie titre, auteur(s), ISBN, éditeur, année, genre(s), langue, résumé, cote, couverture | MUST | La notice apparaît dans la recherche immédiatement après validation |
| `F-CAT-02` | Valider l'ISBN | Contrôle de la clé ISBN-10/ISBN-13 ; refus si ISBN déjà présent sur une autre notice | MUST | Un ISBN invalide (`978-2-07-040850-4X`) est refusé avec un message explicite |
| `F-CAT-03` | Ajouter des exemplaires | 1 notice → N exemplaires, chacun avec son code-barres unique | MUST | Le nombre d'exemplaires disponibles se recalcule sans action manuelle |
| `F-CAT-04` | Rechercher | Plein texte sur titre, auteur, ISBN, cote, résumé ; insensible à la casse et aux accents | MUST | « miserables » trouve « Les Misérables » |
| `F-CAT-05` | Filtrer et trier | Par genre, langue, disponibilité, année, rayon, popularité | MUST | Combinaison de 3 filtres cohérente avec le compteur affiché |
| `F-CAT-06` | Modifier une notice | Mise à jour des métadonnées sans casser les prêts en cours | MUST | Modifier le titre d'un livre emprunté ne modifie pas l'historique du prêt |
| `F-CAT-07` | Archiver une notice | Bloqué si un exemplaire est emprunté ou réservé ; sinon passage en `ARCHIVE` | MUST | La notice archivée sort du catalogue public mais reste dans les statistiques |
| `F-CAT-08` | Gérer les auteurs | Entité auteur distincte, normalisation (`Hugo, Victor`), un auteur → N notices | SHOULD | Le clic sur un auteur liste toutes ses œuvres |
| `F-CAT-09` | Suivre l'état d'un exemplaire | Statut, état physique, localisation (rayon/étagère), date d'acquisition, prix | MUST | Un exemplaire en réparation n'est jamais proposé au prêt |
| `F-CAT-10` | Déclarer perdu / retiré | Sortie d'inventaire avec motif, conservation de l'historique | SHOULD | Le total « exemplaires du fonds » diminue, l'historique de prêt reste lisible |
| `F-CAT-11` | Historique de la notice | Qui a modifié quoi et quand | COULD | Journal consultable notice par notice |

### 4.2 Modèle mental imposé (à ne pas négliger)

```
Notice (l'œuvre)                       Exemplaire (l'objet physique)
─────────────────                      ─────────────────────────────
Les Misérables, Hugo, 1862      1 ──▶ EX-0001  rayon A3  DISPONIBLE
  ISBN 978-2-07-040850-4        1 ──▶ EX-0002  rayon A3  EMPRUNTE
  genre : Classique             1 ──▶ EX-0003  rayon A3  EN_REPARATION
```

**Conséquence directe :** la « disponibilité » n'est jamais un champ saisi à la main. C'est toujours un **calcul** : `COUNT(exemplaires où statut = DISPONIBLE)`. Toute implémentation qui stocke un compteur modifiable à la main est refusée.

---

## 5. Besoins fonctionnels — Adhérents

| ID | Fonction | Description | Priorité | Critère d'acceptation |
| :--- | :--- | :--- | :-: | :--- |
| `F-ADH-01` | Inscrire un adhérent | Nom, prénom, e-mail, téléphone, type (`ETUDIANT` / `ENSEIGNANT` / `EXTERNE`), filière/département, date de validité | MUST | Numéro de carte unique généré automatiquement |
| `F-ADH-02` | Identifier sans ambiguïté | Recherche par nom, par e-mail ou scan de la carte | MUST | Deux homonymes restent distinguables (numéro de carte affiché) |
| `F-ADH-03` | Voir le dossier | Emprunts en cours, retards, réservations, historique complet, quota restant, solde de suspension | MUST | Un seul écran répond à « est-ce que je peux lui prêter ce livre ? » |
| `F-ADH-04` | Modifier un dossier | Coordonnées, type, date de validité | MUST | Le changement de type recalcule le quota appliqué aux **nouveaux** prêts |
| `F-ADH-05` | Désactiver un dossier | Passage en `INACTIF`, prêts en cours conservés et clôturables | MUST | Un dossier inactif ne peut plus emprunter ni réserver, mais reste consultable |
| `F-ADH-06` | Renouveler l'adhésion | Prolongation de la date de validité, alerte avant expiration | SHOULD | Notification envoyée J-30 et J-7 avant expiration |
| `F-ADH-07` | Gérer les suspensions | Suspension automatique (retard) ou manuelle (abus), avec motif et dates | MUST | Le comptoir refuse le prêt et affiche la date de fin de suspension |
| `F-ADH-08` | Supprimer = anonymiser | Jamais de suppression physique ; anonymisation après conservation légale | MUST | L'historique statistique survit sous forme anonyme |
| `F-ADH-09` | Import d'adhérents | Fichier CSV de la scolarité (nom, e-mail, filière) | SHOULD | Rapport d'import : lignes créées / ignorées / en erreur avec motif |
| `F-ADH-10` | Carte imprimable | Génération de la carte avec QR code (numéro de carte) | COULD | QR scanné au comptoir ouvre directement le dossier |

---

## 6. Besoins fonctionnels — Circulation (prêt / retour)

C'est le module le plus critique : **c'est là que le bibliothécaire passe sa journée.**

| ID | Fonction | Description | Priorité | Critère d'acceptation |
| :--- | :--- | :--- | :-: | :--- |
| `F-CIR-01` | Enregistrer un prêt | Scan carte + scan exemplaire → prêt créé, échéance calculée | MUST | Opération complète en **moins de 10 secondes**, sans souris |
| `F-CIR-02` | Vérifier l'éligibilité | Contrôles bloquants, dans cet ordre, avec message précis pour chacun | MUST | Chaque refus indique *la* cause (quota, suspension, retard, dossier inactif, exemplaire indisponible) |
| `F-CIR-03` | Calculer l'échéance | Date de retour attendue = date de prêt + durée du type d'adhérent, jours ouvrés gérés | MUST | Cohérent avec les paramètres, jamais codé en dur |
| `F-CIR-04` | Enregistrer un retour | Scan exemplaire → prêt clôturé, exemplaire redevenu disponible | MUST | Sans scan de carte : on rend un livre, pas une carte |
| `F-CIR-05` | Prolonger | 1 prolongation max (+7 j), refusée si réservation en attente ou si déjà prolongé | MUST | Refus explicite : « une réservation est en attente sur ce titre » |
| `F-CIR-06` | Classifier automatiquement | Statuts calculés : `EN_COURS`, `TERMINE`, `EN_RETARD` | MUST | Le passage en retard est calculé à l'affichage, pas par un traitement nocturne |
| `F-CIR-07` | Lister les retards | Vue dédiée, triée par ancienneté, avec contact direct du lecteur | MUST | Le bibliothécaire obtient la liste des retardataires en un clic |
| `F-CIR-08` | Prêter en lot | Mode « rentrée » : N exemplaires vers N adhérents via CSV | SHOULD | Utilisé pour les prêts de masse aux nouveaux étudiants |
| `F-CIR-09` | Gérer une perte | Déclarer perdu → l'exemplaire sort du fonds, le lecteur est facturé/sanctionné | SHOULD | L'exemplaire perdu ne peut plus être retourné, sa trace reste |
| `F-CIR-10` | Prêt inter-bibliothèques | Prêt vers une autre institution du réseau | WON'T (v1.2) | Périmètre assumé, non implémenté en v1 |
| `F-CIR-11` | Ticket de prêt | Impression ou envoi d'un reçu avec la date d'échéance | SHOULD | Économie de papier par défaut, impression à la demande |

### 6.1 Contrôles d'éligibilité (ordre exact)

1. Le dossier existe et est `ACTIF`.
2. L'adhésion n'est pas expirée.
3. Aucune suspension en cours (`date_fin_suspension > aujourd'hui`).
4. Quota non atteint (`prêts_en_cours < quota`).
5. Aucun prêt en retard sur le dossier *(paramétrable : bloquant ou non)*.
6. L'exemplaire est `DISPONIBLE`.
7. Aucun prêt actif déjà ouvert sur ce même exemplaire *(contrainte d'unicité en base)*.

> L'ordre n'est pas cosmétique : il détermine **le message** affiché au comptoir. Un bibliothécaire derrière une file de 20 étudiants a besoin de la cause exacte, pas d'un « refusé ».

---

## 7. Besoins fonctionnels — Notifications (`F-NOT`)

| ID | Fonction | Description | Priorité |
| :--- | :--- | :--- | :-: |
| `F-NOT-01` | Alerte avant échéance | Rappel **J-3 et J-1** (`RM-14`) avec la date exacte et le bouton « prolonger » | MUST |
| `F-NOT-02` | Relance après retard | **J+1, J+7, J+15** (`RM-15`), ton croissant, montant de la suspension affiché | MUST |
| `F-NOT-03` | Ouvrage réservé disponible | Notification immédiate + rappel 12 h avant expiration des 48 h | MUST |
| `F-NOT-04` | Expiration d'adhésion | J-30 puis J-7, avec la procédure de renouvellement | MUST |
| `F-NOT-05` | Centre de notifications in-app | Cloche avec compteur, marquage lu/non lu, historique 90 jours | SHOULD |
| `F-NOT-06` | Préférences par canal et par type | E-mail, in-app ; désinscription possible des rappels non essentiels | MUST |
| `F-NOT-07` | Traçabilité des envois | Chaque envoi est journalisé (destinataire, type, statut, horodatage) | MUST |
| `F-NOT-08` | Anti-spam (digest) | Regroupement en un seul message hebdomadaire (`F-INN-11`) | SHOULD |
| `F-NOT-09` | Modèles personnalisables | L'administrateur édite les textes sans toucher au code | COULD |

**Distinction à ne pas rater :** une notification d'échéance est **transactionnelle** (liée à l'exécution du contrat de prêt) ; une recommandation de lecture est **marketing** et exige un consentement (`NF-RGPD-04`). Les deux ne se traitent pas dans le même circuit.

**Règle `RM-19` :** un même type de notification n'est pas renvoyé deux fois pour le même prêt et le même jour (idempotence de l'envoi). Sans cela, un job relancé inonde 200 adhérents.

---

## 8. Besoins fonctionnels — Administration, paramétrage et audit (`F-ADM`)

| ID | Fonction | Description | Priorité |
| :--- | :--- | :--- | :-: |
| `F-ADM-01` | Gérer les comptes du personnel | Création, désactivation, réinitialisation de mot de passe, MFA | MUST |
| `F-ADM-02` | Gérer les rôles et permissions | Attribution d'un rôle, contrôle serveur systématique (`NF-SEC-02`) | MUST |
| `F-ADM-03` | Paramétrer les règles métier | Édition des `RM-01` à `RM-19`, avec **aperçu de l'impact** avant validation | MUST |
| `F-ADM-04` | Journal d'audit | Consultation filtrable (acteur, entité, date, action), **non modifiable, non supprimable** | MUST |
| `F-ADM-05` | Sauvegarde et export | Export complet des données de l'établissement (CSV/SQL) à la demande | SHOULD |
| `F-ADM-06` | Page de santé | Version, état de la base, du job d'alertes, de la dernière sauvegarde | SHOULD |
| `F-ADM-07` | Calendrier d'ouverture | Jours fériés et fermetures, utilisés par `RM-13` pour recalculer les échéances | SHOULD |
| `F-ADM-08` | Jeu de démonstration | Réinitialisation avec données réalistes, **environnements de développement uniquement** | MUST (dev) |

**Exigence forte sur `F-ADM-03` :** modifier un paramètre **ne réécrit jamais les prêts en cours**. L'aperçu affiche « S'applique aux nouveaux prêts. 47 prêts en cours conservent leur échéance. » C'est cette nuance qui distingue un paramétrage propre d'un bricolage.

---

## 9. Besoins fonctionnels — Portail lecteur (`F-LEC`)

| ID | Fonction | Description | Priorité |
| :--- | :--- | :--- | :-: |
| `F-LEC-01` | Mon dossier | Identité, type d'adhérent, quota utilisé, suspension éventuelle, date de validité | MUST |
| `F-LEC-02` | Mes emprunts | Liste avec échéances en gros, code couleur (vert / orange J-3 / rouge retard), bouton prolonger | MUST |
| `F-LEC-03` | Mes réservations | Position dans la file et date de retrait limite | MUST |
| `F-LEC-04` | Mon historique | Prêts passés, paginés, exportables | MUST |
| `F-LEC-05` | Mes préférences | Canaux et fréquences de notification (`F-NOT-06`) | MUST |
| `F-LEC-06` | Catalogue ouvert | Consultation et recherche **sans compte** | MUST |
| `F-LEC-07` | Mot de passe oublié | Réinitialisation par lien à durée limitée (30 min, usage unique) | MUST |
| `F-LEC-08` | Mon carnet | Timeline et suggestions personnalisées (`F-INN-10`) | SHOULD |

**Frontière de droits :** le lecteur ne modifie pas lui-même son type d'adhérent, son quota ni son numéro de carte. Il peut uniquement mettre à jour ses coordonnées, et la demande de changement de statut passe par le bibliothécaire. Toute autre conception ouvre la porte à une fraude au quota.

---

## 10. Besoins fonctionnels — Import et interopérabilité (`F-INT`)

C'est le module qui décide si le bibliothécaire adopte l'outil ou le rejette : personne ne ressaisit 8 000 notices.

| ID | Fonction | Description | Priorité |
| :--- | :--- | :--- | :-: |
| `F-INT-01` | Importer le fonds existant | Fichier CSV/Excel (titre, auteur, ISBN, exemplaires), avec **mode simulation** avant écriture | SHOULD |
| `F-INT-02` | Fiche ISBN automatique | Saisie de l'ISBN → titre, auteur, éditeur, année, couverture récupérés automatiquement | SHOULD |
| `F-INT-03` | Exporter | CSV des notices, des prêts, des retards (utf-8, séparateur configurable pour Excel FR) | SHOULD |
| `F-INT-04` | Importer des adhérents | Fichier de la scolarité (`F-ADH-09`) | SHOULD |
| `F-INT-05` | API de lecture | Consultation du catalogue par un portail externe (site de l'université) | COULD |
| `F-INT-06` | Formats bibliothéconomiques (MARC / OAI-PMH) | Échange avec le SUDOC ou un autre SIGB | WON'T (v1) |

**Exigences de qualité d'import :**
1. **Idempotence** : réimporter le même fichier ne crée pas de doublons (clé = ISBN ou code-barres).
2. **Rapport obligatoire** : lignes créées, mises à jour, ignorées, rejetées, avec le motif et le numéro de ligne.
3. **Transactionalité** : un import échoué ne laisse jamais la base à moitié remplie.
4. **Encodage** : détection UTF-8 / ISO-8859-1 et gestion des accents, cause n°1 d'échec des imports réels.

---

## 11. Besoins fonctionnels — Réservations *(absent du PTUD, indispensable)*

| ID | Fonction | Description | Priorité |
| :--- | :--- | :--- | :-: |
| `F-RES-01` | Réserver une notice indisponible | File d'attente FIFO par notice | MUST |
| `F-RES-02` | Prévenir le suivant | Document retourné → réservation suivante passe à `PRETE`, mise à disposition 48 h | MUST |
| `F-RES-03` | Expirer automatiquement | Passé 48 h, la réservation est annulée et le document passe au suivant | MUST |
| `F-RES-04` | Annuler sa réservation | Par le lecteur ou par le bibliothécaire | MUST |
| `F-RES-05` | Afficher la position | « Vous êtes 3ᵉ sur la liste — date estimée : 12/01 » | SHOULD |
| `F-RES-06` | Estimer la date de retour | Basée sur la date d'échéance du prêt en cours le plus proche | COULD |

**Règle `RM-12` :** une notice réservée ne peut pas être prolongée par son emprunteur actuel. Sans cette règle, la file d'attente ne se vide jamais et les réservations deviennent une farce.

---

## 12. Besoins fonctionnels — Statistiques et tableau de bord

| ID | Fonction | Description | Priorité |
| :--- | :--- | :--- | :-: |
| `F-STA-01` | KPI de synthèse | Voir §13 pour les formules exactes | MUST |
| `F-STA-02` | Top des titres | Classement des notices les plus empruntés, filtre période | MUST |
| `F-STA-03` | Segmentation par type de lecteur | Croisement `type_adhérent × genre` | MUST |
| `F-STA-04` | Séries temporelles | Emprunts par jour / semaine / mois, avec comparatif N-1 | MUST |
| `F-STA-05` | Filtres temporels | Aujourd'hui, 7 j, 30 j, année civile, année universitaire, personnalisé | MUST |
| `F-STA-06` | Graphiques | Histogrammes, camemberts, courbes (Chart.js), légendes lisibles et titres explicites | MUST |
| `F-STA-07` | Export | CSV et PDF du tableau de bord, pour le rapport annuel | SHOULD |
| `F-STA-08` | Statistiques d'occupation | Taux de rotation par rayon, détection des rayons « morts » | SHOULD |
| `F-STA-09` | Rapport automatique mensuel | Synthèse envoyée à l'administrateur le 1er du mois | COULD |
| `F-STA-10` | Comparaison de périodes | « Ce mois-ci vs le même mois l'an dernier » | COULD |

### 12.1 Décision de conception sur les statistiques

Les indicateurs ne sont **pas** recalculés à chaque affichage sur la totalité de la table `pret`. Deux mécanismes complémentaires :

1. **Vues matérialisées** rafraîchies après chaque opération de circulation (ou toutes les N minutes).
2. **Table d'agrégats journaliers** (`stat_jour`) alimentée par un job planifié, ce qui rend les graphiques instantanés même avec 100 000 prêts.

> Aucune donnée statistique n'est jamais supprimée : c'est l'archivage (`F-CAT-07`) qui protège la fiabilité des séries historiques.

---

## 13. KPI — définitions et formules

| KPI | Formule | Piège à éviter |
| :--- | :--- | :--- |
| **Nombre de notices actives** | `COUNT(notice) WHERE statut = 'ACTIVE'` | Ne pas inclure les archives : le fonds réel diminue, c'est normal |
| **Nombre d'exemplaires** | `COUNT(exemplaire) WHERE statut NOT IN ('PERDU','RETIRE')` | Un exemplaire perdu n'est plus un exemplaire |
| **Usagers actifs** | Adhérents avec ≥ 1 prêt sur les 12 derniers mois | « Actif » ≠ « inscrit » : le distinguer sauve un KPI |
| **Volume d'emprunts** | `COUNT(pret)` sur la période | Compter les prêts, pas les retours |
| **Taux d'emprunt mensuel** | `prêts du mois / exemplaires disponibles` | Toujours préciser le dénominateur dans le libellé du graphique |
| **Taux de rotation** | `prêts sur 12 mois / nombre d'exemplaires` | C'est l'indicateur d'utilité d'un rayon |
| **Taux d'occupation** | `exemplaires empruntés / exemplaires totaux` (à l'instant T) | Instantané, pas cumulatif |
| **Taux de retard** | `prêts en retard / prêts en cours` | À afficher en pourcentage, jamais en valeur absolue seule |
| **Durée moyenne de conservation** | `AVG(date_retour − date_pret)` sur les prêts clôturés | Exclure les prêts en cours, sinon moyenne faussée |
| **Indice de santé du fonds** | `% de notices jamais empruntées en 3 ans` | Indicateur de désherbage — voir `F-INN-05` |

---

## 14. Règles métier paramétrables (`RM-xx`)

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
| `RM-09` | Suspension automatique | **1 jour de suspension par jour de retard, plafonnée à 15 jours** |
| `RM-10` | Réservations simultanées par lecteur | **3** |
| `RM-11` | Délai de retrait d'une réservation | **48 heures** |
| `RM-12` | Réservation en attente ⇒ prolongation interdite | **Oui** |
| `RM-13` | Jours ouvrés | Échéance recalculée si elle tombe un jour de fermeture |
| `RM-14` | Alerte avant échéance | **J-3 et J-1** |
| `RM-15` | Relance après retard | **J+1, J+7, J+15** |
| `RM-16` | Validité d'une adhésion étudiante | **1 année universitaire** |
| `RM-17` | Conservation des données de prêt | **3 ans** puis anonymisation |
| `RM-18` | Exemplaire « en réparation » | Jamais proposé au prêt, jamais réservable |
| `RM-19` | Idempotence des notifications | Un type d'alerte envoyé au plus une fois par prêt et par jour |

---

## 15. Machine à états — l'exemplaire

```
                 ┌──────────────┐
   acquisition   │  DISPONIBLE  │◀──────────── retour validé
        ────────▶│              │────────────┐
                 └──────┬───────┘            │
                        │ prêt               │
                        ▼                    │
                 ┌──────────────┐            │
                 │   EMPRUNTE   │────────────┘
                 └──────┬───────┘
                        │ réservation honorée
                        ▼
                 ┌──────────────┐
                 │    RESERVE   │  (mis de côté au comptoir, 48 h)
                 └──────┬───────┘
                        │ non retiré
                        ▼  (retour automatique en DISPONIBLE)

   Transverses : EN_REPARATION · EN_TRANSFERT · PERDU · RETIRE
```

**Invariant à faire respecter par la base, pas seulement par le code :**
`un exemplaire ne peut être l'objet que d'AU PLUS UN prêt actif à un instant donné`. C'est une contrainte d'unicité partielle, pas une vérification applicative.

---

## 16. Besoins non fonctionnels

### 16.1 Sécurité (`NF-SEC`)

| ID | Exigence | Cible mesurable |
| :--- | :--- | :--- |
| `NF-SEC-01` | Authentification | Mot de passe haché **Argon2id** (ou bcrypt ≥ 12), jamais en clair, jamais en log |
| `NF-SEC-02` | Autorisation | RBAC vérifié **à chaque requête serveur**, testé par des tests d'intégration par rôle |
| `NF-SEC-03` | Sessions | JWT d'accès court (15 min) + refresh token révocable ; déconnexion sur tous les appareils |
| `NF-SEC-04` | Protection des comptes | Verrouillage temporaire après 5 échecs, MFA **obligatoire pour les comptes Admin** |
| `NF-SEC-05` | Failles web | Conforme OWASP Top 10 : requêtes paramétrées, échappement, CSRF, en-têtes de sécurité (CSP, HSTS) |
| `NF-SEC-06` | Transport | HTTPS obligatoire, redirection HTTP→HTTPS |
| `NF-SEC-07` | Secrets | Aucun secret dans le dépôt Git ; `.env` ignoré, `.env.example` documenté |
| `NF-SEC-08` | Rate limiting | 10 req/min sur `/auth/*`, 100 req/min par utilisateur ailleurs |
| `NF-SEC-09` | Données personnelles dans les logs | Interdit : e-mail et nom sont masqués en production |

### 16.2 Ergonomie et utilisabilité (`NF-ERG`)

| ID | Exigence | Cible mesurable |
| :--- | :--- | :--- |
| `NF-ERG-01` | Responsive | Utilisable de 320 px à 2560 px ; PC, tablette et smartphone testés |
| `NF-ERG-02` | Comptoir clavier-first | Toute opération de prêt/retour réalisable **sans souris** (scan + Tab + Entrée) |
| `NF-ERG-03` | Accessibilité | **RGAA 4.1 niveau AA** : contrastes ≥ 4,5:1, navigation clavier, labels explicites, alternatives textuelles |
| `NF-ERG-04` | Performance perçue | Actions fréquentes (recherche, prêt) sans rechargement de page |
| `NF-ERG-05` | Messages d'erreur | Toujours : ce qui s'est passé, pourquoi, quoi faire ensuite |
| `NF-ERG-06` | Apprentissage | Un nouveau bibliothécaire réalise un prêt **sans formation**, en < 2 minutes |
| `NF-ERG-07` | Internationalisation | Chaînes externalisées (FR par défaut, EN préparé) |
| `NF-ERG-08` | Thème | Mode clair / sombre, préférence mémorisée |
| `NF-ERG-09` | Confirmation destructrice | Toute action irréversible demande une confirmation explicite |

### 16.3 Performance (`NF-PERF`)

| ID | Exigence | Cible mesurable |
| :--- | :--- | :--- |
| `NF-PERF-01` | Recherche catalogue | **P95 < 300 ms** sur 100 000 notices |
| `NF-PERF-02` | Affichage tableau de bord | **< 1,5 s** avec 12 mois d'historique |
| `NF-PERF-03` | Transaction de prêt | **< 500 ms** côté API |
| `NF-PERF-04` | Chargement initial | Lighthouse Performance **≥ 90** en production |
| `NF-PERF-05` | Pagination | **Aucune** liste non paginée dans l'application |
| `NF-PERF-06` | Requêtes N+1 | Interdites ; détectées en revue de code et en test |
| `NF-PERF-07` | Charge | Test k6 : 50 utilisateurs simultanés, 0 erreur, P95 < 1 s |

### 16.4 Disponibilité, sauvegarde, traçabilité (`NF-DIS`)

| ID | Exigence | Cible mesurable |
| :--- | :--- | :--- |
| `NF-DIS-01` | Sauvegarde | Dump PostgreSQL quotidien chiffré, **RPO ≤ 24 h** |
| `NF-DIS-02` | Restauration | Procédure documentée et **testée** ; **RTO ≤ 4 h** |
| `NF-DIS-03` | Journal d'audit | Toute action sensible journalisée (acteur, action, entité, avant/après, IP, horodatage), **immuable** |
| `NF-DIS-04` | Observabilité | Logs structurés + endpoint de santé `/health` |
| `NF-DIS-05` | Migrations | Versionnées, réversibles, testées en CI |

### 16.5 RGPD et éthique (`NF-RGPD`)

| ID | Exigence |
| :--- | :--- |
| `NF-RGPD-01` | **Minimisation** : ne collecter que ce qui sert au service (pas de date de naissance si inutile, pas de photo) |
| `NF-RGPD-02` | **Durée de conservation** : prêts conservés 3 ans, puis anonymisation automatique (`RM-17`) |
| `NF-RGPD-03` | **Droit d'accès et de rectification** : export des données d'un adhérent en un clic par l'admin |
| `NF-RGPD-04` | **Consentement** : opt-in explicite pour les notifications e-mail non transactionnelles |
| `NF-RGPD-05` | **Registre des traitements** : section dédiée dans la documentation technique |

### 16.6 Maintenabilité et documentation (`NF-MNT`)

| ID | Exigence | Cible mesurable |
| :--- | :--- | :--- |
| `NF-MNT-01` | Documentation API | OpenAPI 3.1 généré et servi sur `/api/docs` |
| `NF-MNT-02` | Dictionnaire de données | Chaque table et colonne commentée dans la base (`COMMENT ON`) |
| `NF-MNT-03` | Décisions d'architecture | Fichiers ADR (`docs/adr/NNN-titre.md`) pour chaque choix structurant |
| `NF-MNT-04` | Guide utilisateur | Captures d'écran, un parcours par rôle |
| `NF-MNT-05` | Qualité de code | Linter + formateur imposés en CI, zéro avertissement toléré sur le code neuf |
| `NF-MNT-06` | Couverture de tests | **≥ 70 %** sur la couche métier (règles de prêt), **≥ 50 %** global |
| `NF-MNT-07` | CI/CD | À chaque push : lint, typecheck, tests, build. Une branche rouge ne se fusionne pas |

---

## 17. Fonctionnalités différenciantes (`F-INN`) — ce qui rend ce site unique

Chaque proposition est **réalisable dans le cadre du BUT**, avec un impact observable et une justification d'usage. Elles sont classées par rapport impact / effort.

| ID | Fonctionnalité | Ce que ça change concrètement | Effort | Priorité |
| :--- | :--- | :--- | :-: | :-: |
| `F-INN-01` | **Guichet Scan & Go** — QR/NFC sur la carte et sur l'exemplaire ; le prêt se crée en scannant deux codes | File d'attente divisée par 3 à la rentrée | Moyen | SHOULD |
| `F-INN-02` | **Borne d'auto-prêt** — le même écran en mode PWA sur une tablette publique, en libre-service | Le bibliothécaire est libéré des gestes répétitifs, il devient conseiller | Moyen | COULD |
| `F-INN-03` | **Sentinelle de rupture** — alerte quand un titre cumule N réservations ou une rotation anormale : « pensez à acheter 2 exemplaires » | Le budget d'acquisition devient piloté par la donnée | Faible | SHOULD |
| `F-INN-04` | **Carte du savoir** — graphe de co-emprunts : « les lecteurs de ce livre empruntent aussi… » | Découverte documentaire, valorisation du fonds | Moyen | COULD |
| `F-INN-05` | **Indice de santé du fonds (ISF)** — % de notices jamais empruntées, âge moyen par rayon, liste de désherbage | Fin du « on ne sait pas quoi retirer des rayons » | Faible | SHOULD |
| `F-INN-06` | **Où est mon livre ?** — localisation précise (rayon/étagère) + plan interactif de la bibliothèque | Le lecteur trouve seul, le personnel est moins interrompu | Moyen | COULD |
| `F-INN-07` | **Mode comptoir hors ligne** — PWA : prêt/retour enregistrés localement, synchronisés au retour du réseau | Le service continue pendant une coupure | Élevé | COULD |
| `F-INN-08` | **Heatmap d'affluence** — jours et heures de pointe des transactions | Planning du personnel basé sur des faits, pas sur des impressions | Faible | SHOULD |
| `F-INN-09` | **Assistant « Demande au catalogue »** — question en langage naturel traduite en filtres (« un roman court de SF des années 70 ») | Recherche accessible aux non-initiés | Moyen | COULD |
| `F-INN-10` | **Mon carnet** — timeline personnelle du lecteur : ce qu'il a lu, ses genres favoris, ses suggestions | Fidélise et donne envie de revenir | Faible | SHOULD |
| `F-INN-11` | **Mode Silence** — regroupement des alertes : un seul e-mail hebdomadaire au lieu de cinq | Fin du spam, meilleure délivrabilité | Faible | SHOULD |
| `F-INN-12` | **Détection d'abus** — repérage des comptes en retard récurrent ou des exemplaires perdus à répétition | Sécurise le fonds documentaire | Faible | COULD |

> **Conseil de cadrage :** livrer d'abord `F-INN-05` et `F-INN-08` (effort faible, effet immédiat en soutenance), puis `F-INN-01` qui est la plus démonstrative. Les autres sont des options v1.1.

---

## 18. Parcours utilisateurs de référence

### 18.1 Parcours bibliothécaire — un prêt au comptoir (cible : 15 s)

1. L'étudiant présente sa carte → scan (ou saisie des 3 premières lettres du nom).
2. L'écran affiche **immédiatement** : photo du dossier, quota restant (2/3), retards, suspensions.
3. Scan de l'exemplaire → si éligible, le prêt est créé, l'échéance s'affiche en gros.
4. Si refus → message rouge unique et précis : « Quota atteint (3/3) — rendre un ouvrage pour continuer ».
5. Le ticket est envoyé par e-mail (option), le curseur revient au champ de scan.

**Critère :** le bibliothécaire n'a jamais besoin d'ouvrir un autre écran.

### 18.2 Parcours bibliothécaire — les retards du lundi matin

1. Tableau de bord → carte « 12 prêts en retard ».
2. Clic → liste triée par ancienneté, avec e-mail et téléphone.
3. Sélection multiple → « Envoyer une relance » → e-mail groupé, journalisé.
4. Les compteurs se mettent à jour sans recharger.

### 18.3 Parcours lecteur — trouver et réserver

1. Catalogue public, sans connexion.
2. Recherche « hugo miserables » → 1 résultat, 3 exemplaires, 2 disponibles.
3. Clic → fiche : résumé, cote, rayon, disponibilité en temps réel.
4. « Réserver » → connexion → confirmation « à retirer sous 48 h à partir du 15/12 ».
5. E-mail de confirmation + rappel 12 h avant expiration.

### 18.4 Parcours administrateur — changer une règle de prêt

1. Admin → Paramètres → « Durée de prêt étudiant : 14 → 21 ».
2. Confirmation : « S'applique aux nouveaux prêts. Les 47 prêts en cours conservent leur échéance. » *(règle `RM-xx`)*
3. L'action est inscrite au journal d'audit avec l'ancienne et la nouvelle valeur.

---

## 19. Annexe A — Ébauche du modèle conceptuel (sans SQL)

> **Statut :** matière première pour le MCD formel de la v1.1. Aucun DDL n'est produit ici, conformément à la demande.

### 19.1 Entités et attributs principaux

| Entité | Rôle | Attributs clés |
| :--- | :--- | :--- |
| `utilisateur` | Compte de connexion | email *(unique)*, mot_de_passe_hash, role, statut, mfa_actif, derniere_connexion |
| `adherent` | Dossier d'emprunt | numero_carte *(unique)*, nom, prenom, type, email, telephone, filiere, date_inscription, date_validite, statut, utilisateur_id |
| `notice` | L'œuvre bibliographique | isbn *(unique si renseigné)*, titre, sous_titre, editeur, annee, langue, resume, cote, couverture_url, statut *(ACTIVE/ARCHIVE)* |
| `auteur` | Auteur normalisé | nom, prenom, nationalite |
| `notice_auteur` | Association N-N | notice_id, auteur_id, ordre |
| `genre` + `notice_genre` | Genre(s) d'une notice | libelle, code_dewey |
| `exemplaire` | L'objet physique | code_barre *(unique)*, notice_id, statut, etat, localisation, date_acquisition, prix |
| `pret` | Un cycle de prêt | exemplaire_id, adherent_id, date_pret, date_echeance, date_retour, nb_prolongations, agent_id |
| `reservation` | File d'attente | notice_id, adherent_id, date_demande, rang, date_expiration, statut |
| `sanction` | Suspension | adherent_id, motif, type, date_debut, date_fin, levee_par |
| `notification` | Trace d'envoi | destinataire_id, canal, type, statut_envoi, date_envoi, contenu |
| `parametre` | Réglages métier | cle *(unique)*, valeur, type, description, modifie_par, modifie_le |
| `journal_audit` | Traçabilité | acteur_id, action, entite, entite_id, valeur_avant, valeur_apres, ip, horodatage |
| `stat_jour` | Agrégats décisionnels | date, nb_prets, nb_retours, nb_retards, nb_adherents_actifs |
| `suggestion_acquisition` | File d'achat (`F-INN-03`) | notice_id, motif, nb_reservations, statut |

### 19.2 Relations et cardinalités

| Relation | Cardinalité | Contrainte notable |
| :--- | :--- | :--- |
| `notice` — `exemplaire` | 1..N | Une notice sans exemplaire est possible (notice en préparation) |
| `notice` — `auteur` | N-N | Un livre peut avoir plusieurs auteurs |
| `adherent` — `pret` | 1..N | Un adhérent sans prêt est normal |
| `exemplaire` — `pret` | 1..N *historique* | **Au plus 1 prêt actif à la fois** (unicité partielle) |
| `adherent` — `reservation` | 1..N | Max 3 simultanées (`RM-10`) |
| `notice` — `reservation` | 1..N | Ordre FIFO garanti par `rang` |
| `adherent` — `sanction` | 1..N | Une seule sanction active à la fois |
| `pret` — `notification` | 1..N | Alerte J-3, J-1, relances |
| `utilisateur` — `adherent` | 1..1 (ou 0..1) | Le personnel n'est pas nécessairement adhérent |

### 19.3 Contraintes d'intégrité à porter en base (pas seulement en code)

1. ISBN unique lorsqu'il est renseigné (index partiel).
2. Code-barres d'exemplaire unique.
3. Pas deux prêts actifs sur le même exemplaire.
4. `date_echeance > date_pret`.
5. `date_retour >= date_pret` lorsqu'elle existe.
6. Pas de suppression de notice référencée par un prêt ou une réservation.
7. Suppression logique uniquement (`statut`), jamais `DELETE` sur les entités historiques.
8. Une réservation active par couple `(notice, adhérent)`.

---

## 20. Architecture technique cible

### 20.1 Vue d'ensemble

```
┌────────────────────┐   HTTPS/JSON   ┌────────────────────┐   SQL    ┌──────────────┐
│  Frontend SPA      │ ─────────────▶ │  API REST Node.js  │ ───────▶ │  PostgreSQL  │
│  React + Vite      │ ◀───────────── │  Express + Zod     │          │  + vues      │
│  Chart.js · PWA    │                │  Prisma / Knex     │          │  matérialisées│
└────────────────────┘                └─────────┬──────────┘          └──────────────┘
                                                │
                                       ┌────────▼─────────┐
                                       │ Worker planifié  │  alertes J-3/J-1,
                                       │ (node-cron)      │  relances, agrégats,
                                       └──────────────────┘  anonymisation RGPD
```

*Cohérent avec le `PTUD.md` (PostgreSQL, Node.js, React, Chart.js) : aucune techno supplémentaire n'est imposée, ce qui limite le risque projet.*

### 20.2 Organisation du dépôt (monorepo)

```
bibliotheque/
├─ apps/
│  ├─ api/            # Node.js : routes, services, accès données
│  └─ web/            # React : pages, composants, hooks
├─ packages/
│  └─ shared/         # types TypeScript partagés, schémas Zod, constantes métier
├─ db/
│  ├─ migrations/     # SQL versionné (v1.1)
│  └─ seeds/          # jeu de démonstration réaliste
├─ docs/
│  ├─ adr/            # décisions d'architecture
│  ├─ api/            # OpenAPI
│  └─ guide/          # guide utilisateur
└─ .github/
   └─ copilot-instructions.md
```

### 20.3 Couches de l'API

`route` (HTTP) → `controller` (validation, RBAC) → `service` (**règles métier**, testable sans base) → `repository` (SQL) → PostgreSQL.

**Exigence :** toute règle de `RM-xx` vit dans la couche `service`, jamais dans un contrôleur ni dans un composant React. C'est ce qui rend `NF-MNT-06` atteignable.

---

## 21. Stratégie de tests

| Niveau | Cible | Outil | Ce qu'on y teste |
| :--- | :--- | :--- | :--- |
| **Unitaire** | Règles métier (`service`) | Vitest | Éligibilité, calcul d'échéance, sanctions, FIFO des réservations |
| **Intégration** | Routes API + base réelle | Supertest + base de test | RBAC par rôle, contraintes d'unicité, transactions |
| **Bout en bout** | 4 parcours du §18 | Playwright | Le prêt complet, la réservation, le retour, le changement de règle |
| **Charge** | `NF-PERF-07` | k6 | 50 utilisateurs simultanés |

**Tests obligatoires avant toute mise en production (checklist) :**
1. Prêt refusé si quota atteint.
2. Prêt refusé si suspension active.
3. Retour d'un livre réservé → notification au suivant.
4. Prolongation refusée si réservation en attente.
5. Notice non archivable si exemplaire emprunté.
6. Lecteur ne peut pas lire le dossier d'un autre lecteur.
7. Bibliothécaire ne peut pas gérer les comptes du personnel.
8. Deux prêts simultanés sur le même exemplaire → un seul réussit.

---

## 22. Kit GitHub Copilot — rendre l'IA réellement utile

### 22.1 `/.github/copilot-instructions.md` (à créer, contenu recommandé)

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
  fonctions métier en camelCase et préfixées par le verbe (canBorrow, computeDueDate).
- Aucune règle métier dans les composants React ni dans les contrôleurs.
- Aucune requête SQL non paramétrée. Aucune donnée personnelle dans les logs.
- Toute liste est paginée. Toute action destructrice demande confirmation.

# Règles métier
Elles sont dans docs/cahier-des-charges §14 (RM-01 à RM-19) et dans la table `parametre`.
Ne jamais coder une durée de prêt ou un quota en dur : lire le paramètre.

# Style de réponse attendu
- Code complet et exécutable, sans TODO ni "..." placeholders.
- Tests unitaires fournis avec chaque service métier.
- Commentaires en français uniquement pour les règles métier non évidentes.

# Interdits
- Ne pas installer de bibliothèque sans qu'elle soit listée dans package.json.
- Ne pas modifier le schéma de la base sans migration versionnée.
- Ne pas désactiver une règle de lint ou de test pour faire passer la CI.
```

### 22.2 Prompts réutilisables (à ranger dans `docs/prompts/`)

| Objectif | Prompt type |
| :--- | :--- |
| Nouvelle fonctionnalité | « Implémente `F-RES-03` (expiration des réservations après 48 h) en respectant `RM-11`. Fournis le service, le job planifié, la migration et les tests unitaires couvrant : réservation expirée, réservation encore valide, passage au suivant dans la file. » |
| Endpoint | « Crée l'endpoint `POST /api/prets` : validation Zod, contrôle RBAC `BIBLIOTHECAIRE`, appel du service `createLoan`, gestion des erreurs métier en 409 avec un code d'erreur explicite. Fournis le test d'intégration du refus par quota. » |
| Écran | « Crée l'écran React de prêt au comptoir : champ de scan autofocus, raccourci Entrée, affichage du dossier et du quota, message d'erreur rouge précis, accessible au clavier (RGAA AA). » |
| Revue | « Relis ce fichier et liste uniquement : les règles métier codées en dur, les risques d'injection N+1, et les manques de contrôle d'accès. » |

### 22.3 Definition of Done (à cocher pour chaque ticket)

- [ ] Identifiant du cahier des charges respecté (ex. `F-CIR-02`)
- [ ] Critère d'acceptation démontré, pas seulement affirmé
- [ ] Tests unitaires du service métier présents et verts
- [ ] RBAC vérifié côté serveur
- [ ] Aucune règle métier codée en dur (paramètre lu depuis la base)
- [ ] Messages d'erreur explicites et en français
- [ ] Responsive vérifié (mobile + desktop)
- [ ] Aucun secret ajouté au dépôt
- [ ] Documentation API (`/api/docs`) à jour
- [ ] Revue de code par un autre membre de l'équipe

---

## 23. Backlog priorisé et planning

### 23.1 MoSCoW

| Priorité | Contenu |
| :--- | :--- |
| **MUST (v1)** | `F-CAT-01→07,09` · `F-ADH-01→05,07,08` · `F-CIR-01→07` · `F-RES-01→04` · `F-NOT-01→04,06,07` · `F-ADM-01→04` · `F-LEC-01→07` · `F-STA-01→06` · `NF-SEC-01→08` · `NF-PERF-01→05` · `NF-DIS-01,03` · `NF-RGPD-01,02` · `NF-MNT-01,07` |
| **SHOULD (v1 si possible)** | `F-CAT-08,10` · `F-ADH-06,09` · `F-CIR-08,09,11` · `F-RES-05` · `F-NOT-05,08` · `F-ADM-05,06,07` · `F-LEC-08` · `F-STA-07,08` · `F-INT-01→04` · `F-INN-01,03,05,08,10,11` |
| **COULD (v1.1)** | `F-CAT-11` · `F-ADH-10` · `F-RES-06` · `F-STA-09,10` · `F-INN-02,04,06,07,09,12` · MFA, exports PDF |
| **WON'T (assumé, hors périmètre)** | `F-CIR-10` (PEB) · paiement d'amendes · application mobile native · gestion des périodiques |

### 23.2 Sprints suggérés (8 semaines)

| Sprint | Objectif | Livrable démontrable |
| :--- | :--- | :--- |
| **S1** | Socle | MCD validé, schéma SQL, squelette monorepo, CI verte |
| **S2** | Authentification + rôles | Connexion, RBAC, écran de compte |
| **S3** | Catalogue | CRUD notice, exemplaires, recherche, filtres |
| **S4** | Adhérents | Dossiers, quotas, recherche, désactivation |
| **S5** | Circulation | Prêt, retour, prolongation, échéances |
| **S6** | Réservations + notifications | File d'attente, alertes J-3/J-1, relances |
| **S7** | Décisionnel | Tableau de bord, KPI, graphiques, exports |
| **S8** | Finition | Accessibilité, tests E2E, documentation, jeu de démonstration |

**Jalon de sécurité :** à la fin de S5, le parcours « prêt → retour » doit fonctionner de bout en bout. Si ce n'est pas le cas, on réduit le périmètre ailleurs — jamais sur la circulation.

---

## 24. Risques et parades

| Risque | Probabilité | Impact | Parade |
| :--- | :--- | :--- | :--- |
| Modèle de données retravaillé trop tard | Moyenne | **Élevé** | Valider le MCD (annexe A) avant S3, avec l'encadrant |
| Périmètre qui gonfle (les 12 innovations) | **Élevée** | Élevé | MoSCoW appliqué : la v1 se limite au MUST |
| Données de démonstration pauvres → KPI vides en soutenance | Moyenne | Moyen | Jeu de seed de 500 notices et 2 ans d'historique réaliste |
| Statistiques lentes | Moyenne | Moyen | Vues matérialisées dès S7, pas après |
| Un membre bloqué sur une techno | Moyenne | Moyen | Binômes par module, revue croisée hebdomadaire |
| Secrets poussés sur GitHub | Faible | **Élevé** | `.gitignore` dès S1, `.env.example`, scan en CI |
| Dépendance à une IA sans esprit critique | Moyenne | Moyen | Chaque code généré est relu et couvert par un test |

---

## 25. Livrables

| Livrable | Format | Échéance |
| :--- | :--- | :--- |
| Cahier des charges consolidé **(ce document)** | Markdown | S0 |
| MCD + MLD + dictionnaire de données | Diagramme + Markdown | S1 |
| Script de création de la base + jeu de démonstration | SQL | S1 |
| Documentation API | OpenAPI 3.1 | S2 → S7 |
| Application fonctionnelle | Dépôt Git | S8 |
| Guide utilisateur (bibliothécaire + lecteur) | PDF/Markdown illustré | S8 |
| Documentation technique (dont registre RGPD) | Markdown | S8 |
| Support de soutenance | Diaporama + démonstration | S8 |

---

## 26. Glossaire

| Terme | Définition |
| :--- | :--- |
| **Notice** | Description bibliographique d'une œuvre (titre, auteur, ISBN). Ne correspond pas à un objet physique. |
| **Exemplaire** | L'objet physique en rayon, identifié par un code-barres unique. |
| **Cote** | Référence de classement d'un exemplaire (ex. Dewey `843.7`). |
| **Adhérent** | Usager inscrit ayant le droit d'emprunter. |
| **Circulation** | Ensemble des opérations de prêt, retour, prolongation et réservation. |
| **Désherbage** | Retrait du fonds des documents obsolètes ou inutilisés. |
| **Récolement** | Inventaire physique du fonds. |
| **KPI** | Indicateur clé de performance. |
| **RPO / RTO** | Perte de données maximale acceptable / durée maximale d'indisponibilité. |
| **RBAC** | Contrôle d'accès basé sur les rôles. |
| **MoSCoW** | Méthode de priorisation : Must / Should / Could / Won't. |
| **PWA** | Application web installable, fonctionnant partiellement hors ligne. |

---

## 27. Prochaines étapes (dans l'ordre)

1. **Valider ce document** avec l'encadrant — en particulier le §14 (règles de prêt) et le §19 (entités).
2. **Produire le MCD formel** à partir de l'annexe A, puis le MLD (passage aux tables).
3. **Écrire le DDL PostgreSQL** avec les 8 contraintes d'intégrité du §19.3 et les index de performance.
4. **Construire le jeu de démonstration** (500 notices, 200 adhérents, 2 ans d'historique) — indispensable pour démontrer les statistiques.
5. **Créer `copilot-instructions.md`** (§22.1) avant d'écrire la première ligne de code applicatif.

> **Point d'attention pour la soutenance :** la vraie valeur de ce projet n'est pas le CRUD. C'est la **séparation notice/exemplaire**, les **règles métier paramétrables**, et le **module décisionnel alimenté par un historique fiable**. Ce sont les trois points à mettre en avant dans la démonstration.
