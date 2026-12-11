# MCD — Modèle conceptuel de données

**Bibliothèque UCT — BUT 2 SD, IUT d'Aurillac**
Équipe : Deborah CYUZUZO · M'mahawa Doss CAMARA · Olanike Oriane AGBATCHI · Celine YANINA · Samy HOUCHAT
Encadrant : Ramzi Benali

> **Documents liés**
> - `CAHIER_DES_CHARGES.md` §12 — dictionnaire de données d'origine (les besoins).
> - `database/schema.sql` — traduction complète de ce MCD en PostgreSQL (17 tables, 15 énumérations, 25 triggers, 8 vues).
> - `references/library-manager-app/` — dépôt d'inspiration pour les triggers. Il n'est **pas** recopié : voir §9.3.

---

## 1. Objet et méthode

Ce document décrit le **modèle conceptuel** (entités, associations, cardinalités) puis son **passage au modèle relationnel**. Il ne décrit pas les écrans : ceux-ci sont au cahier des charges, §7.

Méthode Merise, trois niveaux :

| Niveau | Ce qu'on décrit | Où |
| :--- | :--- | :--- |
| **MCD** | Entités, associations, cardinalités, règles de gestion | §3 à §6 |
| **MLD** | Tables, clés primaires et étrangères, types, contraintes | §7 |
| **MPD** | Le script PostgreSQL exécutable | `database/schema.sql` |

**Ce que ce modèle doit rendre impossible** — c'est le vrai critère de réussite :

1. Un exemplaire prêté deux fois en même temps.
2. Une disponibilité affichée fausse (compteur désynchronisé).
3. Un prêt « en retard » qui reste faux après une écriture ratée.
4. La suppression d'un historique de prêt.
5. Un doublon de notice sur le même ISBN.

---

## 2. Conventions

| Sujet | Choix | Raison |
| :--- | :--- | :--- |
| Identifiants | `uuid` généré par `gen_random_uuid()` | Non devinable dans une URL, fusionnable entre bases, aucun conflit d'import |
| Vocabulaires fermés | `ENUM` PostgreSQL (15 types) | Validés par le moteur, lisibles dans le schéma, pas de table de référence à joindre |
| Nommage | tables au singulier, `snake_case`, pas d'accent dans les identifiants | Cohérence SQL, pas de guillemets partout |
| Horodatage | `cree_le` / `modifie_le` sur les entités vivantes | Audit et tri sans effort |
| Suppression | **jamais** de `DELETE` sur les entités historiques | Un historique de prêt est une preuve, pas un brouillon |
| Règles chiffrées | table `parametre`, jamais dans le code | L'administrateur change une règle sans redéploiement (`F-ADM-03`) |
| Valeurs calculées | vues et fonctions, jamais de colonne miroir | Une seule source de vérité |

**Trois refus explicites**, directement issus du §12.7 :

| Ce qu'on ne crée pas | Pourquoi |
| :--- | :--- |
| `notice.nombre_disponible` | Devient faux au premier prêt non synchronisé |
| `pret.statut = 'EN_RETARD'` | Se déduit de `date_echeance < current_date` ; un statut stocké peut mentir |
| `adherent.nb_emprunts_en_cours` | Se compte en temps réel ; un compteur dérive dès qu'un retour échoue |

---

## 3. Diagramme global

```mermaid
erDiagram
    UTILISATEUR ||--o| ADHERENT : "compte de"
    NOTICE ||--o{ EXEMPLAIRE : "possede"
    NOTICE ||--o{ NOTICE_AUTEUR : "ecrit par"
    AUTEUR ||--o{ NOTICE_AUTEUR : "signe"
    NOTICE ||--o{ NOTICE_GENRE : "classe dans"
    GENRE ||--o{ NOTICE_GENRE : "regroupe"
    EXEMPLAIRE ||--o{ PRET : "est prete dans"
    ADHERENT ||--o{ PRET : "emprunte"
    ADHERENT ||--o{ RESERVATION : "demande"
    NOTICE ||--o{ RESERVATION : "concerne"
    ADHERENT ||--o{ SANCTION : "subit"
    ADHERENT ||--o{ NOTIFICATION : "recoit"
    PRET ||--o{ NOTIFICATION : "declenche"
    NOTICE ||--o{ SUGGESTION_ACQUISITION : "suggere"
```

**17 tables, trois familles :**

