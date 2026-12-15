# Téléinfo sur LilyGO T-Display-S3

**Berry 2.4.2 · Tasmota Téléinfo · écran 320 × 170**

Suivre la puissance, la consommation et le budget Tempo sur l’écran du compteur ou sur un deuxième afficheur. Les deux modes proposent les mêmes huit pages et les mêmes boutons. Seule la provenance des mesures change.

[Installation](#installation) · [Boutons](#boutons) · [Les huit pages](#les-huit-pages) · [Réglages et dépannage](docs/configuration.md)

## Quel fichier pour quel écran ?

| Usage | Fichiers à la racine de l’appareil | Valeur de `tic_file` dans `autoexec.be` |
|---|---|---|
| **Local** — carte raccordée au compteur par une interface TIC | [`autoexec.be`](autoexec.be) + [`tic_local.be`](tic_local.be) | `'tic_local.be'` par défaut |
| **Déporté** — deuxième écran, sans raccordement au compteur | [`autoexec.be`](autoexec.be) + [`tic_mqtt.be`](tic_mqtt.be) | `'tic_mqtt.be'` |

Le mode **local** lit les événements `Tele#…` de Tasmota. Le script ne s’abonne à aucun topic et ne coupe pas les publications natives, qui restent utilisables par Jeedom et par l’écran distant. Le mode **déporté** s’abonne aux données du compteur sur un broker MQTT commun. Le premier écran n’a pas besoin d’exécuter ce tableau de bord pour que le second fonctionne : il doit publier les bonnes données.

## Installation

**Prérequis.** Un T-Display-S3 déjà configuré en paysage, avec Tasmota pour ESP32, Berry, gestionnaire de fichiers, `DisplayText`, `DisplayDimmer` et boutons fonctionnels. Configuration de référence : TasmoTeleinfoS3 16.0.0, Berry 1.1.0, ST7789, `DisplayModel 17`, rotation 2. Ce projet ne flashe pas le firmware et ne modifie ni les GPIO ni le pilote TIC. Le mode local suppose une Téléinfo opérationnelle. Le mode distant exige MQTT. Une horloge locale synchronisée est nécessaire pour les historiques, les horaires et les tarifs.

1. **Sauvegarder.** Télécharger la configuration Tasmota, l’ancien `autoexec.be`, ses dépendances et les éventuels JSON. Si l’ancien tableau de bord fonctionne déjà, lancer `Event TicSave=1` et attendre `TIC sauvegarde OK` avant de le remplacer. Vérifier `Rule1`, `Rule2` et `Rule3` : retirer uniquement les anciens dessins `DisplayText` concurrents. Le lanceur ne désactive aucune règle.
2. **Choisir le mode.** Avec les sources du dossier, conserver `var tic_file='tic_local.be'` pour le compteur. Pour l’écran distant, remplacer cette ligne par `var tic_file='tic_mqtt.be'` et vérifier `source` dans `tic_mqtt.be`. Dans les archives d’installation par mode, le lanceur est déjà réglé. Ne pas modifier `var mode`.
3. **Téléverser deux fichiers.** Décompresser sur l’ordinateur. Dans le gestionnaire de fichiers de Tasmota, envoyer d’abord le fichier `tic_…be` choisi, puis `autoexec.be`, à la racine. Utiliser le transfert de fichiers et conserver les noms exacts. Ne pas ajouter de second `load()` ni conserver un ancien appel à `tic_v2.be`.
4. **Démarrer.** Entrer `Restart 1` dans la console Tasmota. Le lanceur attend 6 s avant les réglages, puis 4 s avant le chargement. Le premier dessin est programmé 2,5 s plus tard. Il peut précéder les mesures : laisser passer une période de télémétrie.
5. **Vérifier.** Chercher `TIC v2.4.2 LOCAL : pret` ou `TIC v2.4.2 MQTT : pret`, puis `TIC: METER W1 recu`. La première ligne confirme le chargement, la seconde l’arrivée de la puissance. Entrer `Event TicPage=7` pour contrôler la source, puis `Event TicPage=1` pour revenir à l’accueil. Ne pas refaire `Br load(...)` après un démarrage réussi.

> **Migration depuis la version monofichier** : l’ancien `autoexec.be` contenait toute l’application. Le nouveau est seulement un lanceur ; le déposer seul ne suffit pas. Pour revenir en arrière, remettre les fichiers sauvegardés, restaurer les réglages et règles modifiés si nécessaire, puis redémarrer. Ne pas effacer l’historique.

## Boutons

| Geste | Haut · Button2 · GPIO 14 | Bas · Button1 · GPIO 0 |
|---|---|---|
| Appui simple | Page précédente | Page suivante |
| Double appui | Accueil et arrêt du défilement | Activer ou arrêter le défilement |
| Appui long, environ 4 s | Luminosité +20 points | Luminosité −20 points |

En mode manuel, retour à l’accueil après 60 s sans action. En automatique, les pages 1 à 6 défilent toutes les 10 s. Le repère de page est cyan en manuel et vert en automatique. Les pages 7 et 8 restent accessibles par les boutons ou la console. Relâcher dès la réaction à l’appui long : les appuis très prolongés peuvent déclencher une fonction système de Tasmota.

## Les huit pages

**Illustrations simulées**, générées à partir des commandes `DisplayText` des scripts, agrandies deux fois. Les exemples combinent des trames Téléinfo et un historique de démonstration ; ce ne sont ni des photos du matériel ni un relevé de facturation. La police et les couleurs peuvent varier sur le TFT. Les valeurs d’exemple ne sont pas injectées dans les scripts.

| 1 · Accueil | 2 · Puissance sur 24 h |
|---|---|
| ![Accueil, période HP, jours blanc et bleu, puissance et kWh du jour](docs/images/01-accueil.png) | ![Courbe de puissance, maximum, valeur actuelle et axe horaire](docs/images/02-puissance.png) |
| `Event TicPage=1` · Couleurs du contrat aujourd’hui et demain, HP/HC, heure, puissance **active** en W et énergie du jour en kWh. Le coût horaire suppose une puissance constante. | `Event TicPage=2` · Moyenne des mesures par tranche de 5 min, sur 288 tranches. Le maximum retient les pointes mesurées. En vert, le dernier point si disponible. Une interruption crée un trou, pas un zéro. |

| 3 · Installation | 4 · Consommation sur 7 jours |
|---|---|
| ![Tension, intensité, VA, puissance souscrite, marge et facteur de puissance](docs/images/03-installation.png) | ![Consommation par jour, moyenne et part du total de la veille](docs/images/04-historique.png) |
| `Event TicPage=3` · Tension, courant et facteur de puissance (FP). La jauge compare les **VA** mesurés aux VA souscrits. `LIBRE` est la différence, qui peut devenir négative. | `Event TicPage=4` · De J−6 à aujourd’hui. Les barres indiquent les kWh arrondis ; la moyenne utilise les jours renseignés, y compris le jour en cours. Le pourcentage compare aujourd’hui au **total de la veille**, pas à la même heure. |

| 5 · Tempo et EcoWatt | 6 · Budget |
|---|---|
| ![Sept jours de prévisions Tempo et trois indicateurs EcoWatt](docs/images/05-tempo.png) | ![Estimation en euros du jour, de la veille, des heures pleines et creuses et du mois](docs/images/06-budget.png) |
| `Event TicPage=5` · D’aujourd’hui à J+6, selon les données `TEMPO` disponibles. Les trois pastilles EcoWatt couvrent aujourd’hui, demain et J+2. Gris : donnée inconnue. Les prévisions peuvent différer de l’annonce du contrat en page 1. | `Event TicPage=6` · Écarts entre les six index Tempo, valorisés selon la grille. `EST. PARTIEL` rappelle que les périodes antérieures au premier relevé ne sont pas reconstituées. `ATTENTE INDEX` : les six index récents ne sont pas encore disponibles. |

| 7 · Diagnostic | 8 · Tarifs Tempo |
|---|---|
| ![Diagnostic local avec Wi-Fi, température, âge de la mesure et mémoire](docs/images/07-diagnostic.png) | ![Grille des six tarifs, période active surlignée et origine de la grille](docs/images/08-tarifs.png) |
| `Event TicPage=7` · Mode, état de la TIC, Wi-Fi, température ESP32, âge de la mesure, mémoire et durée de fonctionnement. `ERR` compte les erreurs détectées, `SAVE` est le numéro de sauvegarde. En [mode MQTT](docs/images/07-diagnostic-mqtt.png), les mesures système sont celles de la **source**, pas de l’afficheur. | `Event TicPage=8` · Prix en €/kWh : heures creuses à gauche, pleines à droite. La cellule verte correspond au contrat actif. La date est celle d’effet de la grille. `LOCAL` en bas signifie *grille embarquée*, même sur l’écran MQTT. |

Pour personnaliser les créneaux, comprendre les alertes, vérifier les topics ou restaurer une sauvegarde : **[Réglages et dépannage](docs/configuration.md)**.
