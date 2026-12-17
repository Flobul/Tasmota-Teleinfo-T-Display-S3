# Historique

## Non publié

- Correction du démarrage en LOCAL et MQTT, avec ou sans historique Tempo. Le rétablissement des tarifs et des commandes ne bloque plus l’affichage ni l’accès à `/tic-s3`. Les sauvegardes existantes sont conservées.
- Sur les deux écrans, accès au panneau T-Display S3 depuis l’accueil et la configuration. Si Tasmota exige une page d’origine, l’ouverture directe renvoie au bouton de l’accueil. Le panneau peut aussi se rendre disponible après une connexion réseau tardive.

## 3.0.0

- Navigation entre toutes les pages visibles par appui simple. Double appui en haut pour l’accueil, en bas pour activer ou arrêter le défilement automatique. Appui long pour augmenter ou diminuer la luminosité.
- Courbe de puissance sur 24 h par défaut. Zoom et curseur par le Web ou la console. Historique par jour et par mois, comparaison à heure égale.
- Sur la page 9, la valeur en watts de la ligne « Cette nuit » s’affiche en plus grand. Une seule page de diagnostic dans la galerie, pour les deux modes.
- Correction du tarif actif Tempo, des divergences de prévisions et des niveaux EcoWatt. Les trames de changement de contrat incomplètes ne remettent plus le budget à zéro. Alertes natives et seuils distincts des pointes mesurées.
- Conservation du maximum sur 24 h après redémarrage, même si les anciennes données ne précisent pas l’heure du pic.
- Talon nocturne, tension et comparaison de deux créneaux. Budget par période et par couleur, suivi mensuel et injection si mesurée.
- Préférences JSON, panneau Web facultatif et reprise des CSV natifs en lecture seule sur le compteur. Diagnostic des liaisons et rejet des mesures datées périmées. Support conditionnel des contrats Base, HP/HC et EJP ainsi que du triphasé.
- Génération des deux scripts indépendants, des illustrations et des archives d’installation depuis les sources communes. Les fichiers d’historique 2.x restent séparés de ceux de la version 3. La reprise des journées attend la synchronisation de l’heure, même si elle intervient après le démarrage.
