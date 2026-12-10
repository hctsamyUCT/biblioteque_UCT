# Consignes de travail — Bibliothèque UCT

Ce fichier s'adresse à tout assistant IA travaillant sur ce dépôt (GitHub Copilot, agent de code,
ou tout autre outil). Il fixe les règles qui valent **à chaque demande**.

## Règle permanente : toujours s'appuyer sur les dépôts de référence

Avant de proposer du code d'interface, d'expérience utilisateur ou de base de données, consultez
les dépôts clonés dans `references/` et **citez le fichier lu** dans votre réponse.
L'index complet est dans [`references/README.md`](references/README.md).

| Type de demande | Dépôt à consulter en premier | Ce qu'on y cherche |
| :--- | :--- | :--- |
| Schéma SQL, contraintes, triggers, fonctions | `references/library-manager-app/backend/database/init.sql` | 9 fonctions PL/pgSQL et 8 triggers : refus par quota, prêt actif unique, recalcul au retour |
| Structure de l'API Express | `references/library-management-system/backend/` | séparation `config/` `controllers/` `models/` `routes/`, tests Postman |
| Relations entre tables, validations | `references/library_management_system/models/` | associations Sequelize, validations côté serveur |
| Graphiques et KPI | `references/react-chartjs-2/src/` | `<Bar>`, `<Line>`, `<Doughnut>`, options, mise à jour des données |
| Composants d'interface | `references/ui/apps/v4/` et `references/ui/packages/registry/` | tableaux, badges de statut, modales, tiroirs mobiles, formulaires |
| Tâches planifiées | `references/node-cron/src/` | syntaxe `cron.schedule`, fuseau horaire, cycle de vie des tâches |

Si un dépôt de référence contredit le cahier des charges, **le cahier des charges gagne** —
signalez la contradiction au lieu de la recopier.

## Ce qui fait autorité (par ordre de priorité)

1. [`CAHIER_DES_CHARGES.md`](CAHIER_DES_CHARGES.md) — périmètre, règles `RM-xx`, dictionnaire des données §12.
2. Ce fichier — conventions de code et de collaboration.
3. Les dépôts de `references/` — inspiration uniquement.

## Décisions structurantes à ne jamais casser

- **Une notice n'est pas un exemplaire.** La disponibilité se calcule depuis les prêts en cours,
  jamais depuis un compteur de stock. (C'est précisément l'erreur de `library-manager-app`.)
- **Rien ne se supprime.** Archivage logique par drapeau, jamais de `DELETE` sur une entité métier.
- **Aucune règle métier en dur.** Durées, quotas, prolongations, sanctions : lues dans `parametre`.
- **Le statut « en retard » ne se stocke pas.** Il se calcule à l'affichage à partir de l'échéance.
- **Toute action passe par le serveur.** Le RBAC est vérifié côté API, jamais seulement dans React.

## Conventions de code

- PostgreSQL 16 · Node.js 20 (Express) · React 18 (Vite) · Chart.js · TypeScript strict.
- Identifiants en anglais, libellés utilisateur en français.
- Tables et colonnes en `snake_case` ; composants React en `PascalCase`.
- Validation d'entrée avec Zod côté API ; types partagés dans `packages/shared`.
- Requêtes SQL toujours paramétrées ; aucune donnée personnelle dans les logs.
- Toute liste est paginée ; toute action destructrice demande confirmation.
- Une bibliothèque de graphiques, un système de couleurs (variables CSS du thème).

## Interdits

- Installer une bibliothèque absente du `package.json` sans le signaler.
- Modifier le schéma sans migration versionnée.
- Désactiver un test, une règle de lint ou une vérification de type pour faire passer la CI.
- Versionner le contenu de `references/` (seul `references/README.md` est suivi).
- Écrire du SQL ou créer la base sans accord explicite de l'équipe.

## État du projet

Conception terminée, développement non commencé. Le dépôt contient la documentation
(`CAHIER_DES_CHARGES.md`, `README.md`, `references/`) ; le MCD, le script Postgres et
l'application restent à produire (voir §17 du cahier).

## Vérification attendue

Avant de livrer : le code compile, les tests du service métier touché passent, le RBAC est
vérifié côté serveur, et la réponse cite l'identifiant du cahier des charges concerné
(`F-CIR-02`, `RM-09`…).
