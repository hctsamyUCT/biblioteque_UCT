# Bibliothèque UCT

**Une application web de gestion de bibliothèque universitaire, avec un module d'analyse des emprunts.**

Projet BUT 2 Science des Données — IUT d'Aurillac (UCA), 2026/2027.

---

## C'est quoi ce projet ?

Une bibliothèque universitaire gère aujourd'hui son fonds avec des tableurs et des cahiers : impossible de savoir en temps réel si un livre est disponible, les retards se perdent, et les données d'emprunt ne servent à rien.

Ce projet construit **une seule application web** qui remplace tout ça :

- le bibliothécaire prête et récupère un livre en scannant deux codes-barres ;
- l'étudiant cherche, réserve et prolonge depuis son téléphone ;
- la direction voit quels ouvrages sont réellement utiles, quels rayons dorment, et à quelles heures la bibliothèque est saturée.

## Ce que le site permettra de faire

| Le bibliothécaire | Le lecteur | L'administrateur |
| :--- | :--- | :--- |
| Prêter / rendre en moins de 10 secondes | Chercher un livre sans se connecter | Gérer les comptes et les rôles |
| Savoir en un écran si un usager peut emprunter | Voir la vraie disponibilité des exemplaires | Modifier les règles de prêt sans redéploiement |
| Sortir la liste des retards et relancer en un clic | Réserver et suivre sa position dans la file | Consulter le journal d'audit |
| Ajouter un livre en scannant son ISBN | Prolonger un prêt en deux clics | Exporter les statistiques |
| Importer le fonds existant depuis Excel | Voir ses échéances et son historique | Sauvegarder et restaurer les données |

## Où en est le projet ?

> **Phase actuelle : conception et base de données terminées, développement applicatif pas encore commencé.**
> Le dossier de conception est complet et le schéma PostgreSQL est exécutable. Aucune ligne de code applicatif (API, interface) n'existe encore.

| Étape | État |
| :--- | :--- |
| Cahier des charges, périmètre, règles métier | ✅ Terminé |
| Rôles et permissions | ✅ Terminé |
| Dictionnaire de données (tables, champs, contraintes) | ✅ Terminé |
| MCD / MLD | ✅ Terminé ([`MCD.md`](MCD.md)) |
| Script PostgreSQL (tables, contraintes, triggers, vues) | ✅ Terminé ([`database/schema.sql`](database/schema.sql)) |
| Jeu de données de démonstration | ⬜ À faire |
| Application (API + interface) | ⬜ À faire |

## Modèles et vérification

Le [MCD Merise](MCD_UCT_Merise.svg) montre 14 entités et 20 associations. Le dossier de soutenance ([Word](MCD_MLD_Biblioteque_Favoris.docx) ou [PDF](MCD_MLD_Biblioteque_Favoris.pdf)) présente le MCD puis les 17 tables du MLD. Une [image en haute définition](MCD_UCT_Merise.png) est disponible pour l’oral.

- **Installation neuve** — utiliser [schema.sql](database/schema.sql) seul.
- **Base à la version 006** — sauvegarder la base puis appliquer [la migration 007](database/migrations/007_integrite_circulation_et_pilotage.sql). Si le calendrier contient déjà des dates, les faire valider par un administrateur actif et transmettre son identifiant à `set_config('app.acteur_id', $1, false)` dans la même session dédiée. La migration s’arrête en l’absence de validation ou si les données violent les nouvelles contraintes. Elle retire les anciens agrégats et les liens directs des messages aux opérations. Les migrations précédentes restent historiques.
- **Base à la version 007** — après sauvegarde, appliquer une seule fois [la migration 008](database/migrations/008_favoris_et_recommandations.sql). Elle ajoute `favori` et le consentement facultatif du dossier, désactivé par défaut. Les suggestions et le top 10 mensuel sont calculés à la demande.
- **Vérification** — sur une base de test initialisée et vide, lancer `psql -v ON_ERROR_STOP=1 -d bibliotheque_uct_test -f database/tests.sql`. Le scénario annule ses écritures en fin de test.

