# Fonctionnalités du site Bibliothèque UCT

> **État au 10 décembre 2026 : le site n'est pas encore développé.** Ce document décrit ce que
> l'application devra faire selon le cahier des charges, et non des fonctions déjà disponibles
> dans une interface. Le dépôt contient les documents de conception et le script de base de
> données, mais pas encore l'API ni le frontend.

## En bref : qu'est-ce qui fonctionne aujourd'hui ?

| Élément | État actuel |
| :--- | :--- |
| Cahier des charges et règles métier | Conçus et documentés |
| MCD / modèle des données | Documenté dans [`MCD.md`](MCD.md) |
| Schéma PostgreSQL | Script présent dans [`database/schema.sql`](database/schema.sql) |
| Site web, API et écrans | **Pas encore développés** |
| Connexion à une base en production | **Non disponible** |
| Fonctions utilisables par un lecteur ou un bibliothécaire | **Aucune pour le moment** |

Le schéma SQL définit des contraintes et des fonctions pour la base lorsqu'il est installé dans
PostgreSQL. Cela ne crée pas à lui seul un site : il manque l'API qui appelle la base, les
traitements planifiés et l'interface utilisée par les différents profils. Les exigences ci-dessous
sont donc des capacités **prévues**, et ne doivent pas être présentées comme déjà opérationnelles.

## Profils prévus

| Profil | Capacités prévues |
| :--- | :--- |
| **Invité** | Parcourir le catalogue public et consulter les disponibilités. |
| **Lecteur** | Consulter son dossier, ses prêts, réservations, échéances et historique ; réserver, prolonger un prêt autorisé et gérer ses préférences. |
| **Bibliothécaire** | Gérer le catalogue et les adhérents ; enregistrer prêts et retours ; consulter les retards et effectuer les opérations quotidiennes. |
| **Administrateur** | Gérer les comptes et rôles, les paramètres métier, l'audit, les sauvegardes et les exports autorisés. |

Les autorisations doivent être vérifiées côté serveur à chaque requête (`NF-SEC-02`), et pas
uniquement masquées dans l'interface. Un lecteur ne peut consulter que son propre dossier.

## Fonctionnalités prévues

Les priorités correspondent au cahier des charges : **MUST** = indispensable pour la v1 ;
**SHOULD** = souhaité pour la v1 ; **COULD** = envisagé pour une version ultérieure ;
**WON'T** = hors périmètre v1.

### Catalogue — `F-CAT`

| ID | Capacité prévue | Priorité |
| :--- | :--- | :--- |
| `F-CAT-01` | Créer une notice avec les informations du livre, ses auteurs, genres et sa couverture. | MUST |
| `F-CAT-02` | Valider le format et la clé ISBN, et empêcher les doublons. | MUST |
| `F-CAT-03` | Rattacher plusieurs exemplaires physiques à une notice et leur attribuer un code d’exemplaire unique, imprimable en code-barres. | MUST |
| `F-CAT-04` | Rechercher par titre, auteur, ISBN, cote ou résumé, sans sensibilité aux accents et à la casse. | MUST |
| `F-CAT-05` | Filtrer et trier par genre, langue, disponibilité, année, rayon ou popularité. | MUST |
| `F-CAT-06` | Modifier une notice sans réécrire l'historique des prêts. | MUST |
| `F-CAT-07` | Archiver une notice ; empêcher l'archivage si un exemplaire est prêté ou réservé. | MUST |
| `F-CAT-08` | Gérer les auteurs et retrouver les œuvres d'un auteur. | SHOULD |
| `F-CAT-09` | Voir le statut, l'état physique et la localisation de chaque exemplaire. | MUST |
| `F-CAT-10` | Déclarer un exemplaire perdu ou retiré en conservant son historique. | SHOULD |
| `F-CAT-11` | Consulter l'historique des modifications d'une notice. | COULD |

### Adhérents — `F-ADH`