| Famille | Tables | Rôle |
| :--- | :--- | :--- |
| Référentiel documentaire | `notice`, `auteur`, `notice_auteur`, `genre`, `notice_genre`, `exemplaire` | Ce que la bibliothèque possède |
| Usagers et circulation | `utilisateur`, `adherent`, `pret`, `reservation`, `sanction`, `notification` | Ce qui se passe au quotidien |
| Pilotage et technique | `parametre`, `journal_audit`, `stat_jour`, `jour_fermeture`, `suggestion_acquisition` | Ce qui fait tourner et décider |

Deux entités sont **volontairement séparées** alors qu'elles se ressemblent :

- **`notice`** = l'œuvre (« Les Misérables »). C'est ce qu'on cherche, ce qu'on réserve.
- **`exemplaire`** = l'objet physique (« l'exemplaire 3, code-barres EX-0002, rayon R4 »). C'est ce qu'on scanne, ce qu'on prête, ce qu'on répare.

Confondre les deux est l'erreur de conception la plus fréquente dans les projets de bibliothèque : elle interdit d'avoir trois copies du même livre dont une seule est empruntée.

---

## 4. Entités et attributs

Légende : **`PK`** clé primaire · **`FK`** clé étrangère · *(nul)* = autorisé vide.

### 4.1 `UTILISATEUR` — compte de connexion

| Attribut | Type | Contrainte | Rôle |
| :--- | :--- | :--- | :--- |
| `id` | uuid | PK | — |
| `email` | varchar(180) | unique (insensible à la casse) | Identifiant de connexion |
| `mot_de_passe_hash` | varchar(255) | non nul | Argon2id, jamais en clair |
| `role` | enum | `LECTEUR` / `BIBLIOTHECAIRE` / `ADMIN` | RBAC |
| `statut` | enum | `ACTIF` / `INACTIF` / `VERROUILLE` | Sécurité |
| `mfa_actif` | boolean | défaut faux | Obligatoire pour les admins |
| `derniere_connexion` | timestamptz | *(nul)* | Détection d'anomalies |

**Distinction :** un compte n'est pas un adhérent. Un bibliothécaire a un compte sans dossier d'emprunt ; un étudiant a les deux, reliés par `utilisateur_id`.

### 4.2 `ADHERENT` — dossier d'emprunt

| Attribut | Type | Contrainte | Rôle |
| :--- | :--- | :--- | :--- |
| `id` | uuid | PK | — |
| `numero_carte` | varchar(20) | unique, non nul | Scannable (QR) |
| `nom`, `prenom` | varchar(80) | non nuls | Identification |
| `type` | enum | `ETUDIANT` / `ENSEIGNANT` / `EXTERNE` | Détermine quota et durée |
| `email` | varchar(180) | unique | Notifications |
| `telephone` | varchar(20) | *(nul)* | Relance téléphonique |
| `filiere` | varchar(120) | *(nul)* | Segmentation statistique |
| `date_inscription` | date | non nul | Ancienneté |
| `date_validite` | date | > `date_inscription` | Droits d'emprunt |
| `statut` | enum | `ACTIF` / `SUSPENDU` / `INACTIF` / `EXPIRE` | Affichage ; la vérité est dans `SANCTION` |
| `utilisateur_id` | uuid | FK *(nul)*, unique | Compte de connexion |
| `anonymise_le` | timestamptz | *(nul)* | Trace RGPD |

> **Pas de colonne `quota`, pas de colonne `nb_emprunts`.** Le quota dépend du type et vit dans `parametre` ; le nombre d'emprunts se compte. Voir §8.

### 4.3 `NOTICE` — l'œuvre

| Attribut | Type | Contrainte | Rôle |
| :--- | :--- | :--- | :--- |
| `id` | uuid | PK | — |
| `isbn` | varchar(17) | unique si renseigné, clé ISBN-10/13 valide | Anti-doublon |
| `titre` | varchar(255) | non nul | Recherche principale |
| `sous_titre` | varchar(255) | *(nul)* | Précision |
| `editeur` | varchar(120) | *(nul)* | Filtre |
| `annee` | smallint | 1500 → 2100 | Filtre, statistiques |
| `langue` | varchar(5) | défaut `fr` | Filtre |
| `resume` | text | *(nul)* | Fiche + recherche |
| `cote` | varchar(30) | *(nul)* | Cote de classement du titre |
| `couverture_url` | varchar(500) | *(nul)* | Affichage |
| `statut` | enum | `ACTIVE` / `ARCHIVE` | Archivage logique |
| `recherche` | tsvector | *(calculé)* | Plein texte pondéré |

