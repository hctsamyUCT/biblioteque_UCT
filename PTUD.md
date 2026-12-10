---

**UCA                                         	                              	2026/2027**  
**IUT d’Aurillac**  
**BUT 2 Science des Données**  
---

![][image1]

| APPLICATION DE GESTION DE BIBLIOTHÈQUE AVEC STATISTIQUES D’EMPRUNT |
| :---: |

**Encadrant** : Ramzi Benali  
   
**Date** **de** **remise** :

**Noms** **et** **Prénoms** : Deborah CYUZUZO  
 M'mahawa Doss CAMARA  
 Olanike Oriane AGBATCHI   
 Celine YANINA  
 Samy HOUCHAT

**introduction GENERAL :** 

## 1.1 Contexte

La bibliothèque universitaire est une structure centrale au sein de l'établissement, jouant un rôle déterminant dans l'accompagnement des étudiants et des enseignants vers la réussite académique. Son fonctionnement repose sur la mise à disposition d'un catalogue fiable, la transparence de la disponibilité des documents et la rigueur dans le suivi des mouvements d'ouvrages. Au-delà de ces opérations quotidiennes, l'activité de prêt génère une quantité importante de données d'usage. Leur valorisation constitue une opportunité majeure pour appréhender le comportement des lecteurs, anticiper les pics d'affluence et adapter l'offre documentaire aux besoins réels de la communauté universitaire.

## 1.2 Problématique

Une gestion fondée sur des processus manuels ou s'appuyant sur des outils logiciels obsolètes génère plusieurs freins opérationnels majeurs :

* **Redondance et erreurs de saisie :** La démultiplication des saisies manuelles augmente les risques d'incohérence et fragilise la centralisation des informations.  
* **Visibilité limitée sur le stock :** La difficulté à connaître en temps réel la disponibilité exacte des ouvrages pénalise les usagers comme les gestionnaires.  
* **Suivi complexe des échéances :** La gestion des retards devient difficile à piloter efficacement sans mécanismes d'alerte automatisés.  
* **Sous-exploitation des données d'usage :** Les historiques de prêt restent difficiles à analyser, empêchant l'identification claire des tendances de lecture, des ouvrages plébiscités ou des catégories de lecteurs les plus actives.

## 1.3 Solution Proposée

Afin de répondre à ces enjeux, notre projet consiste à concevoir et développer une application web centralisée associant la gestion courante de la bibliothèque à un module décisionnel d'analyse statistique. La solution repose sur quatre sous-systèmes complémentaires :

* **Un catalogue interactif :** Permettant la consultation fluide et l'interrogation de l'ensemble du fonds documentaire.  
* **Un module d'adhérents :** Assurant l'administration et le suivi individuel des dossiers d'usagers.  
* **Un module de circulation :** Prenant en charge l'enregistrement automatisé des emprunts et des retours.  
* **Un tableau de bord statistique :** Restituant les indicateurs clés d'activité pour orienter la politique documentaire.

# Chapitre 1 : Introduction et Spécifications

# 1\. Introduction

* 

## 1.4 Stack Technique (Préliminaire)

Les choix architecturaux et technologiques retenus à ce stade du projet s'orientent vers des technologies modernes, modulaires et robustes :

| Couche Applicative | Technologie Sélectionnée | Rôle et Justification |
| :---- | :---- | :---- |
| **Base de Données** | PostgreSQL | Gestionnaire relationnel assurant l'intégrité des données et des contraintes métier. |
| **Serveur Backend** | Node.js | Environnement serveur performant pour la gestion des API et de la logique applicative. |
| **Interface Frontend** | React / Vue.js | Framework moderne pour une interface dynamique, fluide et réactive. |
| **Visualisation** | Chart.js | Bibliothèque dédiée à la restitution graphique et interactive des indicateurs statistiques. |

# 2\. Spécification des Besoins Fonctionnels (Tâches Principales)

## 2.1 Gestion des Livres (CRUD)

Le module de gestion du catalogue constitue le cœur de la base documentaire :