| ID | Capacité prévue | Priorité |
| :--- | :--- | :--- |
| `F-ADH-01` | Inscrire un adhérent et générer un numéro de carte unique. | MUST |
| `F-ADH-02` | Retrouver un adhérent par nom, e-mail ou scan de carte. | MUST |
| `F-ADH-03` | Consulter sur un écran ses prêts, retards, réservations, quota et suspension. | MUST |
| `F-ADH-04` | Modifier ses coordonnées, son type d'adhésion ou sa date de validité. | MUST |
| `F-ADH-05` | Désactiver un dossier sans supprimer les prêts en cours ni l'historique. | MUST |
| `F-ADH-06` | Renouveler l'adhésion et notifier les échéances de validité. | SHOULD |
| `F-ADH-07` | Gérer les suspensions automatiques ou manuelles avec leur motif et leurs dates. | MUST |
| `F-ADH-08` | Désactiver un dossier en conservant ses coordonnées et son historique pour les besoins autorisés. | MUST |
| `F-ADH-09` | Importer des adhérents depuis un fichier CSV et obtenir un rapport des résultats. | SHOULD |
| `F-ADH-10` | Générer une carte imprimable avec QR code. | COULD |

### Prêts et retours — `F-CIR`

| ID | Capacité prévue | Priorité |
| :--- | :--- | :--- |
| `F-CIR-01` | Enregistrer un prêt en scannant la carte de l'adhérent puis le code-barres de l'exemplaire. | MUST |
| `F-CIR-02` | Vérifier l'éligibilité et afficher la cause précise d'un refus. | MUST |
| `F-CIR-03` | Calculer l'échéance selon le type d'adhérent, les paramètres et les jours de fermeture. | MUST |
| `F-CIR-04` | Enregistrer un retour à partir du code de l’exemplaire lu sur son étiquette ou saisi au comptoir. | MUST |
| `F-CIR-05` | Prolonger un prêt dans les limites prévues et refuser si une réservation l'interdit. | MUST |
| `F-CIR-06` | Afficher si un prêt est en cours, terminé ou en retard ; le retard est calculé, non stocké. | MUST |
| `F-CIR-07` | Consulter la liste des retards, triée par ancienneté. | MUST |
| `F-CIR-08` | Enregistrer des prêts en lot pour une rentrée ou une opération collective. | SHOULD |
| `F-CIR-09` | Déclarer une perte et appliquer les conséquences prévues. | SHOULD |
| `F-CIR-10` | Prêt entre bibliothèques. | WON'T |
| `F-CIR-11` | Envoyer un ticket de prêt avec sa date d'échéance. | SHOULD |

Les contrôles de prêt doivent respecter cet ordre (`F-CIR-02`, `RM-01` à `RM-08`) : dossier
actif, adhésion valide, absence de suspension, quota non atteint, absence de retard bloquant,
exemplaire disponible, puis absence de prêt déjà ouvert sur cet exemplaire.

### Réservations — `F-RES`

| ID | Capacité prévue | Priorité |
| :--- | :--- | :--- |
| `F-RES-01` | Réserver une notice indisponible et rejoindre une file d'attente FIFO. | MUST |
| `F-RES-02` | Avertir le premier lecteur de la file lorsqu'un exemplaire est disponible et le garder 48 h. | MUST |
| `F-RES-03` | Expirer une réservation non retirée et servir le lecteur suivant. | MUST |
| `F-RES-04` | Annuler une réservation depuis le compte lecteur ou par un bibliothécaire. | MUST |
| `F-RES-05` | Afficher le rang dans la file et une date estimée. | SHOULD |
| `F-RES-06` | Estimer la date de retour d'après les prêts en cours. | COULD |

### Notifications — `F-NOT`