### 4.4 `AUTEUR`, `GENRE` — référentiels

| Entité | Attributs | Contrainte |
| :--- | :--- | :--- |
| `AUTEUR` | `id` PK, `nom` non nul, `prenom` *(nul)*, `nationalite` *(nul)* | `(nom, prenom)` unique |
| `GENRE` | `id` PK, `libelle` non nul, `code_dewey` *(nul)* | `libelle` unique |

### 4.5 `NOTICE_AUTEUR`, `NOTICE_GENRE` — associations N-N

| Entité | Attributs | Rôle |
| :--- | :--- | :--- |
| `NOTICE_AUTEUR` | `notice_id` PK/FK, `auteur_id` PK/FK, `ordre` ≥ 1 | Ordre de signature (association porteuse) |
| `NOTICE_GENRE` | `notice_id` PK/FK, `genre_id` PK/FK | Classement thématique |

### 4.6 `EXEMPLAIRE` — l'objet physique

| Attribut | Type | Contrainte | Rôle |
| :--- | :--- | :--- | :--- |
| `id` | uuid | PK | — |
| `code_barre` | varchar(30) | unique, non nul | Scan au comptoir |
| `notice_id` | uuid | FK, non nul | Œuvre rattachée |
| `statut` | enum | `DISPONIBLE` / `EN_REPARATION` / `EN_TRANSFERT` / `PERDU` / `RETIRE` | État physique uniquement |
| `etat` | enum | `NEUF` / `BON` / `USE` / `DEGRADE` | Désherbage |
| `localisation` | varchar(60) | *(nul)* | Rayon / étagère |
| `date_acquisition` | date | *(nul)* | Ancienneté du fonds |
| `prix` | numeric(8,2) | ≥ 0, *(nul)* | Valeur de remplacement |

> **`statut` n'est pas la disponibilité.** Il décrit l'état physique de la copie ; `localisation` précise son rayon. La question « puis-je le prêter maintenant ? » se répond par `fn_exemplaire_disponible(id)`, qui vérifie aussi l'absence de prêt ouvert et de réservation affectée.

### 4.7 `PRET` — le cœur

| Attribut | Type | Contrainte | Rôle |
| :--- | :--- | :--- | :--- |
| `id` | uuid | PK | — |
| `exemplaire_id` | uuid | FK, non nul | Objet prêté |
| `adherent_id` | uuid | FK, non nul | Lecteur |
| `date_pret` | date | défaut aujourd'hui, immuable | Départ |
| `date_echeance` | date | > `date_pret` | Alertes et retards |
| `date_retour` | date | ≥ `date_pret`, *(nul)* | Clôture |
| `nb_prolongations` | smallint | ≥ 0, plafonné par paramètre | Abus |
| `agent_id` | uuid | FK *(nul)* | Qui a enregistré |
| `statut` | enum | `EN_COURS` / `TERMINE` / `PERDU` | **Jamais `EN_RETARD`** |
| `notes` | text | *(nul)* | Commentaire |

**Invariant porté par un index unique partiel :** au plus un prêt `EN_COURS` par `exemplaire_id`.

### 4.8 `RESERVATION` — la file d'attente

| Attribut | Type | Contrainte | Rôle |
| :--- | :--- | :--- | :--- |
| `id` | uuid | PK | — |
| `notice_id` | uuid | FK | On réserve un **titre** |
| `adherent_id` | uuid | FK | — |
| `date_demande` | timestamptz | défaut maintenant | Ordre d'arrivée |
| `statut` | enum | `EN_ATTENTE` / `PRETE` / `RETIREE` / `EXPIREE` / `ANNULEE` | Cycle de vie |
| `date_expiration` | timestamptz | requise si `PRETE` | 48 h |
| `exemplaire_id` | uuid | FK *(nul)* | Copie mise de côté |

**Contrainte :** une seule réservation active par couple (`notice_id`, `adherent_id`).
La position affichée est calculée par `row_number()` depuis `date_demande`, avec `id` comme départage stable. Elle n'est pas stockée ni renumérotée à chaque sortie de file.

### 4.9 `SANCTION` — suspensions

