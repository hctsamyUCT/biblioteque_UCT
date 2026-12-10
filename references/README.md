# Dépôts de référence

Ce dossier contient six dépôts GitHub publics clonés **en lecture seule** pour servir de modèle
au projet Bibliothèque UCT.

> **Ces clones ne sont pas versionnés.** Seul ce `README.md` l'est.
> Pour les récupérer sur une nouvelle machine : `bash scripts/fetch-references.sh`

**Règle absolue :** un dépôt de référence est une source d'inspiration, jamais une source de vérité.
Le modèle de données de référence est le **§12 du [`CAHIER_DES_CHARGES.md`](../CAHIER_DES_CHARGES.md)**,
les règles métier sont les **`RM-01` à `RM-19` du §8**. Si un dépôt dit le contraire, c'est le cahier qui gagne.

---

## Vue d'ensemble

| Dépôt | Stack | Licence | Ce qu'on y prend | Ce qu'on n'y prend pas |
| :--- | :--- | :--- | :--- | :--- |
| `lucasfhs/library-manager-app` | React + Node + PostgreSQL 16 | ISC | Le schéma SQL le plus complet : 9 fonctions PL/pgSQL, 8 triggers, 1 vue. Architecture backend/frontend séparée. | Le compteur de stock, l'absence d'exemplaire physique, les sanctions monétaires. |
| `demirelfth/library-management-system` | React + Express + PostgreSQL | MIT | Squelette Express minimal (contrôleurs / modèles / routes) et collection Postman. | Le modèle ultra-simplifié (pas de rôles, pas d'exemplaires). |
| `dawoodmuzammil/library_management_system` | Node + Express + Sequelize | — | Relations et validations côté ORM, middleware d'erreurs. | Les trois seuls modèles (Book/Loan/User), sans adhérent ni exemplaire. |
| `reactchartjs/react-chartjs-2` | React + Chart.js | MIT | Le wrapper officiel des graphiques du tableau de bord (§13). | — |
| `shadcn-ui/ui` | React + Tailwind | MIT | Les composants d'interface : tableaux filtrables, badges de statut, modales, tiroirs mobiles, toasts. | Le monorepo entier : on installe les composants un par un via la CLI. |
| `node-cron/node-cron` | Node | ISC | La planification des six tâches quotidiennes du §11.4. | — |

---

## 1. `library-manager-app` — le modèle PostgreSQL de référence

Projet universitaire brésilien (donc : commentaires et libellés en portugais).
**C'est le dépôt le plus proche de notre architecture** et le seul à pousser la logique métier
dans la base plutôt que dans le code applicatif.

**Ce qu'il contient** — `backend/database/init.sql`, 798 lignes, dump PostgreSQL 16.6 :

| Objet | Détail |
| :--- | :--- |
| 7 tables | `usuario`, `operador`, `livro`, `biblioteca`, `livro_biblioteca`, `emprestimo`, `pagamento_multa` |
| 9 fonctions PL/pgSQL | dont `verifica_limite_emprestimos()`, `verifica_prazo_devolucao()`, `verificar_emprestimo_ativo()`, `valida_data_devolucao()`, `validar_categorias_unicas()` |
| 8 triggers | `BEFORE INSERT` pour refuser un prêt interdit, `AFTER UPDATE` pour remettre le livre en rayon |
| 1 vue | `multa_emprestimo` |
| 1 type composite | `endereco` |

**À lire en priorité :**

- `backend/database/init.sql` ligne 149 → `verifica_limite_emprestimos()` : le refus par quota,
  l'équivalent de notre **RM-05**. À comparer avec notre décision : chez nous le quota est lu
  dans la table `parametre` (`quota_etudiant`, `quota_enseignant`…), jamais écrit dans une fonction.
- ligne 185 → `verificar_emprestimo_ativo()` : empêche deux prêts simultanés du même ouvrage.
  C'est exactement notre **RM-02**, mais appliqué au niveau du livre au lieu de l'exemplaire.
- ligne 621 → les triggers `AFTER UPDATE` qui recalculent la disponibilité au retour.
- `frontend/src/components/` : `status-badges.tsx`, `stat-card.tsx`, `confirm-dialog.tsx`,
  `states.tsx` (états vide / chargement / erreur), `require-role.tsx` (garde RBAC côté React).

**Ce qu'il ne faut PAS reproduire, et pourquoi :**

| Ce qu'ils font | Pourquoi on s'en écarte |
| :--- | :--- |
| `Quantidade_Disponivel`, un compteur de stock décrémenté par trigger | Violerait notre §5 : la disponibilité est **toujours calculée** depuis les prêts en cours. Un compteur dérive dès qu'une opération échoue à mi-chemin. |
| Un livre = une ligne, avec un stock par bibliothèque | Pas d'**exemplaire physique** : donc pas de code-barres, pas de cote, pas de « quel exemplaire précis est en réparation ». C'est la distinction fondatrice de notre projet (§5.1). |
| Aucune réservation | Notre `F-RES` et la file d'attente de 48 h n'ont pas d'équivalent ici. |
| Des amendes en argent (`pagamento_multa`) | Notre **RM-13** sanctionne en **jours de suspension**, pas en euros. |
| Des durées et quotas écrits dans les fonctions | Doivent vivre dans `parametre` (§12), modifiables sans redéploiement. |

---

## 2. `library-management-system` — le squelette Express le plus lisible

Projet turc, licence MIT, structure triviale à imiter pour démarrer l'API sans surcouche.

```
backend/
├─ config/      db.js · createDatabase.js · init_db.js   ← pool pg + création du schéma depuis Node
├─ controllers/ bookController.js · borrowController.js · userController.js
├─ models/      book.js · borrow.js · user.js · rating.js
└─ routes/      borrow.js · ...
postman-collection/                                       ← tests manuels de l'API
```

**À prendre :** la séparation contrôleur / modèle / route, la façon d'initialiser le schéma
au démarrage (`init_db.js`), et la collection Postman comme base de nos tests d'API (§15).

**À ne pas prendre :** le modèle de données (pas de rôles, pas d'exemplaires, pas de réservations)
et l'absence de validation d'entrée — chez nous, tout passe par Zod (§14).

---

## 3. `library_management_system` — les relations vues depuis l'ORM

Petit projet (189 Ko), Node + Express + **Sequelize**, rendu EJS.

```
models/Book.js · models/Loan.js · models/User.js
controllers/books.js · controllers/users.js
middleware/ · routes/ · config/
```

**À prendre :** la manière de déclarer les associations (`hasMany` / `belongsTo` entre `User`,
`Loan` et `Book`), les validations de champ dans les modèles, et le middleware d'erreurs centralisé.
C'est utile quand on écrira le MLD : ça montre les cardinalités en pratique.

**À ne pas prendre :** la pauvreté du domaine (3 tables) et l'usage de l'ORM comme unique source
de contraintes — nos règles d'intégrité vivent dans PostgreSQL (§12.6), pas seulement dans Node.

---

## 4. `react-chartjs-2` — les graphiques du tableau de bord

Wrapper React officiel de Chart.js. Entrées utiles : `src/chart.ts`, `src/typedCharts.ts`
(`<Bar>`, `<Line>`, `<Doughnut>`, `<Pie>`), `src/types.ts`, et le dossier `sandboxes/` pour des
exemples exécutables.

**Pour quoi faire :** les six KPI du §13 — prêts par mois (histogramme), répartition par genre
(camembert), taux de rotation par rayon (barres horizontales), affluence par heure (courbe).

**Règles internes :** une seule bibliothèque de graphiques dans tout le projet ; les couleurs
proviennent des variables CSS du thème (jamais de hexadécimal en dur) ; chaque graphique a un
équivalent textuel pour l'accessibilité (§16, RGAA AA).

---

## 5. `shadcn-ui/ui` — l'interface

Monorepo MIT (82 Mo) : `apps/v4` contient la documentation, `packages/registry` les composants.

**On n'utilise pas le dépôt tel quel.** On installe uniquement les composants nécessaires :

```bash
npx shadcn@latest add table badge dialog sheet form sonner tabs select input
```

**Composants à retenir pour nos écrans :**

| Besoin du cahier des charges | Composant |
| :--- | :--- |
| Liste des prêts, catalogue, retards (tableaux filtrables et triables, §F-CIR) | `table` + `data-table` |
| Badge « En cours » / « En retard » / « Rendu » | `badge` (variantes de couleur sémantiques) |
| Confirmation avant toute action destructrice (§16) | `alert-dialog` |
| Fiche adhérent, fiche notice en surcouche | `sheet` (tiroir latéral, natif mobile) |
| Saisie des formulaires avec messages d'erreur | `form` + `react-hook-form` + `zod` |
| Retour après un prêt réussi | `sonner` (toast) |
| Navigation entre les neuf modules | `sidebar` + `tabs` |

**Règle :** les composants sont copiés dans le dépôt puis adaptés ; on ne modifie jamais
`node_modules`, et on conserve le thème (variables CSS) comme unique source de couleurs.

---

## 6. `node-cron` — les tâches planifiées

Implémentation en TypeScript, API simple (`src/node-cron.ts`, `coordinator/`, `pattern/`).

```js
import cron from 'node-cron';

// Chaque matin à 7 h, heure de Paris
cron.schedule('0 7 * * *', () => detecterRetards(), { timezone: 'Europe/Paris' });
```

**Correspondance avec le §11.4 :**

| Tâche | Fréquence | Règle |
| :--- | :--- | :--- |
| Détecter les retards et créer les sanctions | quotidienne, 7 h | RM-12, RM-13 |
| Envoyer les alertes J-3 / J-1 | quotidienne, 8 h | RM-09 |
| Relances J+1 / J+7 / J+15 | quotidienne, 9 h | RM-14 |
| Expirer les réservations non retirées (48 h) | toutes les heures | RM-11 |
| Recalculer `stat_jour` | quotidienne, 2 h | §13 |
| Purger / archiver | mensuelle | §12.7 |

**Règles internes :** toute tâche est **idempotente** (la relancer deux fois ne crée pas deux
sanctions), journalisée dans `journal_audit`, et exécutable manuellement depuis l'interface
administrateur pour la démonstration de soutenance.

---

## Mettre à jour cet index

Après avoir cloné ou ajouté un dépôt, complétez le tableau de la vue d'ensemble et la section
correspondante. Indiquez toujours **ce qu'on y prend** et **ce qu'on n'y prend pas** : c'est la
partie qui évite les erreurs de copie.