| ID | Capacité prévue | Priorité |
| :--- | :--- | :--- |
| `F-NOT-01` | Envoyer des alertes avant échéance (J-3 et J-1). | MUST |
| `F-NOT-02` | Envoyer des relances de retard (J+1, J+7 et J+15). | MUST |
| `F-NOT-03` | Prévenir qu'un ouvrage réservé est disponible et envoyer un rappel avant expiration. | MUST |
| `F-NOT-04` | Avertir avant l'expiration d'une adhésion (J-30 et J-7). | MUST |
| `F-NOT-05` | Fournir un centre de notifications dans le portail lecteur. | SHOULD |
| `F-NOT-06` | Gérer les préférences de canal et la désinscription des rappels non essentiels. | MUST |
| `F-NOT-07` | Tracer le destinataire, le type, le statut et la date d'envoi. | MUST |
| `F-NOT-08` | Regrouper les messages dans un digest pour limiter les envois. | SHOULD |
| `F-NOT-09` | Permettre de personnaliser les modèles de notification. | COULD |

### Portail lecteur — `F-LEC`

| ID | Capacité prévue | Priorité |
| :--- | :--- | :--- |
| `F-LEC-01` | Voir son type d'adhésion, son quota, sa validité et une éventuelle suspension. | MUST |
| `F-LEC-02` | Voir ses prêts, les échéances et les prolongations possibles. | MUST |
| `F-LEC-03` | Voir ses réservations, son rang et la date limite de retrait. | MUST |
| `F-LEC-04` | Consulter et exporter son historique paginé. | MUST |
| `F-LEC-05` | Régler ses préférences de notifications. | MUST |
| `F-LEC-06` | Rechercher dans le catalogue sans se connecter. | MUST |
| `F-LEC-07` | Réinitialiser son mot de passe via un lien à usage unique et à durée limitée. | MUST |
| `F-LEC-08` | Consulter un carnet de lecture et des suggestions. | SHOULD |
| `F-LEC-09` | Ajouter ou retirer un livre avec le cœur de sa couverture et retrouver ses favoris privés sans devoir emprunter ni réserver. | SHOULD |

### Statistiques — `F-STA`

| ID | Capacité prévue | Priorité |
| :--- | :--- | :--- |
| `F-STA-01` | Consulter les indicateurs clés de la bibliothèque. | MUST |
| `F-STA-02` | Classer les titres les plus empruntés par période et afficher le top 10 du mois. | MUST |
| `F-STA-03` | Comparer les emprunts selon le type d'adhérent et le genre. | MUST |
| `F-STA-04` | Suivre les prêts par jour, semaine ou mois et comparer avec l'année précédente. | MUST |
| `F-STA-05` | Choisir une période prédéfinie ou personnalisée. | MUST |
| `F-STA-06` | Présenter les indicateurs sous forme de graphiques lisibles et légendés. | MUST |
| `F-STA-07` | Exporter les rapports en CSV ou PDF. | SHOULD |
| `F-STA-08` | Analyser la rotation par rayon et repérer les rayons peu utilisés. | SHOULD |
| `F-STA-09` | Envoyer un rapport mensuel à l'administrateur. | COULD |
| `F-STA-10` | Comparer deux périodes, par exemple ce mois-ci et l'année précédente. | COULD |

### Administration — `F-ADM`

| ID | Capacité prévue | Priorité |
| :--- | :--- | :--- |
| `F-ADM-01` | Créer, désactiver et réinitialiser les comptes du personnel. | MUST |
| `F-ADM-02` | Attribuer les rôles et contrôler les permissions côté serveur. | MUST |
| `F-ADM-03` | Modifier les paramètres métier avec un aperçu de l'impact sur les nouveaux prêts. | MUST |
| `F-ADM-04` | Consulter un journal d'audit filtrable et non modifiable. | MUST |
| `F-ADM-05` | Déclencher une sauvegarde et un export complet. | SHOULD |
| `F-ADM-06` | Voir l'état de santé du site, de la base, des traitements et des sauvegardes. | SHOULD |
| `F-ADM-07` | Gérer le calendrier des jours fériés et fermetures. | SHOULD |
| `F-ADM-08` | Réinitialiser un jeu de démonstration réaliste en développement uniquement. | MUST (dev) |