| Attribut | Type | Contrainte | Rôle |
| :--- | :--- | :--- | :--- |
| `id` | uuid | PK | — |
| `adherent_id` | uuid | FK | Qui |
| `pret_id` | uuid | FK *(nul)* | Prêt fautif |
| `type` | enum | `RETARD` / `ABUS` / `PERTE` / `AUTRE` | Origine |
| `motif` | varchar(255) | non nul | Texte affiché au lecteur |
| `date_debut`, `date_fin` | date | `date_fin ≥ date_debut` | Fenêtre |
| `levee_par` | uuid | FK *(nul)* | Levée manuelle |

### 4.10 `NOTIFICATION`

| Attribut | Type | Contrainte | Rôle |
| :--- | :--- | :--- | :--- |
| `id` | uuid | PK | — |
| `adherent_id` | uuid | FK | Destinataire |
| `pret_id` | uuid | FK *(nul)* | Prêt déclencheur |
| `reservation_id` | uuid | FK *(nul)* | Réservation concernée |
| `type` | enum | 12 valeurs | J-3, J-1, relances… |
| `canal` | enum | `EMAIL` / `IN_APP` | Préférences |
| `statut_envoi` | enum | `EN_ATTENTE` / `ENVOYE` / `ECHEC` / `ANNULE` | Suivi |
| `date_envoi` | timestamptz | non nul | Mise en file |
| `jour_envoi` | date | généré (Europe/Paris) | **Anti-doublon RM-19** |
| `contenu` | text | *(nul)* | Corps du message |

Index unique partiel `(pret_id, type, jour_envoi)` : un même type d'alerte ne peut pas partir deux fois le même jour pour le même prêt.

### 4.11 `PARAMETRE`

| Attribut | Type | Contrainte |
| :--- | :--- | :--- |
| `cle` | varchar(50) | **PK** |
| `valeur` | varchar(100) | non nul (texte, converti à la lecture) |
| `type` | enum | `ENTIER` / `DUREE_JOURS` / `BOOLEEN` / `TEXTE` |
| `description` | varchar(255) | non nul |
| `modifie_par` | uuid | FK *(nul)* |
| `modifie_le` | timestamptz | non nul |

### 4.12 `JOURNAL_AUDIT` — ajout seul

`id` bigserial PK · `acteur_id` FK *(nul : action système)* · `action` · `entite` · `entite_id` uuid *(nul pour `parametre`, dont la clé est textuelle)* · `valeur_avant` jsonb · `valeur_apres` jsonb · `ip` inet · `horodatage`.

### 4.13 Tables de pilotage

| Table | Attributs | Rôle |
| :--- | :--- | :--- |
| `STAT_JOUR` | `jour` PK, `nb_prets`, `nb_retours`, `nb_retards`, `nb_adherents_actifs`, `nb_reservations`, `maj_le` | Agrégats quotidiens |
| `JOUR_FERMETURE` | `jour` PK, `libelle` | Fériés et fermetures (RM-13) |
| `SUGGESTION_ACQUISITION` | `id`, `notice_id` FK, `motif`, `nb_reservations`, `statut`, `traite_par`, `traite_le` | Sentinelle de rupture (F-INN-03) |

---

## 5. Associations et cardinalités

Notation : `(min, max)` du côté de l'entité citée.

| Entité A | A | B | Entité B | Règle de gestion |
| :--- | :-: | :-: | :-: | :--- |
| `UTILISATEUR` | (0,1) | (1,1) | `ADHERENT` | Un compte peut être rattaché à au plus un dossier ; un dossier a au plus un compte |
| `NOTICE` | (1,1) | (0,N) | `EXEMPLAIRE` | Une notice possède 0 à N exemplaires (notice en préparation autorisée) |
| `NOTICE` | (1,1) | (0,N) | `AUTEUR` | N-N avec ordre de signature |
| `NOTICE` | (1,1) | (0,N) | `GENRE` | N-N thématique |
| `EXEMPLAIRE` | (1,1) | (0,N) | `PRET` | 1 → 0,N **historique** ; au plus 1 actif à la fois |
| `ADHERENT` | (1,1) | (0,N) | `PRET` | Un adhérent sans prêt est normal |
| `ADHERENT` | (1,1) | (0,N) | `RESERVATION` | Maximum 3 actives (RM-10) |
| `NOTICE` | (1,1) | (0,N) | `RESERVATION` | File FIFO par `date_demande`, puis `id` |
| `ADHERENT` | (1,1) | (0,N) | `SANCTION` | Une seule active à un instant donné (fenêtre de dates) |
| `ADHERENT` | (1,1) | (0,N) | `NOTIFICATION` | Traçabilité des envois |
| `PRET` | (1,1) | (0,N) | `NOTIFICATION` | J-3, J-1, J+1, J+7, J+15 |
| `NOTICE` | (1,1) | (0,N) | `SUGGESTION_ACQUISITION` | File d'achat |