* **Création et Saisie :** Ajout et enregistrement des fiches d'identité numériques des livres, regroupant leurs informations clés (titre, auteur, numéro ISBN, genre et nombre d'exemplaires disponibles). Des vérifications automatiques garantissent la saisie des champs obligatoires et évitent toute création de doublons.  
* **Distinction Notice / Exemplaire :** Séparation claire entre la notice bibliographique globale et l'état individuel de chaque exemplaire physique pour suivre les disponibilités en temps réel.  
* **Recherche et Filtres :** Moteur de recherche multicritère (par titre, auteur, ISBN ou genre) couplé à des filtres affinés pour accélérer la localisation des ouvrages.  
* **Modification et Archivage :** Mise à jour des métadonnées tout en préservant la cohérence des quantitatifs. La suppression d'une notice est strictement bloquée si un prêt est en cours ; un mécanisme d'archivage est mis en place pour préserver l'historique des données statistiques.

## 2.2 Gestion des Adhérents (Étudiants et Professeurs)

Ce module assure la centralisation des profils et le contrôle des droits d'emprunt :

* **Inscription et Dossier Adhérent :** Création et modification  de profil associé à un identifiant unique, comprenant les identités, coordonnées et statuts (étudiant ou enseignant).  
* **Recherche et Suivi :** Consultation rapide par nom ou identifiant pour afficher le statut du dossier, les emprunts en cours et l'historique complet des retours.  
* **Désactivation Sécurisée :** Désactivation d'un dossier d'adhérent garantissant l'intégrité et la conservation des données d'emprunt associées.

## 2.3 Gestion des Prêts et Retours (Module de Circulation)

Le module de circulation gère le cycle de vie de l'emprunt physique :

* **Enregistrement de l'Emprunt :** Association d'un adhérent éligible à un exemplaire disponible après vérification automatique de l'absence de conflit ou d'incompatibilité de statut. Enregistrement de la date de départ et calcul automatique de la date d'échéance.  
* **Enregistrement du Retour :** Validation du retour physique, mise à jour instantanée du stock d'exemplaires disponibles et clôture du prêt.  
* **Suivi des Échéances :** Classification en temps réel de l'état des prêts (en cours, terminé, en retard) et mise à disposition de filtres dédiés à l'extraction rapide des retards.

## 2.4 Analyse des Données et Tableau de Bord

Le composant décisionnel vise à offrir une vision synthétique de l'activité globale :

* **Indicateurs Clés (KPI) :** Restitution du nombre total d'ouvrages et d'exemplaires, du nombre d'usagers actifs, du volume des emprunts, du taux d'emprunt mensuel et du classement des titres les plus populaires.  
* **Segmentations et Profils :** Analyse croisée permettant de mettre en évidence les habitudes de consommation documentaire par catégorie d'usagers et par genre littéraire.  
* **Restitution Graphique :** Visualisation dynamique au moyen d'histogrammes et de diagrammes circulaires munis de filtres temporels, de titres explicites et de légendes lisibles.

# 3\. Spécification des Besoins Non Fonctionnels

## 3.1 Sécurité et Confidentialité

* **Authentification et Gestion des Rôles :** Contrôle d'accès différencié selon trois profils d'utilisateurs : Administrateur, Bibliothécaire et Lecteur(étudiant,professeur).

## 3.2 Ergonomie et Utilisabilité

* **Interface Utilisateur Intuitive :** Ergonomie fluide facilitant l'exécution rapide des tâches courantes du personnel. utilisable SUR PC, TABLETTE,SMARTPHONE

## 3.3 Performance et Temps de Réponse

* **Réactivité des Recherches :** Exécution rapide des requêtes de recherche au sein du catalogue, même avec un volume conséquent de notices.  
* **Fluidité des Transactions :** Mise à jour immédiate de la base de données lors des opérations de prêt, de retour et de modification de stock.

## 3.4 Documentation Technique et Utilisateur

* **Guide Utilisateur :** Support d'accompagnement clair facilitant l'appropriation de l'application par les bibliothécaires et les Lecteurs.  
* **Documentation Technique :** Spécifications de la structure de la base de données, du code source et des API pour garantir la maintenabilité future.

## 3.5 Système de Notifications

* **Gestion des Échéances :** Alertes préventives avant la date limite de retour et relances automatisées après constatation d'un retard.  
* **Suivi des Services :** Notifications relatives à la mise à disposition des ouvrages réservés et rappels d'expiration d'abonnement d'adhésion.

- **DIAGRAMME DE CLASSE (faire le MCD de la BASE DE DONNE )** : FAIRE LA BASE DE DONNE 
-  