### Import et interopérabilité — `F-INT`

| ID | Capacité prévue | Priorité |
| :--- | :--- | :--- |
| `F-INT-01` | Importer le catalogue depuis CSV/Excel avec simulation avant écriture. | SHOULD |
| `F-INT-02` | Préremplir une notice à partir de son ISBN. | SHOULD |
| `F-INT-03` | Exporter notices, prêts ou retards en CSV compatible avec Excel en français. | SHOULD |
| `F-INT-04` | Importer des adhérents depuis un fichier de la scolarité. | SHOULD |
| `F-INT-05` | Exposer une API de lecture du catalogue. | COULD |
| `F-INT-06` | Échanger des données au format MARC / OAI-PMH. | WON'T |

Les imports prévus doivent être transactionnels, réutilisables sans créer de doublons, détecter
l'encodage du fichier et produire un rapport des lignes acceptées ou rejetées.

### Idées différenciantes — `F-INN`

| ID | Capacité envisagée | Priorité |
| :--- | :--- | :--- |
| `F-INN-01` | Guichet « Scan & Go » par scan de carte et d'exemplaire. | SHOULD |
| `F-INN-02` | Borne d'auto-prêt sur tablette. | COULD |
| `F-INN-03` | Suggérer l'achat d'exemplaires quand la demande dépasse l'offre. | SHOULD |
| `F-INN-04` | Recommander des livres associés par co-emprunt. | COULD |
| `F-INN-05` | Mesurer la santé du fonds et repérer les notices jamais empruntées. | SHOULD |
| `F-INN-06` | Aider à localiser un livre avec un plan interactif. | COULD |
| `F-INN-07` | Continuer certains prêts et retours hors ligne puis les synchroniser. | COULD |
| `F-INN-08` | Visualiser les heures et jours d'affluence. | SHOULD |
| `F-INN-09` | Rechercher dans le catalogue en langage naturel. | COULD |
| `F-INN-10` | Avec son accord, suggérer au lecteur des livres du même auteur ou genre que ses favoris, emprunts et réservations non annulées. | SHOULD |
| `F-INN-11` | Regrouper les notifications dans un e-mail hebdomadaire. | SHOULD |
| `F-INN-12` | Repérer des retards ou pertes récurrents. | COULD |

## Ce que la base de données apporte

Le [MCD Merise](MCD_UCT_Merise.svg) décrit **14 entités et 20 associations**. Les associations Signer, Classer et Aimer deviennent des tables de liaison dans le MLD. Ses **17 tables** se répartissent en trois familles.

- **Catalogue :** `notice`, `exemplaire`, `auteur`, `notice_auteur`, `genre`, `notice_genre`.
- **Usagers et opérations :** `utilisateur`, `adherent`, `favori`, `pret`, `reservation`, `sanction`,
  `notification`.
- **Pilotage :** `parametre`, `journal_audit`, `jour_fermeture`,
  `suggestion_acquisition`.

Le modèle sépare une **notice** (l'œuvre recherchée) de chaque **exemplaire** physique (l'objet
scanné et prêté). Il prévoit ainsi plusieurs exemplaires d'un même titre et leur disponibilité
individuelle.

Le schéma SQL présent dans le dépôt prévoit notamment :

- des identifiants uniques pour les ISBN et codes-barres, ainsi qu'un seul prêt actif par
  exemplaire ;
- le contrôle d'éligibilité, des quotas, des durées et des échéances calculés à partir des
  paramètres et jours de fermeture (`RM-01` à `RM-13`) ;
- une file de réservation, son rang, son expiration et le passage au lecteur suivant
  (`RM-10` à `RM-12`) ;
