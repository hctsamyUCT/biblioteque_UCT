# Du prêt au message, du prêt au graphique

Le [guide de révision UCT](GUIDE_REVISION_UCT.md) replace ces deux usages dans le parcours complet de Lina.

Le projet a déjà un schéma PostgreSQL qui prépare certaines notifications et calcule des statistiques. L’application Express, le programme d’envoi des e-mails et les écrans React restent à construire. Ce guide montre comment les relier.

## 1. Pourquoi une table notification ?

Lina attend *Les Misérables*. Le bibliothécaire scanne une copie rendue. La base la met de côté pour Lina. Au même moment, le serveur d’e-mail est indisponible.

La bibliothèque garde alors deux informations séparées. La copie attend Lina au comptoir, ce que dit `reservation`. Il reste à l’en informer, ce que dit `notification`. La réservation et le message à envoyer sont enregistrés ensemble dans la base. Si la messagerie tombe, le prêt est quand même rendu et l’application pourra retrouver le message en attente.

| Table | Exemple | Question à laquelle elle répond |
|---|---|---|
| `reservation` | `R21` · Lina · *Les Misérables* · `PRETE` · copie `EX-0003` | Quel livre attend Lina et jusqu’à quand ? |
| `notification` | `M01` · Lina (`A17`) · `RESERVATION_DISPONIBLE` · `EMAIL` · `EN_ATTENTE` | Qui prévenir, pourquoi et où en est l’envoi ? |

La disponibilité et le rappel de retrait peuvent donner lieu à deux messages pour Lina. Le serveur lit la réservation quand il prépare le texte de chacun. Pour connaître les réservations encore actives, il consulte directement le dossier de Lina. Son identifiant seul ne permettrait pas de retrouver laquelle a déclenché un ancien message.

## 2. Déclencheur, préparation et envoi de l’e-mail

```mermaid
flowchart TD
    A["Retour scanné au comptoir"] --> C["Express enregistre le retour dans PostgreSQL"]
    B["Chaque matin à 8 h<br/>node-cron lance la recherche des échéances"] --> D["PostgreSQL repère les prêts à rappeler"]
    C --> E["Si une copie est attribuée<br/>PostgreSQL ajoute un message"]
    D --> E2["PostgreSQL ajoute un rappel"]
    E --> F["Table notification · messages EN_ATTENTE"]
    E2 --> F
    F --> G["Un programme Node.js lit les messages et trouve les destinataires"]
    G --> H["Le serveur de messagerie SMTP reçoit l’e-mail"]
    H --> I["Node.js met à jour la ligne · ENVOYE ou ECHEC"]
```

### Parcours A — la copie de Lina se libère