**Cardinalités qui ne sont pas dans le schéma mais dans les triggers** — parce qu'elles dépendent de paramètres modifiables : quota d'emprunts (RM-04→06), quota de réservations (RM-10), nombre de prolongations (RM-07), plafond de suspension (RM-09).

---

## 6. Règles de gestion portées par la base

| # | Règle | Implémentation | Effet si on la contourne |
| :-: | :--- | :--- | :--- |
| RG-1 | ISBN unique si renseigné | index unique partiel | Doublon refusé |
| RG-2 | Code-barres unique | `UNIQUE` | Doublon refusé |
| RG-3 | Un seul prêt actif par exemplaire | index unique partiel `WHERE statut = 'EN_COURS'` + contrôle explicite | `23505` / message lisible |
| RG-4 | `date_echeance > date_pret` | `CHECK` | Insertion refusée |
| RG-5 | `date_retour ≥ date_pret` | `CHECK` | Insertion refusée |
| RG-6 | Aucune suppression d'une notice liée | trigger `BEFORE DELETE` | Exception `42501` |
| RG-7 | Suppression logique uniquement | triggers sur `adherent`, `notice`, `exemplaire`, `pret`, `sanction`, `notification` | Exception `42501` |
| RG-8 | Une réservation active par couple | index unique partiel | Doublon refusé |
| RG-9 | Clé ISBN valide | fonction `isbn_valide()` en `CHECK` | ISBN faux refusé |
| RG-10 | Journal en ajout seul | trigger `BEFORE UPDATE OR DELETE` | Exception `42501` |
| RG-11 | Sept contrôles d'éligibilité, dans l'ordre | `fn_verifier_eligibilite()` | Message nommant **la** cause |
| RG-12 | Échéance en jours ouvrés | `fn_echeance()` + `jour_fermeture` | Échéance un jour férié impossible |
| RG-13 | Un prêt clôturé ne se rouvre pas | `fn_pret_avant_update()` | Exception `42501` |
| RG-14 | Prolongation interdite si réservation | `fn_prolonger_pret()` (RM-12) | Exception explicite |

---

## 7. Du MCD au MLD

| Élément du MCD | Traduction relationnelle |
| :--- | :--- |
| Entité indépendante | Table, PK `uuid` |
| Association 1-N | FK du côté N (`exemplaire.notice_id`, `pret.adherent_id`…) |
| Association N-N simple | Table d'association, PK composite (`notice_genre`) |
| Association N-N porteuse (`ordre`) | Table d'association + attribut (`notice_auteur`) |
| Association 1-1 | FK + `UNIQUE` (`adherent.utilisateur_id`) |
| Attribut multivalué | Interdit : table dédiée (`notice_genre`) |
| Contrainte de cardinalité conditionnelle | Index unique **partiel** (RG-3, RG-8) ou trigger (quotas) |
| Type fermé | `ENUM` nommé |
| Calcul dérivé | Vue ou fonction, jamais une colonne |