Le [carnet de lecture](MCD.md#414-favori--les-livres-à-retrouver-plus-tard) est disponible côté SQL. Le futur portail devra connecter le cœur des couvertures à la liste privée et vérifier les droits côté serveur (`F-LEC-08`, `F-LEC-09`, `F-STA-02`).

## Le document à lire en premier

Pour présenter la circulation des données, ouvrir les [schémas par parcours](SCHEMAS_PARCOURS_BDD.md).

Pour préparer l’oral, le [guide de révision avec exemples](GUIDE_REVISION_UCT.md) reprend le parcours de Lina, les 17 tables et les questions du professeur.

👉 **[`CAHIER_DES_CHARGES.md`](CAHIER_DES_CHARGES.md)** — tout le projet y est.

Il est organisé en quatre parties, selon ce que vous cherchez :

| Partie | Contenu | Pour qui |
| :--- | :--- | :--- |
| **I — Comprendre** | Contexte, problème, solution, périmètre, acteurs et permissions | Tout le monde, en premier |
| **II — Fonctionnement** | Les 5 objets du système, le cycle de vie, chaque fonctionnalité expliquée module par module, les 19 règles métier, les parcours utilisateurs | Avant de développer quoi que ce soit |
| **III — Données** | Circulation de la donnée, dictionnaire complet des 17 tables, contraintes d'intégrité, index, formules des indicateurs | Avant de créer la base |
| **IV — Construire** | Architecture, tests, exigences mesurables, étapes restantes, planning, risques, guide Copilot | Pour organiser le travail |

## Par où commencer quand on rejoint le projet

1. Lire la **partie I** du dossier (10 minutes) pour comprendre le problème et le vocabulaire.
2. Lire **§5 et §6** : les cinq objets et leurs cycles de vie. C'est là que 80 % de la compréhension se joue.
3. Choisir un module dans **§7** et lire son tableau de fonctions — chaque fonction a un identifiant (`F-CIR-02`, `RM-09`…) utilisé ensuite dans les tickets et les commits.
4. Avant d'écrire du code, lire le **§20** (kit Copilot) et la *Definition of Done*.

**Convention de travail :** toute modification se rattache à un identifiant du dossier. Un ticket sans identifiant n'entre pas dans la version en cours.

## Les trois idées qui structurent le projet

1. **Une notice n'est pas un exemplaire.** *Les Misérables* est une notice ; les trois livres sur l'étagère sont trois exemplaires. Sans cette séparation, impossible de savoir qu'il en reste deux de disponibles.
2. **Rien ne se supprime.** On archive, on n'efface pas. Sinon les statistiques historiques deviennent fausses dès qu'un livre quitte le fonds.
3. **Toute règle de prêt est un paramètre.** Durée, quota, prolongations, sanctions : modifiables dans l'interface, jamais codés en dur.

## Stack technique retenue

| Couche | Technologie | Rôle |
| :--- | :--- | :--- |
| Base de données | **PostgreSQL** | Intégrité des données et contraintes métier |
| Backend | **Node.js** (Express) | API et logique applicative |
| Frontend | **React** (Vite) | Interface réactive, utilisable sur PC, tablette et smartphone |
| Visualisation | **Chart.js** | Graphiques du tableau de bord |
| Tests | Vitest · Supertest · Playwright · k6 | Règles métier, API, parcours complets, charge |

## Dépôts de référence (déjà téléchargés)

Pour ne pas réinventer ce qui existe, six dépôts GitHub publics servent de modèle. Ils sont clonés dans `references/`, un dossier **non versionné** (106 Mo) : sur une nouvelle machine, `bash scripts/fetch-references.sh` les récupère.

| Dépôt | Ce qu'on y prend |
| :--- | :--- |
| [`lucasfhs/library-manager-app`](https://github.com/lucasfhs/library-manager-app) | Le schéma PostgreSQL le plus complet : 9 fonctions PL/pgSQL et 8 triggers (refus par quota, prêt actif unique, recalcul au retour) |
| [`demirelfth/library-management-system`](https://github.com/demirelfth/library-management-system) | Un squelette Express minimal et lisible : `config` / `controllers` / `models` / `routes`, plus une collection Postman |
| [`dawoodmuzammil/library_management_system`](https://github.com/dawoodmuzammil/library_management_system) | Les relations et validations vues depuis Sequelize |
| [`reactchartjs/react-chartjs-2`](https://github.com/reactchartjs/react-chartjs-2) | Les graphiques du tableau de bord (Chart.js pour React) |
| [`shadcn-ui/ui`](https://github.com/shadcn-ui/ui) | Les composants d'interface : tableaux filtrables, badges « En retard », modales, tiroirs mobiles |
| [`node-cron/node-cron`](https://github.com/node-cron/node-cron) | Les tâches planifiées : détection des retards, alertes J-3, relances |

👉 **[`references/README.md`](references/README.md)** détaille, pour chaque dépôt, les fichiers exacts à lire et — surtout — **ce qu'il ne faut pas en reprendre** (par exemple leur compteur de stock, contraire à notre règle « la disponibilité se calcule »).

> Ces dépôts sont une **inspiration**, pas une vérité : le modèle de données de référence reste le §12 du cahier des charges.

## Contenu du dépôt

```
.
├─ README.md                   ← vous êtes ici
├─ CAHIER_DES_CHARGES.md       ← le dossier de conception complet (le quoi et le pourquoi)
├─ MCD.md                      ← le modèle de données (le comment, côté base)
├─ AGENTS.md                   ← consignes permanentes pour Copilot et les assistants IA
├─ database/
│  ├─ schema.sql               ← le script PostgreSQL exécutable
│  ├─ migrations/              ← mises à niveau versionnées
│  └─ tests.sql                ← tests de circulation et de pilotage
├─ references/                 ← dépôts de référence clonés (non versionnés)
│  └─ README.md                ← index : quoi prendre, quoi ne pas prendre
└─ scripts/
   └─ fetch-references.sh      ← retélécharge les six dépôts
```

L'arborescence cible du code (`apps/api`, `apps/web`, `db/migrations`, `docs/`) est décrite au §14.2 du dossier ; elle sera créée au premier sprint.

## Prochaines étapes

1. Valider le dossier et le MCD avec l'encadrant.
2. Pour une base neuve, charger `database/schema.sql` dans PostgreSQL. Pour une base existante, appliquer les migrations manquantes dans l’ordre : [002](database/migrations/002_conservation_et_remise_en_etat.sql), [003](database/migrations/003_retirer_code_dewey_des_genres.sql), [004](database/migrations/004_retirer_mfa.sql), [005](database/migrations/005_renommer_code_exemplaire.sql), [006](database/migrations/006_retirer_nationalite_auteur.sql), [007](database/migrations/007_integrite_circulation_et_pilotage.sql) après validation du calendrier, puis [008](database/migrations/008_favoris_et_recommandations.sql).
3. Construire le jeu de démonstration (≈ 500 notices, 200 adhérents, 2 ans d'historique).
4. Créer `.github/copilot-instructions.md` puis démarrer le sprint 1 : socle technique et CI.

## Équipe et encadrement

| Rôle | Nom |
| :--- | :--- |
| Encadrant | Ramzi Benali |
| Équipe projet | Deborah CYUZUZO · M'mahawa Doss CAMARA · Olanike Oriane AGBATCHI · Celine YANINA · Samy HOUCHAT |

---

*BUT 2 Science des Données — IUT d'Aurillac — Université Clermont Auvergne — 2026/2027*
