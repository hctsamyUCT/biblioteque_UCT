# Bibliothèque UCT · Schémas de la base par parcours

**Pour présenter une action au professeur, ouvre la fiche correspondante.** Elle montre qui déclenche l’action, les tables et colonnes que le système lit, puis les lignes qu’il crée ou modifie. Les exemples reprennent Lina et les mêmes codes que le [guide des 17 tables](GUIDE_BASE_DE_DONNEES.md). Le [MCD général](MCD.md#3-diagramme-global) montre les associations entre les entités. Les schémas ci-dessous servent à suivre ce qui se passe dans le temps.

| Si on te demande… | Ouvre ce schéma |
|---|---|
| Comment créer le dossier et envoyer le lien à Lina ? | [01. Inscription et activation](#01-inscription-et-activation) |
| Comment enregistrer ou importer un livre et ses copies ? | [02. Catalogue et import](#02-catalogue-et-import) |
| Que se passe-t-il quand le bibliothécaire scanne un livre ? | [03. Enregistrer et afficher un prêt](#03-enregistrer-et-afficher-un-prêt) |
| Qui change la date si Lina prolonge son prêt ? | [04. Prolonger un prêt](#04-prolonger-un-prêt) |
| Comment savoir quelle copie sera donnée à Lina ? | [05. Réserver et retirer une copie](#05-réserver-et-retirer-une-copie) |
| Quand une sanction se crée-t-elle ? | [06. Retour retard et perte](#06-retour-retard-et-perte) |
| Qu’est-ce qui déclenche et envoie un e-mail ? | [07. Notifications et e-mails](#07-notifications-et-e-mails) |
| Où retrouver les changements de règle, d’adhésion ou de calendrier ? | [08. Réglages adhésion et audit](#08-réglages-adhésion-et-audit) |
| Pourquoi une commande ne crée-t-elle pas tout de suite une copie ? | [09. Suggestion d’achat et réception](#09-suggestion-dachat-et-réception) |
| Quelles tables produisent les chiffres du graphique ? | [10. Statistiques et graphiques](#10-statistiques-et-graphiques) |
| Comment fonctionne le cœur sur une couverture ? | [11. Favoris et suggestions](#11-favoris-et-suggestions) |

**Comment lire les fiches.** **Lire** signifie chercher une valeur existante. **Créer** ajoute une ligne. **Modifier** complète une ligne déjà enregistrée. Une flèche indique l’ordre ou le lien suivi. `A17`, `P81` ou `E03` sont des raccourcis pour les identifiants internes. `EX-0003` est le code lisible sur une copie. Les colonnes indiquées sont celles utiles au parcours. Les champs techniques communs, comme les dates internes de création ou de modification, sont détaillés dans le [guide des tables](GUIDE_BASE_DE_DONNEES.md).

**État du projet.** « SQL actuel » signifie que le mécanisme existe dans `database/schema.sql`. « Application prévue » signifie que le formulaire, le contrôle du compte, la planification ou l’envoi restent à brancher. Dans les schémas, une flèche pointillée marque une étape applicative à raccorder. [Script PostgreSQL](database/schema.sql) · [Cahier des charges](CAHIER_DES_CHARGES.md)

## 01. Inscription et activation

**Situation.** Lina présente sa carte étudiante. Le bibliothécaire découvre qu’elle n’a pas encore de dossier. Il saisit une seule adresse e-mail. La bibliothèque lui attribue `C-2026-0142`. Le dossier `A17` lui permet d’emprunter au comptoir pendant que son compte `U17` attend l’activation.

```mermaid
flowchart LR
    A["Bibliothécaire connecté<br/>Saisie au comptoir ou lot d’import validé"] -.-> B["Créer le dossier A17<br/>adherent.numero_carte et date_validite"]
    B -.-> C["Créer et relier le compte U17<br/>adherent.utilisateur_id"]
    C -.-> D["Envoyer le lien d’activation<br/>à l’adresse donnée par Lina"]
    D -.-> E["Lina ouvre le lien et choisit son mot de passe"]
    B --> F["Le dossier peut déjà servir au prêt"]
```

| Table | Colonnes utilisées | Ce qui se passe |
|---|---|---|
| `utilisateur` | `id`, `role`, `statut` | **Lire** dans le parcours serveur qui est connecté et qui peut inscrire Lina. Le rôle du bibliothécaire ne dépend pas d’un dossier d’emprunt. |
| `adherent` | `id`, `nom`, `prenom`, `email`, `type`, `telephone`, `filiere`, `date_inscription`, `date_validite`, `numero_carte`, `statut`, `utilisateur_id` | **Créer** le dossier `A17`. Le téléphone et la filière peuvent rester vides. Le serveur doit maintenir le lien et la même adresse dans les deux tables. |
| `utilisateur` | `id`, `email`, `role`, `statut`, `mot_de_passe_hash` | **Créer** le compte lecteur et **modifier** l’accès à l’activation dans le parcours prévu. Le mot de passe est stocké sous une forme protégée après son choix. |
| `journal_audit` | `acteur_id`, `action`, `entite`, `entite_id`, `valeur_apres` | **Créer** automatiquement une trace quand la ligne `adherent` est créée. Le serveur doit transmettre le compte du personnel pour remplir `acteur_id`. |

**SQL actuel et application prévue.** Le lien `adherent.utilisateur_id` existe et peut être vide. Le numéro de bibliothèque est unique mais sa génération relève du serveur. L’inscription avec création des deux lignes ensemble et l’envoi après validation de l’enregistrement restent à intégrer. Le script ne contient ni table de lien d’activation ni type d’e-mail distinct pour l’activation, même si `BIENVENUE` existe. Il impose aujourd’hui une valeur dans `mot_de_passe_hash` et ne définit pas la création d’un compte en attente. L’import de la scolarité devra signaler les dossiers créés, ignorés et rejetés. [F-ADH-01, F-ADH-09](CAHIER_DES_CHARGES.md#L292) · [F-INT-04](CAHIER_DES_CHARGES.md#L461) · [Tables des comptes et adhérents](database/schema.sql#L139)

**À dire à l’oral.** « Le dossier sert à emprunter. Le compte sert à se connecter. On rattache les deux pour que Lina retrouve les prêts enregistrés au comptoir. »

## 02. Catalogue et import

**Situation.** Deux lignes du fichier désignent la même édition des *Misérables*, avec les codes `EX-0001` et `EX-0002`. On retrouve ou crée **une notice** et on ajoute **deux copies physiques**. En simulation, le serveur montre les doublons et les erreurs avant écriture.

```mermaid
flowchart LR
    I["CSV, Excel ou fiche ISBN"] -.-> A["Vérifier l’édition et les codes<br/>Le personnel confirme le résultat"]
    A -.-> N["notice N42<br/>Une fiche pour l’édition"]
    N --> E["exemplaire<br/>Une ligne par copie physique"]
    N --> AU["notice_auteur → auteur<br/>Victor Hugo"]
    N --> G["notice_genre → genre<br/>Roman et Historique"]
```

| Table | Colonnes utilisées | Ce qui se passe |
|---|---|---|
| `notice` | `id`, `isbn`, `titre`, `sous_titre`, `editeur`, `annee`, `langue`, `resume`, `cote`, `couverture_url`, `statut` | **Lire** la fiche existante ou **créer** la fiche commune à toutes les copies. PostgreSQL prépare `recherche` à partir des champs prévus. |
| `exemplaire` | `id`, `notice_id`, `code_exemplaire`, `localisation`, `statut`, `etat`, `prix`, `date_acquisition` | **Créer** une ligne pour chaque copie. `notice_id` relie `E01` et `E02` à `N42`. Le prix peut rester vide. |
| `auteur` et `notice_auteur` | `auteur.id`, `auteur.nom`, `auteur.prenom`, `notice_auteur.notice_id`, `notice_auteur.auteur_id`, `notice_auteur.ordre` | **Lire ou créer** la fiche auteur, puis **créer** son lien vers la notice. |
| `genre` et `notice_genre` | `genre.id`, `genre.libelle`, `notice_genre.notice_id`, `notice_genre.genre_id` | **Lire** les genres choisis, puis **créer** une association par choix. |

**SQL actuel et application prévue.** Les liens et l’unicité existent, tout comme la préparation du champ de recherche. Les écrans, la simulation d’import, la recherche par ISBN et les filtres restent à intégrer. Une recherche de catalogue peut suivre `notice_auteur` et `notice_genre` et calculer la disponibilité à partir des copies, des prêts et des réservations. Un prêt ne décrémente aucun compteur de stock. [F-CAT-01 à F-CAT-05](CAHIER_DES_CHARGES.md#L280) · [F-INT-01 et F-INT-02](CAHIER_DES_CHARGES.md#L458) · [Recherche calculée](database/schema.sql#L1496)

**À dire à l’oral.** « Une notice décrit l’édition. Chaque ligne d’exemplaire décrit un livre que je peux scanner. Les deux tables de liens permettent plusieurs auteurs ou genres sans dupliquer les noms. »

## 03. Enregistrer et afficher un prêt

**Situation.** Le bibliothécaire ouvre le dossier `A17` de Lina et scanne `EX-0101`. La base retrouve la copie `E10` de *Notre-Dame de Paris*. Si les contrôles passent, elle crée `P81`.

```mermaid
flowchart LR
    S["Ouvrir A17 et scanner EX-0101"] -.-> C["Lire le dossier et la copie<br/>Vérifier quota, retard, sanction et disponibilité"]
    C -->|Refus| F["Aucune ligne de prêt ajoutée"]
    C -->|Accord| H["Calculer l’échéance<br/>parametre et jour_fermeture"]
    H --> P["pret P81<br/>A17, E10, date de départ et date limite"]
    P --> J["journal_audit<br/>Trace de création"]
    P -.-> V["Mes emprunts<br/>Dossier → prêt → copie → notice"]
```

| Table | Colonnes utilisées | Ce qui se passe |
|---|---|---|
| `adherent` et `exemplaire` | `adherent.id`, `adherent.numero_carte`, `adherent.type`, `adherent.statut`, `adherent.date_validite`, `exemplaire.id`, `exemplaire.code_exemplaire`, `exemplaire.statut` | **Retrouver** le bon dossier et la bonne copie. Vérifier la validité du dossier et l’état de la copie. |
| `pret`, `reservation`, `sanction` | `pret.adherent_id`, `pret.exemplaire_id`, `pret.statut`, `pret.date_echeance`, `reservation.exemplaire_id`, `reservation.adherent_id`, `reservation.statut`, `sanction.adherent_id`, `sanction.date_debut`, `sanction.date_fin` | **Lire** les prêts en cours, les retards, les copies mises de côté et les suspensions applicables. |
| `parametre` et `jour_fermeture` | `parametre.cle`, `parametre.valeur`, `jour_fermeture.jour` | **Lire** le plafond, la durée de prêt et les jours de fermeture. Si Lina a deux prêts et que son quota est trois, une place reste. |
| `pret` | `id`, `adherent_id`, `exemplaire_id`, `agent_id`, `date_pret`, `date_echeance`, `date_retour`, `nb_prolongations`, `statut` | **Créer** `P81`, avec retour vide, compteur à zéro et statut `EN_COURS`. `agent_id` peut garder le compte qui enregistre le départ. La disponibilité se recalcule sans modifier le statut physique de la copie. |
| `journal_audit` | `action`, `entite`, `entite_id`, `acteur_id`, `valeur_apres` | **Créer** la trace `CREATION` du prêt. |
| `utilisateur`, `adherent`, `pret`, `exemplaire`, `notice` | `utilisateur.id`, `adherent.utilisateur_id`, `pret.adherent_id`, `pret.exemplaire_id`, `exemplaire.notice_id`, `notice.titre` | **Lire** le titre et le prêt pour *Mes emprunts*. Le serveur doit partir du compte authentifié et refuser l’accès au dossier d’un autre lecteur. |

**SQL actuel et application prévue.** Les contrôles et les déclencheurs du prêt existent. Le script calcule l’échéance si elle n’est pas fournie. Lorsque la copie retirée est liée à une réservation active du lecteur pour cette notice, le script sait aussi passer cette demande à `RETIREE`. [F-CIR-01 à F-CIR-03](CAHIER_DES_CHARGES.md#L325) · [Contrôles SQL](database/schema.sql#L753) · [Effets après création](database/schema.sql#L872)

**À dire à l’oral.** « Ouvrir le dossier dit qui emprunte. Scanner le code dit quelle copie sort. C’est la ligne de prêt qui garde le lien entre les deux. »

## 04. Prolonger un prêt

**Situation.** Le 3 décembre, Lina demande à prolonger `P81`. Avec le calendrier de l’exemple, l’échéance passe du 21 au 31 décembre. Le prêt reste le même.

```mermaid
flowchart LR
    A["Lina clique sur Prolonger pour P81"] -.-> B["Vérifier que le prêt lui appartient"]
    B --> C["Contrôler le prêt, le compteur et la file de la notice"]
    C -->|Refus| F["Échéance et compteur inchangés"]
    C -->|Accord| H["Ajouter la durée d’après les jours ouverts"]
    H --> Z["Modifier P81<br/>Nouvelle échéance et compteur à 1"]
```

| Table | Colonnes utilisées | Ce qui se passe |
|---|---|---|
| `pret` | `id`, `adherent_id`, `exemplaire_id`, `statut`, `date_echeance`, `nb_prolongations` | **Lire** le prêt et son compteur. **Modifier** l’échéance et augmenter le compteur de un seulement si la demande passe. |
| `exemplaire` et `reservation` | `exemplaire.id`, `exemplaire.notice_id`, `reservation.notice_id`, `reservation.statut` | **Lire** les demandes de cette édition. Le réglage actuel peut bloquer la prolongation si une demande est `EN_ATTENTE` ou `PRETE`. |
| `parametre` et `jour_fermeture` | `parametre.cle`, `parametre.valeur`, `jour_fermeture.jour` | **Lire** le plafond et la durée de prolongation ainsi que le calendrier. |
| `journal_audit` | `entite_id`, `action`, `valeur_avant`, `valeur_apres` | **Créer** une trace de la modification du prêt. |

**SQL actuel et application prévue.** `fn_prolonger_pret` applique les contrôles. Le serveur doit encore autoriser la demande du bon lecteur ou du personnel. Le script compte les jours ouverts, ce qui peut donner un résultat différent d’un calcul en jours calendaires suivi d’un report. [F-CIR-05, RM-07 et RM-12](CAHIER_DES_CHARGES.md#L329) · [Fonction de prolongation](database/schema.sql#L997)

## 05. Réserver et retirer une copie

**Situation.** Le 14 décembre, toutes les copies des *Misérables* sont empruntées. Lina demande une copie de l’édition `N42`. Elle ne choisit aucun code de copie. Quand `EX-0003` revient le 22 décembre à 10 h, elle est première dans la file et le système peut mettre cette copie de côté jusqu’au 24 à 10 h.

```mermaid
flowchart TD
    A["Lina sélectionne la notice N42"] -.-> B["Créer R21 · EN_ATTENTE<br/>Dossier A17, notice N42, aucune copie"]
    B -->|La première copie prêtable est attribuée| C["R21 · PRETE<br/>E03 et limite de retrait"]
    C --> M["Créer une notification de disponibilité"]
    C -->|Le bibliothécaire lui remet la copie| D["Créer le prêt P83<br/>Faire passer R21 à RETIREE"]
    C -->|Délai dépassé lors du contrôle| E["EXPIREE<br/>Réexaminer la file"]
    B -.->|Annulation| F["ANNULEE<br/>Réexaminer la file"]
    C -.->|Annulation| F
```

| Table | Colonnes utilisées | Ce qui se passe |
|---|---|---|
| `adherent`, `notice`, `sanction` | `adherent.id`, `adherent.statut`, `adherent.date_validite`, `notice.id`, `sanction.adherent_id`, `sanction.date_debut`, `sanction.date_fin` | **Lire** à qui et à quel titre rattacher la demande et vérifier l’éligibilité. |
| `reservation` | `id`, `notice_id`, `adherent_id`, `date_demande`, `statut`, `exemplaire_id`, `date_expiration` | **Créer** `R21` sans copie ni délai de retrait. **Lire** la file par date de demande puis identifiant. **Modifier** la ligne quand une copie est attribuée, retirée, expirée ou annulée. |
| `exemplaire` et `pret` | `exemplaire.id`, `exemplaire.notice_id`, `exemplaire.statut`, `pret.exemplaire_id`, `pret.statut` | **Lire** les copies prêtables et les prêts ouverts. Au retrait, **créer** le prêt du lecteur. |
| `parametre` | `cle`, `valeur` | **Lire** le quota de réservations et le délai de retrait, initialement 48 h. |
| `notification` | `adherent_id`, `contenu`, `type`, `canal`, `statut_envoi` | **Créer** un message `RESERVATION_DISPONIBLE` à l’attribution. |

**SQL actuel et application prévue.** Le SQL vérifie le dossier et protège contre une deuxième réservation active du même lecteur sur la même édition. La base refuse aussi un titre disponible ou une copie d’une autre notice. L’expiration et l’annulation relancent la file. Le serveur doit encore programmer le passage horaire, autoriser les annulations et servir la file à la réception de nouvelles copies. La position dans la file se calcule, elle n’est pas rangée dans une colonne. [F-RES-01 à F-RES-05](CAHIER_DES_CHARGES.md#L349) · [Attribution et expiration](database/schema.sql#L1127)

## 06. Retour retard et perte

**Situation.** Noé rend `EX-0003` le 22 décembre. Le prêt `P82` était à rendre le 21. Le retour ferme le prêt. Il peut aussi créer la sanction `S01` et libérer la copie pour la demande de Lina.

```mermaid
flowchart LR
    A["Scanner EX-0003 au retour"] -.-> B["Retrouver P82 · EN_COURS"]
    B --> C["Modifier P82<br/>Date de retour et TERMINE"]
    C -->|Retour tardif| D["Lire le barème<br/>Créer sanction et message"]
    C -->|Retour à temps| F["Réexaminer la file de la notice"]
    D --> F
    F -->|Une demande attend| G["Attribuer la copie et prévenir le premier lecteur"]
    B -.->|Autre cas : copie déclarée perdue| H["Clôture PERDU<br/>Mettre la copie hors du fonds prêtable"]
```

| Table | Colonnes utilisées | Ce qui se passe |
|---|---|---|
| `exemplaire` | `code_exemplaire`, `id`, `notice_id`, `statut` | **Lire** la copie et son édition. En cas de perte, **modifier** le statut de la copie en `PERDU`. |
| `pret` | `id`, `exemplaire_id`, `adherent_id`, `date_echeance`, `date_retour`, `statut` | **Lire** l’unique prêt en cours. **Modifier** la même ligne avec la date de clôture et `TERMINE` ou `PERDU`. |
| `parametre` et `sanction` | `parametre.cle`, `parametre.valeur`, `sanction.adherent_id`, `sanction.pret_id`, `sanction.type`, `sanction.motif`, `sanction.date_debut`, `sanction.date_fin` | **Lire** le barème si le retour est tardif. **Créer** la période de suspension. Le contrôle ultérieur lit ces dates. |
| `reservation` et `notification` | `reservation.notice_id`, `reservation.statut`, `reservation.exemplaire_id`, `reservation.date_expiration`, `notification.adherent_id`, `notification.contenu`, `notification.type` | **Modifier** la réservation choisie si une copie est attribuée. **Créer** les messages nécessaires, comme `SANCTION_RETARD`, `DOCUMENT_PERDU` ou `RESERVATION_DISPONIBLE` selon le cas. |
| `journal_audit` | `entite`, `entite_id`, `action`, `acteur_id`, `valeur_avant`, `valeur_apres` | **Créer** des traces pour les changements suivis, par exemple la modification du prêt et la création de la sanction. |

**SQL actuel et application prévue.** Le retour au comptoir et les effets SQL existent. L’écran de déclaration de perte et le traitement métier de la sanction pour perte restent à intégrer. Le retard pendant le prêt est calculé à partir de l’échéance. Le système peut déjà bloquer un autre emprunt selon le réglage, avant même que le retour crée une sanction. [F-CIR-04, F-CIR-06 et F-CIR-09](CAHIER_DES_CHARGES.md#L328) · [Clôture du prêt](database/schema.sql#L928) · [Barème appliqué](database/schema.sql#L1201)

## 07. Notifications et e-mails

**Situation.** Une copie est mise de côté pour Lina. La base enregistre un message à envoyer. Même si la messagerie est temporairement indisponible, la réservation reste enregistrée et le message reste retrouvable.

```mermaid
flowchart LR
    A["Événement : la réservation devient PRETE"] --> N["Créer une ligne notification<br/>EN_ATTENTE"]
    B["Heure prévue : une tâche vérifie les échéances"] -.-> P["Lire les prêts ouverts et leurs dates"]
    P --> N
    N -.-> W["Le programme Node.js lit le message<br/>Il retrouve l’adresse du destinataire"]
    W -.-> E["Le serveur SMTP reçoit le mail"]
    E -.-> M["Mettre à jour la même ligne<br/>ENVOYE ou ECHEC"]
```

| Table | Colonnes utilisées | Ce qui se passe |
|---|---|---|
| `pret` ou `reservation` | `pret.id`, `pret.adherent_id`, `pret.statut`, `pret.date_echeance`, `reservation.id`, `reservation.adherent_id`, `reservation.statut`, `reservation.date_expiration` | **Lire** l’événement qui justifie le message. Un prêt à rendre demain peut produire `ALERTE_J1` ; une copie mise de côté produit `RESERVATION_DISPONIBLE`. |
| `notification` | `id`, `adherent_id`, `empreinte`, `type`, `canal`, `contenu`, `statut_envoi`, `date_envoi`, `jour_envoi` | **Créer** la ligne du message et **modifier** ensuite son état. `date_envoi` désigne actuellement la mise en file. La combinaison de `jour_envoi`, `empreinte` et `type` évite deux alertes du même type pour le même prêt et le même jour. |
| `adherent` | `id`, `email` | **Lire** l’adresse réelle du destinataire à partir du dossier lié au message. |

**SQL actuel et application prévue.** Le script prépare déjà plusieurs messages, dont les alertes et relances de prêt si leur fonction est lancée, la disponibilité d’une réservation, la sanction de retard et la perte. Les déclencheurs du rappel de retrait, des deux alertes d’adhésion et du message de bienvenue restent à mettre en œuvre. Le service Node.js doit communiquer avec le serveur de messagerie SMTP. `ENVOYE` indiquera une remise acceptée par la messagerie. Un message `IN_APP` passe par le portail. [Les douze types et le trajet de l’e-mail](NOTIFICATIONS_ET_GRAPHIQUES.md) · [Préparation des alertes](database/schema.sql#L1272)

## 08. Réglages adhésion et audit

**Situation.** Nadia fait passer le quota étudiant de trois à quatre. Un autre jour, elle saisit une fermeture d’inventaire. Si le dossier de Lina est renouvelé, le personnel modifie la date de validité sur la ligne existante. Il n’y a pas de table `subscription` dans le schéma.

```mermaid
flowchart TD
    A["Une personne habilitée valide un changement"] -.-> B["Modifier un réglage dans parametre"]
    A -.-> C["Administrateur actif · déclarer une fermeture"]
    A -.-> D["Modifier le dossier dans adherent"]
    B --> E["Règle utilisée au prochain calcul concerné"]
    C --> F["Date écartée pour les futures échéances calculées"]
    D --> G["Nouvelle validité ou nouveaux prêts bloqués"]
    B --> J["Trace d’audit"]
    C --> J
    D --> J
```

| Table | Colonnes utilisées | Ce qui se passe |
|---|---|---|
| `utilisateur` | `id`, `role`, `statut` | **Lire** le compte de la personne qui agit. Le serveur doit vérifier ses droits avant l’écriture et fournir son identifiant à la transaction. |
| `parametre` | `cle`, `valeur`, `type`, `description`, `modifie_par`, `modifie_le` | **Modifier** la valeur de `quota_pret_etudiant` de 3 à 4. Le serveur doit renseigner le compte de modification. La prochaine demande de prêt utilise le nouveau plafond. |
| `jour_fermeture` | `jour`, `libelle`, `modifie_par` | **Créer ou modifier** une date particulière. La base renseigne le compte administrateur validé et journalise le changement. Les week-ends fermés viennent, eux, de `parametre`. Les échéances déjà données ne sont pas recalculées automatiquement. |
| `adherent` | `id`, `date_validite`, `statut`, `utilisateur_id` | **Modifier** la date de validité lors d’un renouvellement, ou le statut lors d’une désactivation. La personne conserve son identifiant, son compte lié et son historique. |
| `journal_audit` | `acteur_id`, `action`, `entite`, `entite_id`, `valeur_avant`, `valeur_apres`, `horodatage` | **Créer** une trace pour les écritures suivies, dont `parametre` et `adherent`. Pour `parametre`, `entite_id` reste vide, car la clé est un texte visible dans les valeurs avant et après. |

**SQL actuel et application prévue.** L’audit s’exécute dans la même transaction que l’écriture. Il suit sept tables, `adherent`, `notice`, `exemplaire`, `pret`, `sanction`, `parametre` et `jour_fermeture`. La fonction ne renseigne pas `ip` et recopie les lignes entières. Les droits, les écrans et le filtrage des données sensibles restent à intégrer. La désactivation d’un dossier bloque les nouveaux prêts et réservations. Le cahier prévoit une politique de conservation avant mise en production. [F-ADM-03, F-ADM-04, F-ADM-07](CAHIER_DES_CHARGES.md#L443) · [F-ADH-05 et F-ADH-06](CAHIER_DES_CHARGES.md#L304) · [RM-17](CAHIER_DES_CHARGES.md#L491) · [Déclencheurs d’audit](database/schema.sql#L1597)

## 09. Suggestion d’achat et réception

**Situation.** Lina et M. Diallo ont chacun une demande pour *Les Misérables*. Aucune copie n’est libre et aucune proposition n’est déjà ouverte. Lors du prochain passage planifié, la base peut créer `ACH01`. L’établissement peut décider d’acheter **une** copie, même si deux lecteurs attendent.

```mermaid
flowchart LR
    A["Tâche de nuit prévue"] -.-> B["Vérifier demandes et copies libres"]
    B -->|Au moins deux demandes actives et aucune copie libre| C["Créer ACH01 · NOUVELLE<br/>Si aucune proposition n’est en cours"]
    C -.-> D["Décision d’une personne habilitée"]
    D -.->|Accord| E["VALIDEE puis COMMANDEE"]
    D -.->|Refus| F["REJETEE"]
    E -.->|Livre reçu et vérifié| G["Créer l’exemplaire EX-0004"]
```

| Table | Colonnes utilisées | Ce qui se passe |
|---|---|---|
| `reservation`, `exemplaire`, `pret` | `reservation.notice_id`, `reservation.statut`, `reservation.exemplaire_id`, `exemplaire.id`, `exemplaire.notice_id`, `exemplaire.statut`, `pret.exemplaire_id`, `pret.statut` | **Lire** les demandes actives `EN_ATTENTE` ou `PRETE`, puis vérifier si une copie est réellement libre. |
| `suggestion_acquisition` | `id`, `notice_id`, `motif`, `nb_reservations`, `statut`, `traite_par`, `traite_le`, `cree_le` | **Lire** si une proposition existe déjà. **Créer** la suggestion si la condition passe. Dans l’application prévue, **modifier** l’état à l’examen et à la commande. |
| `utilisateur`, `notice` et `exemplaire` | `utilisateur.id`, `utilisateur.role`, `notice.id`, `exemplaire.notice_id`, `exemplaire.code_exemplaire`, `exemplaire.statut`, `exemplaire.date_acquisition` | **Lire** le compte habilité et l’édition de destination. **Créer** la copie uniquement à la réception. |

**SQL actuel et application prévue.** `fn_generer_suggestions` sait produire la suggestion et écarte les notices avec une proposition `NOUVELLE`, `VALIDEE` ou `COMMANDEE`. Le lancement nocturne, le rôle exact autorisé à valider l’achat et l’interface de commande restent à intégrer. La suggestion ne contient pas de lien vers l’exemplaire reçu. À la réception, l’application doit aussi savoir réexaminer la réservation du premier lecteur en attente. [F-INN-03](CAHIER_DES_CHARGES.md#L557) · [Détection SQL](database/schema.sql#L1360) · [Tâche prévue](database/schema.sql#L2092)

## 10. Statistiques et graphiques

**Situation.** La responsable choisit les 10 et 11 décembre. Le tableau de bord affiche **12** et **18** prêts pour ces dates.

```mermaid
flowchart LR
    R["React · choix de la période"] -.-> E["Express · contrôle des droits et des dates"]
    E --> A["PostgreSQL · fn_statistiques_periode"]
    P["pret et reservation"] --> A
    A --> S["Résultat par date et cumul sur la période"]
    S -.-> D["Express renvoie les données à React"]
    D -.-> G["Chart.js dessine les deux barres"]
```

| Table | Colonnes utilisées | Ce qui se passe |
|---|---|---|
| `pret` | `date_pret`, `date_retour`, `date_echeance`, `statut`, `adherent_id` | **Lire** les départs, retours, retards et dossiers concernés pour calculer les indicateurs journaliers. |
| `reservation` | `date_demande` | **Lire** les demandes créées à la date calculée. L’attribution d’une copie un autre jour ne change pas la date de demande. |
| `utilisateur` | `id`, `role`, `statut` | **Lire** le compte qui demande les chiffres, avant de servir la réponse. |

**SQL actuel et application prévue.** La route Express doit appeler `fn_statistiques_periode($1, $2)`. Les 12 puis 18 prêts donnent des cumuls de 12 puis 30. La fonction inclut les dates sans mouvement, compte les retards encore ouverts en fin de journée et les emprunteurs distincts sur douze mois glissants. Le graphique reste à intégrer. [F-STA-01 et F-STA-04 à F-STA-06](CAHIER_DES_CHARGES.md#L424) · [Calcul journalier](database/schema.sql#L1839) · [Graphiques et exemple JSON](NOTIFICATIONS_ET_GRAPHIQUES.md#4-comment-les-quatre-technologies-fabriquent-un-graphique)

## 11. Favoris et suggestions

```mermaid
flowchart LR
    U["Compte connecté"] --> A["Dossier adhérent"]
    A --> F["Favori actif"]
    N["Notice choisie"] --> F
    F --> C{"Accord du lecteur ?"}
    H["Prêts et réservations non annulées"] --> C
    C -->|Oui| S["Autres titres du même auteur ou genre"]
    C -->|Non| L["Liste privée seule"]
```

Le cœur écrit dans `favori` uniquement. Le retrait renseigne `retire_le`. Le serveur lit l’accord dans `adherent.personnalisation_le` et vérifie l’identité avant toute opération. Le top 10 regroupe les prêts du mois par notice, indépendamment des cœurs.

## Où présenter chacune des 17 tables

| Table | Schéma à montrer en premier |
|---|---|
| `utilisateur` | [01. Inscription et activation](#01-inscription-et-activation) |
| `adherent` | [01. Inscription et activation](#01-inscription-et-activation) |
| `notice` | [02. Catalogue et import](#02-catalogue-et-import) |
| `auteur` | [02. Catalogue et import](#02-catalogue-et-import) |
| `notice_auteur` | [02. Catalogue et import](#02-catalogue-et-import) |
| `genre` | [02. Catalogue et import](#02-catalogue-et-import) |
| `notice_genre` | [02. Catalogue et import](#02-catalogue-et-import) |
| `favori` | [11. Favoris et suggestions](#11-favoris-et-suggestions) |
| `exemplaire` | [02. Catalogue et import](#02-catalogue-et-import) |
| `pret` | [03. Enregistrer et afficher un prêt](#03-enregistrer-et-afficher-un-prêt) |
| `reservation` | [05. Réserver et retirer une copie](#05-réserver-et-retirer-une-copie) |
| `sanction` | [06. Retour retard et perte](#06-retour-retard-et-perte) |
| `notification` | [07. Notifications et e-mails](#07-notifications-et-e-mails) |
| `parametre` | [08. Réglages adhésion et audit](#08-réglages-adhésion-et-audit) |
| `jour_fermeture` | [08. Réglages adhésion et audit](#08-réglages-adhésion-et-audit) |
| `journal_audit` | [08. Réglages adhésion et audit](#08-réglages-adhésion-et-audit) |
| `suggestion_acquisition` | [09. Suggestion d’achat et réception](#09-suggestion-dachat-et-réception) |

Références consultées : [contrôle de prêt dans library-manager-app](references/library-manager-app/backend/database/init.sql#L149), [association Loan du modèle de démonstration](references/library_management_system/models/Loan.js#L37), [planification node-cron](references/node-cron/src/node-cron.ts#L52) et [composants de graphiques pour React](references/react-chartjs-2/src/typedCharts.ts#L42). Le dépôt de référence utilise un compteur de stock. Pour UCT, le cahier impose une disponibilité calculée par copie.