1. **Le bibliothécaire scanne `EX-0003`.** L’écran envoie le code de la copie à Express. Le serveur vérifie les droits du bibliothécaire et demande à la base d’enregistrer le retour.
2. **PostgreSQL clôture le prêt.** Le code prévu après cette mise à jour regarde la file de la notice. Si Lina est la première et que la copie est prêtable, la base marque sa demande `PRETE`, lui attribue `EX-0003` et fixe l’heure limite à partir du réglage de 48 heures.
3. **La base prépare `M01`.** Elle lit la réservation à l’attribution et inscrit le titre et la date limite dans `contenu`. Le message porte `adherent_id = A17`, `type = RESERVATION_DISPONIBLE`, `canal = EMAIL` et `statut_envoi = EN_ATTENTE`. Son seul lien est le dossier de Lina.
4. **Un programme Node.js récupère `M01`.** Ce programme tourne en arrière-plan. Il lit les messages `EMAIL` en attente, retrouve l’adresse dans `adherent` et prépare l’objet en reprenant le texte enregistré. Proposition pour la première version : un seul programme d’envoi qui vérifie la file à intervalles courts, par exemple toutes les 30 secondes. Le bibliothécaire peut continuer à enregistrer des retours pendant ce temps.
5. **Le programme remet le message au serveur SMTP.** SMTP est le protocole de remise d’un e-mail à un serveur de messagerie. Une option côté Node.js est **Nodemailer**. Il prend l’adresse de l’expéditeur, celle de Lina, l’objet et le texte, puis les transmet au serveur SMTP de l’établissement ou d’un prestataire. L’adresse du serveur, son port et ses identifiants sont configurés côté serveur. Les identifiants restent hors de Git et du navigateur. Nodemailer est une proposition à intégrer au projet. [Transport SMTP de Nodemailer](https://nodemailer.com/smtp.html)
6. **Le programme met à jour `M01`.** Si le serveur SMTP accepte le message pour Lina, le programme écrit `ENVOYE`. Cela veut dire « remis au service de messagerie ». Le message peut encore finir dans les indésirables. Si le serveur refuse ou si la connexion échoue, l’application peut écrire `ECHEC` et appliquer une politique de nouvelle tentative appropriée.

Un message `IN_APP` passe par le portail. Le serveur renvoie au lecteur connecté uniquement les messages de son dossier. Une cloche et un compteur de messages non lus sont prévus dans le cahier. `statut_envoi` seul ne permet pas de savoir si un message a été lu. Cet état reste à modéliser si le centre de notifications est développé. [F-NOT-03 et F-NOT-05 à F-NOT-07](CAHIER_DES_CHARGES.md#L380) · [Attribution et création du message](database/schema.sql#L1127)

### Parcours B — le prêt arrive bientôt à échéance

Prenons un prêt `P81` à rendre le **21 décembre**. Le **20 décembre à 8 h**, le planificateur Node.js lance la vérification des échéances. PostgreSQL cherche les prêts encore ouverts à rendre demain, trouve `P81` et prépare un message `ALERTE_J1`. Le message conserve le titre et l’échéance. La base calcule `empreinte` par SHA-256 à partir de l’identifiant du prêt, pour distinguer les rappels de plusieurs prêts du même lecteur. Le même programme d’envoi traite le message.

Si la tâche de 8 h est relancée deux fois, PostgreSQL refuse deux lignes du **même type, pour le même prêt, le même jour**. Deux prêts différents peuvent chacun avoir leur rappel. `jour_envoi` est le jour en heure de Paris d’après `date_envoi`. Malgré son nom, `date_envoi` contient actuellement l’heure de mise en file. Pour connaître aussi l’heure d’acceptation par le serveur SMTP, il faudra un champ distinct. L’index évite les doublons en base pour les messages liés à un prêt. Un incident après l’acceptation SMTP et avant l’écriture de `ENVOYE` reste un cas à traiter séparément. [Tâches prévues à 8 h](CAHIER_DES_CHARGES.md#L618) · [Préparation des alertes](database/schema.sql#L1272) · [Unicité par prêt, type et jour](database/schema.sql#L456)

## 3. Toutes les valeurs possibles de la colonne type

Le **type** dit pourquoi le message existe. Le **canal** dit où il doit arriver. Un type comme `ALERTE_J1` peut donc être associé à `EMAIL` ou, dans le parcours prévu, à `IN_APP`.

| `type` | Quand préparer le message | Ce qui existe dans le SQL actuel |
|---|---|---|
| `ALERTE_J3` | Trois jours avant l’échéance d’un prêt encore ouvert. | La fonction de rappels sait créer la ligne. |
| `ALERTE_J1` | La veille de l’échéance d’un prêt encore ouvert. | La fonction de rappels sait créer la ligne. |
| `RELANCE_J1` | Un jour après l’échéance, si le prêt est toujours ouvert. | La fonction de rappels sait créer la ligne. |
| `RELANCE_J7` | Sept jours après l’échéance, si le prêt est toujours ouvert. | La fonction de rappels sait créer la ligne. |
| `RELANCE_J15` | Quinze jours après l’échéance, si le prêt est toujours ouvert. | La fonction de rappels sait créer la ligne. |
| `RESERVATION_DISPONIBLE` | Dès qu’une copie est attribuée et la réservation passe à `PRETE`. | La fonction d’attribution crée la ligne. |
| `RESERVATION_RAPPEL` | Douze heures avant la limite de retrait si la demande est toujours `PRETE`. | Le type existe. La tâche de rappel et l’anti-doublon par réservation restent à ajouter. |
| `ADHESION_J30` | Trente jours avant la fin de validité de l’adhésion. | Le type existe. La tâche à partir de `adherent.date_validite` reste à ajouter. |
| `ADHESION_J7` | Sept jours avant la fin de validité de l’adhésion. | Le type existe. La tâche à partir de `adherent.date_validite` reste à ajouter. |
| `SANCTION_RETARD` | Au retour tardif, si le système crée une sanction. | La fonction de sanction crée la ligne. |
| `DOCUMENT_PERDU` | Quand un prêt est clôturé en `PERDU`. | La base crée la ligne à la clôture. |
| `BIENVENUE` | À l’inscription, pour souhaiter la bienvenue. Le parcours cible prévoit aussi un e-mail d’activation du compte lecteur. | Le type existe. La création du compte, le lien d’activation et le déclenchement de l’e-mail restent à intégrer. Le schéma n’a pas de type distinct pour l’activation. |

Les statuts d’envoi possibles sont `EN_ATTENTE` (préparé), `ENVOYE` (accepté par le service d’envoi), `ECHEC` (échec constaté) et `ANNULE` (message abandonné). Le déclencheur du **rappel de retrait** lit `reservation.date_expiration`. Au moment de préparer le rappel, il faut revérifier que la réservation est toujours `PRETE` et dans le délai. Une fois le message en file, son seul destinataire ne suffit plus à identifier cette demande. Si le projet utilise `BIENVENUE` pour l’activation, le lien doit rester limité dans le temps, à usage unique et relié au compte existant. [Types du schéma](database/schema.sql#L104) · [Règles F-NOT-01 à F-NOT-07](CAHIER_DES_CHARGES.md#L378)

## 4. Comment les quatre technologies fabriquent un graphique

Prenons l’écran **Prêts par jour**. Le directeur choisit trois jours. Il veut voir **12 prêts**, **18 prêts** et **9 prêts**. Les données ci-dessous sont fictives.

```mermaid
flowchart LR
    A["React · l’utilisateur choisit des dates"] -->|Demande HTTP| B["Node.js et Express · vérifier les droits et la période"]
    B -->|Lire les chiffres| C["PostgreSQL · calcul sur la période"]
    C -->|Retourner les lignes| B
    B -->|Renvoyer le JSON| D["React · mettre à jour les données du graphique"]
    D --> E["Chart.js · dessiner les barres dans le navigateur"]
```

| Technologie | Son rôle dans l’exemple |
|---|---|
| **PostgreSQL** | Regroupe les départs par `pret.date_pret` et renvoie aussi le cumul depuis le premier jour du filtre. |
| **Node.js avec Express** | Reçoit la demande, vérifie les droits, valide la période et lit les résultats de la base avec une requête paramétrée. Il renvoie une réponse JSON. |
| **React** | Affiche la page, les filtres et les états de chargement, d’erreur ou d’absence de données. Quand la période change, React redemande les chiffres au serveur. |
| **Chart.js** | Dessine une barre pour chaque date avec la hauteur correspondant au nombre de prêts. Il dessine aussi les axes, la légende et les valeurs au survol. |

Par exemple, une future route Express `GET /api/statistiques/prets?du=2026-12-10&au=2026-12-12` pourrait renvoyer :

```json
{
  "jours": [
    { "jour": "2026-12-10", "nombrePrets": 12 },
    { "jour": "2026-12-11", "nombrePrets": 18 },
    { "jour": "2026-12-12", "nombrePrets": 9 }
  ]
}
```

React passe les dates `["10 déc.", "11 déc.", "12 déc."]` dans `labels` et les nombres `[12, 18, 9]` dans `datasets[0].data`. Avec `react-chartjs-2`, le composant `<Bar>` fait le lien entre React et Chart.js. On peut utiliser `<Line>` pour une évolution au fil du temps et `<Doughnut>` pour une répartition, par exemple les prêts par type de lecteur. [Données d’un graphique en barres](https://www.chartjs.org/docs/latest/charts/bar.html) · [Composants de référence](references/react-chartjs-2/src/typedCharts.ts)

Le serveur pourra appeler `SELECT * FROM fn_statistiques_periode($1, $2)`. Pour ces trois dates, `nb_prets` vaut 12, 18 puis 9. La colonne `cumul_prets` vaut 12, 30 puis 39. La même requête inclut les jours sans prêt. Les demandes sont regroupées séparément pour éviter de multiplier les prêts par le nombre de réservations. `vue_kpi` donne les compteurs instantanés. Le statut administratif d’un dossier et le fait d’avoir emprunté sur les douze derniers mois sont deux mesures distinctes. [Calcul de la période](database/schema.sql#L1839) · [Indicateurs](CAHIER_DES_CHARGES.md#L856)

## 5. Ce qu’il reste à construire, dans l’ordre

1. **Faire le premier envoi de bout en bout.** Brancher un expéditeur SMTP de test au programme Node.js et traiter un seul type, `RESERVATION_DISPONIBLE`. Vérifier la file, l’adresse, la remise SMTP et les états `ENVOYE` ou `ECHEC`. Pour plusieurs programmes d’envoi, ajouter une prise en charge qui évite de traiter simultanément la même ligne et permet de récupérer un traitement interrompu.
2. **Programmer les rappels.** Lancer les rappels de prêts à **8 h, heure de Paris** et contrôler l’expiration des réservations **toutes les heures** comme dans le cahier. Le passage horaire explique pourquoi l’état `EXPIREE` peut apparaître après l’heure limite affichée. Brancher ensuite les rappels de retrait et de fin d’adhésion, les préférences et l’activation du compte. [Planificateur local de référence](references/node-cron/src/node-cron.ts) · [Options de planification de node-cron](https://www.nodecron.com/scheduling-options.html)
3. **Faire le premier graphique de bout en bout.** Exposer une route de statistiques, vérifier ses droits côté serveur et son résultat pour trois jours connus, puis relier un seul graphique React à cette réponse. Construire ensuite les autres graphiques avec le même circuit. [Exemple de routes Express](references/library-management-system/backend/routes/borrow.js) · [Mise à jour des graphiques dans React](references/react-chartjs-2/src/chart.ts)

Aucun compte de messagerie n’est configuré dans ce dépôt. Les exemples décrivent les composants à construire et n’envoient aucun e-mail.