**Choix de clés :** aucun identifiant métier n'est utilisé comme clé primaire. Le numéro de carte, l'ISBN et le code-barres sont **uniques mais pas clés** : ils peuvent être corrigés un jour (carte refaite, ISBN mal saisi à l'import) sans réécrire tout l'historique. Les UUID survivent à une fusion de bases ou à un import d'un autre logiciel.

**Intégrité référentielle :** `ON DELETE RESTRICT` par défaut sur les entités historiques, `CASCADE` uniquement sur les tables d'association pures (`notice_auteur`, `notice_genre`) où la suppression n'efface aucune donnée métier.

---

## 8. Ce qui est calculé — et où

C'est la partie qui distingue ce modèle de `library-manager-app`. Dans le dépôt d'inspiration, un trigger décrémente `Quantidade_Disponivel` à chaque prêt. Si un retour est enregistré deux fois, ou si une écriture échoue à mi-chemin, le compteur est faux **pour toujours**. Ici, il n'y a pas de compteur.

| Question | Réponse | Objet SQL |
| :--- | :--- | :--- |
| Cet exemplaire est-il prêtable ? | statut physique `DISPONIBLE`, aucun prêt ouvert et aucune réservation affectée | `fn_exemplaire_disponible(uuid)` |
| Combien d'exemplaires disponibles ? | comptage à la volée | `vue_notice_disponibilite` |
| Ce prêt est-il en retard ? | `date_echeance < current_date` | `vue_pret.en_retard` |
| De combien de jours ? | `current_date - date_echeance` | `vue_pret.jours_retard` |
| Ce lecteur peut-il emprunter ? | quota, retards, suspension, validité | `vue_adherent_dossier.peut_emprunter` |
| Combien lui reste-t-il de places ? | `quota - prêts en cours` | `vue_adherent_dossier.quota_restant` |
| Est-il suspendu, et jusqu'à quand ? | fenêtre de `sanction` | `fn_suspension_jusqu_au(uuid)` |
| Quelle échéance pour ce prêt ? | durée du type + jours ouvrés | `fn_echeance(uuid, date)` |
| Quels sont les titres les plus empruntés ? | agrégation sur `pret` | `fn_top_notices(début, fin, n)` |
| Faut-il acheter ce titre ? | réservations ≥ 2 et 0 disponible | `fn_generer_suggestions()` |
| Quelle place dans la file ? | classement des demandes actives par date et identifiant | `vue_file_attente.rang` |

**Conséquence sur les performances :** toutes ces lectures passent par des index (`ux_pret_actif_par_exemplaire`, `ix_pret_echeance`, `ix_reservation_file`). À l'échelle du projet (quelques milliers de notices, dizaines de milliers de prêts), le calcul reste instantané. Le tableau de bord, lui, ne lit jamais `pret` en entier : il lit `stat_jour`, alimenté la nuit.

---

## 9. Triggers et fonctions

### 9.1 Trigger par trigger

| Trigger | Moment | Ce qu'il fait |
| :--- | :--- | :--- |
| `trg_10_pret_avant_insert` | BEFORE INSERT `pret` | Calcule l'échéance, exécute les 7 contrôles |
| `trg_15_pret_avant_update` | BEFORE UPDATE `pret` | Interdit de réécrire le passé, valide la clôture |
| `trg_20_pret_horodatage` | BEFORE I/U | `modifie_le` |
| `trg_40_pret_apres_insert` | AFTER INSERT `pret` | Réservation honorée, file servie ; disponibilité calculée depuis le prêt |
| `trg_50_pret_apres_update` | AFTER UPDATE `pret` | Sanction si retard, disponibilité recalculée, file servie |
| `trg_10_reservation_avant_insert` | BEFORE INSERT | Ordre FIFO, quotas (RM-10), validité du dossier |
| `trg_10_journal_append_only` | BEFORE U/D `journal_audit` | Refuse toute modification du journal |
| `trg_40_*_audit` | AFTER I/U/D | Écrit `journal_audit` avec avant / après |
| `trg_30_*_interdire_suppression` | BEFORE DELETE | Force l'archivage logique |
| `trg_10_notice_recherche` | BEFORE I/U `notice` | Remplit le `tsvector` pondéré |
| `trg_20_*_horodatage` | BEFORE I/U | `cree_le` / `modifie_le` |

Les préfixes numériques garantissent l'ordre d'exécution : PostgreSQL déclenche les triggers d'un même événement par ordre alphabétique.

### 9.2 Ce que les triggers ne font pas

- Ils ne calculent **aucun compteur** de disponibilité.
- Ils ne modifient **jamais** une échéance existante quand un paramètre change (exigence `F-ADM-03`).
- Ils ne suppriment rien.
- Ils ne décident pas à la place du bibliothécaire : ils refusent avec un message, ou laissent passer.

### 9.3 Écarts assumés par rapport à `library-manager-app`

| Dépôt | Ce qu'on garde | Ce qu'on ne recopie pas |
| :--- | :--- | :--- |
| `verifica_limite_emprestimos()` | L'idée : quota vérifié en base, pas seulement dans l'API | Le `5` codé en dur → `fn_quota()` + `parametre` |
| `verifica_prazo_devolucao()` | L'idée : bloquer si retard | Le `INTERVAL '30 days'` figé, et la comparaison `Data_Emprestimo` au lieu de l'échéance |
| `verificar_emprestimo_ativo()` | L'idée : un seul prêt par livre et par lecteur | Il vérifie le couple (lecteur, livre), pas l'exemplaire : deux lecteurs peuvent emprunter le même titre, c'est normal |
| `valida_data_devolucao()` | La validation des dates | Rien à redire, la nôtre est en `CHECK` |
| `atualiza_estoque_emprestimo/devolucao()` | — | **Tout** : c'est exactement le compteur qu'on refuse |
| `multa_emprestimo` (amendes en argent) | — | Hors périmètre : on suspend des jours, on n'encaisse pas d'argent |

---

## 10. Machines à états

### 10.1 Exemplaire

Le statut ne décrit que l'état physique : `DISPONIBLE`, `EN_REPARATION`, `EN_TRANSFERT`, `PERDU` ou `RETIRE`. Un prêt ouvert ou une réservation `PRETE` ne modifie pas cette colonne ; ils rendent la copie non disponible par calcul. Ainsi, ni le prêt ni la réservation ne dupliquent leur état dans `exemplaire`.

`fn_exemplaire_disponible` exige le statut physique `DISPONIBLE`, l'absence de prêt `EN_COURS` et l'absence de réservation `PRETE` affectée à l'exemplaire.

### 10.2 Prêt

| Statut | Entrée | Stocké ? |
| :--- | :--- | :--- |
| `EN_COURS` | Création | Oui |
| `TERMINE` | Retour (`fn_enregistrer_retour`) | Oui |
| `PERDU` | Décision du bibliothécaire | Oui |
| `EN_RETARD` | `date_echeance < current_date` | **Non, calculé** |

### 10.3 Réservation

`EN_ATTENTE` → `PRETE` (48 h) → `RETIREE` (devient un prêt) · `EXPIREE` (job horaire) · `ANNULEE` (lecteur ou comptoir). La place affichée est calculée à partir des réservations actives, sans mises à jour en cascade lors d'une sortie de file.

---

## 11. Sécurité, audit, RGPD

- **Mots de passe :** uniquement l'empreinte Argon2id dans `utilisateur.mot_de_passe_hash`. Aucune colonne en clair.
- **Acteur des triggers :** l'API fait `SET LOCAL app.acteur_id = '<uuid>'` ; `fn_acteur_courant()` le lit pour renseigner `journal_audit.acteur_id`.
- **Journal :** `INSERT` seulement. Un trigger refuse `UPDATE` et `DELETE`, et l'annexe A du script révoque ces droits au rôle applicatif (ceinture et bretelles).
- **RGPD :** `fn_anonymiser_adherents()` efface l'identité des dossiers dormants depuis 3 ans (nom, prénom, e-mail, téléphone, filière), conserve l'`id` et tout l'historique de prêt. Les compteurs statistiques restent justes, le nom disparaît.
- **Minimisation :** ni date de naissance, ni photo, ni adresse postale. Ces données ne servent à aucune fonctionnalité du cahier des charges.

---

## 12. Limites connues et points ouverts

| Sujet | État | Piste |
| :--- | :--- | :--- |
| Tests automatisés | Le script a été exécuté de bout en bout sur un PostgreSQL embarqué : 34 vérifications (prêt, échéance ouvrée, quota, retard, sanction, réservation, RM-12, RM-19, RGPD, KPI), toutes passées | Ajouter un `database/tests.sql` rejouable en CI |
| Recherche par auteur | Le `tsvector` ne couvre que `notice` | Vue de recherche joignant `auteur`, ou colonne dénormalisée alimentée par trigger |
| Concurrence | Le contrôle de quota n'est pas verrouillé sur la ligne `adherent` | `SELECT … FOR UPDATE` dans `fn_verifier_eligibilite()` si le débit l'exige |
| Partitionnement de `pret` | Non nécessaire à cette échelle | Partition par année si > 1 M de lignes |
| Années valides | `CHECK` figé à 2100 | Contrainte en trigger pour lire l'année courante |
| RM-18 et RM-19 | Portées par le schéma (statut, index unique) et non par `parametre` | Assumé : ce ne sont pas des valeurs que l'administrateur doit changer |