- le calcul de la disponibilité et des retards, plutôt que des compteurs ou statuts qui pourraient
  devenir incohérents ;
- l’historique des opérations, l’archivage logique et la politique de conservation définie par l’établissement
  (`RM-17`, `F-ADM-04`) ;
- le calcul des séries et cumuls sur demande, par période et sans stockage quotidien.

Le fichier `database/schema.sql` contient également des fonctions SQL pour certaines opérations,
comme vérifier l'éligibilité, calculer une échéance, enregistrer un retour, prolonger un prêt,
expirer des réservations, préparer des alertes et calculer des statistiques. **La présence de ces
fonctions ne signifie pas que les tâches planifiées ou les notifications sont actuellement
exécutées** : l'application et son ordonnanceur restent à construire.

## Exigences non fonctionnelles

Ces exigences décrivent la qualité et les limites attendues du futur site. Elles ne sont pas des
résultats déjà mesurés.

| Domaine | Identifiants | Ce qui est attendu |
| :--- | :--- | :--- |
| **Sécurité** | `NF-SEC-01` à `NF-SEC-09` | Mots de passe hachés Argon2id, RBAC côté serveur, sessions JWT révocables, protections OWASP, HTTPS, secrets hors Git, limitation de débit et absence de données personnelles dans les logs. |
| **Ergonomie et accessibilité** | `NF-ERG-01` à `NF-ERG-09` | Interface responsive de 320 à 2560 px, opérations au comptoir sans souris, RGAA 4.1 AA, erreurs explicites, prise en main rapide, français avec anglais préparé, thèmes clair/sombre et confirmation des actions irréversibles. |
| **Performance** | `NF-PERF-01` à `NF-PERF-07` | Recherche P95 < 300 ms sur 100 000 notices, tableau de bord < 1,5 s, transaction de prêt < 500 ms, Lighthouse ≥ 90, listes paginées, pas de requêtes N+1, test de charge de 50 utilisateurs avec P95 < 1 s. |
| **Disponibilité et traçabilité** | `NF-DIS-01` à `NF-DIS-05` | Sauvegarde quotidienne chiffrée (RPO ≤ 24 h), restauration testée (RTO ≤ 4 h), audit immuable, logs structurés et endpoint de santé, migrations versionnées et testées. |
| **RGPD** | `NF-RGPD-01` à `NF-RGPD-05` | Minimisation des données, durées de conservation documentées, accès et rectification, consentement aux notifications non transactionnelles et registre des traitements. |
| **Maintenabilité** | `NF-MNT-01` à `NF-MNT-07` | Documentation OpenAPI, dictionnaire de données, décisions d'architecture, guide utilisateur, lint et formatage, couverture ≥ 70 % du métier et ≥ 50 % globale, CI avec lint/typecheck/tests/build. |

## Hors périmètre de la v1

Les éléments suivants ne sont pas promis pour la première version : paiement d'amendes en ligne,
prêt entre bibliothèques, application mobile native, gestion des périodiques, OCR de couverture et
vote communautaire. Une PWA responsive est prévue plutôt qu'une application native. Les fonctions
marquées **COULD** sont également des pistes ultérieures, pas un engagement d'inclusion dans la v1.

## Documents de référence

- [`CAHIER_DES_CHARGES.md`](CAHIER_DES_CHARGES.md) : périmètre et rôles (§2–4), fonctionnalités
  (§7), règles métier (§8), traitements et données (§11–13), besoins non fonctionnels (§16),
  état du projet et priorités (§17).
- [`MCD.md`](MCD.md) : entités, relations, contraintes et calculs portés par la base.
- [`database/schema.sql`](database/schema.sql) : schéma PostgreSQL et fonctions prévues.
- [`references/README.md`](references/README.md) : index des dépôts d'inspiration. Ces références
  ne décrivent pas des fonctions déjà intégrées au site et ne remplacent pas le cahier des charges.
