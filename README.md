# Téléinfo sur LilyGO T-Display-S3

**Tableau de bord 3.0.0 · Scripts Berry · Écran 320 × 170**

Suivre la puissance, la consommation et le budget Tempo sur l’écran du compteur ou sur un deuxième afficheur. Les deux modes proposent jusqu’à onze pages avec les mêmes boutons. La courbe de puissance s’ouvre sur **24 h**. Les autres échelles et les réglages sont accessibles sans appui supplémentaire.

[Compatibilité](#compatibilité) · [Installation](#installation) · [Boutons](#boutons) · [Les onze pages](#les-onze-pages) · [Réglages et dépannage](docs/configuration.md)

## Quel fichier pour quel écran ?

| Usage | Fichiers à la racine de l’appareil | Valeur de `tic_file` dans `autoexec.be` |
|---|---|---|
| **Local** — carte raccordée au compteur par une interface TIC | [`autoexec.be`](autoexec.be) + [`tic_local.be`](tic_local.be) | `'tic_local.be'` par défaut |
| **Déporté** — deuxième écran, sans raccordement au compteur | [`autoexec.be`](autoexec.be) + [`tic_mqtt.be`](tic_mqtt.be) | `'tic_mqtt.be'` |

Le mode **local** lit les événements `Tele#…` de Tasmota. Le script ne s’abonne à aucun topic et ne coupe pas les publications natives, qui restent utilisables par Jeedom et par l’écran distant. Le mode **déporté** s’abonne aux données du compteur sur un broker MQTT commun. Le premier écran n’a pas besoin d’exécuter ce tableau de bord pour que le second fonctionne : il doit publier les bonnes données.

## Compatibilité

Le firmware de référence pour le **LilyGO T-Display-S3** associe [**Tasmota 16.0.0 « Theo »**](https://github.com/arendst/Tasmota/releases/tag/v16.0.0) et **Téléinfo 16.0 de Nicolas Bernaerts**. La version publiée par Flobul le 14 décembre 2026 porte le tag [`Tasmota-v16.0.0-TeleinfoExt-16.0`](https://github.com/Flobul/Tasmota-build-teleinfo-NicolasBernaerts/releases/tag/Tasmota-v16.0.0-TeleinfoExt-16.0).

**Quelle version de Téléinfo ?** Le [commit `f2b78d6`](https://github.com/NicolasBernaerts/tasmota/commit/f2b78d60f80b6c8ae4437ec0ae80296197b9e6e8) s’intitule `v16.2beta6`, mais son fichier [`teleinfo/user_config_override.h`](https://github.com/NicolasBernaerts/tasmota/blob/f2b78d60f80b6c8ae4437ec0ae80296197b9e6e8/teleinfo/user_config_override.h#L261-L263) déclare `EXTENSION_VERSION "16.0"`. C’est cette valeur qui identifie l’extension intégrée au firmware de référence.

- **Local** : le T-Display-S3 raccordé au compteur doit fournir les sections `METER` et `CONTRACT`. Vérifier l’option [**Consommation & Production**](https://github.com/NicolasBernaerts/tasmota/blob/f2b78d60f80b6c8ae4437ec0ae80296197b9e6e8/teleinfo/README.md#L188) (`EnergyConfig meter=1`) côté compteur. La section `ENERGY` seule ne suffit pas.
- **Déporté** : c’est le compteur qui doit publier ces données. L’afficheur utilise Berry, l’écran et MQTT ; il n’a pas besoin d’une entrée TIC câblée.

**Essais sur matériel.** La réception MQTT, l’affichage, les boutons et la luminosité ont été vérifiés avant la séparation des scripts. Pour comparer votre firmware, voici la ligne de démarrage de l’écran de test :

```text
TasmoTeleinfoS3 Version 16.0.0(tasmota32)-3.3.12(2026-12-14T12:53:29)
```

**Tableau de bord 3.0.0.** La version 3.0.0 a été essayée sur un ESP32. Le panneau Web reste à confirmer sur la carte. Les deux modes, local et déporté MQTT, ont aussi été testés avec Berry 1.1.0, Tasmota simulé et des trames réelles rejouées. Les versions indiquées sont celles des essais, pas des versions minimales. La compatibilité avec Tasmota standard n’a pas été vérifiée.

## Installation

**Prérequis.** Un T-Display-S3 déjà configuré en paysage, avec Tasmota pour ESP32, Berry, gestionnaire de fichiers, `DisplayText`, `DisplayDimmer` et boutons fonctionnels. Écran de référence : ST7789, `DisplayModel 17`, rotation 2. Ce projet ne flashe pas le firmware et ne modifie ni les GPIO ni le pilote TIC. Le mode local suppose une Téléinfo opérationnelle. Le mode distant exige MQTT. Une horloge locale synchronisée est nécessaire pour les historiques, les horaires et les tarifs.

1. **Sauvegarder.** Télécharger la configuration Tasmota, l’ancien `autoexec.be`, ses dépendances et les éventuels JSON. Si l’ancien tableau de bord fonctionne déjà, lancer `Event TicSave=1` et attendre `TIC sauvegarde OK` avant de le remplacer. Vérifier `Rule1`, `Rule2` et `Rule3` : retirer uniquement les anciens dessins `DisplayText` concurrents. Le lanceur ne désactive aucune règle.
2. **Choisir le mode.** Avec les sources du dossier, conserver `var tic_file='tic_local.be'` pour le compteur. Pour l’écran distant, remplacer cette ligne par `var tic_file='tic_mqtt.be'` et vérifier le préfixe `source` (éventuellement dans `tic_config.json`). Dans les archives d’installation par mode, le lanceur est déjà réglé. Ne pas modifier `var mode`.
3. **Téléverser deux fichiers.** Décompresser sur l’ordinateur. Dans le gestionnaire de fichiers de Tasmota, envoyer d’abord le fichier `tic_…be` choisi, puis `autoexec.be`, à la racine. Utiliser le transfert de fichiers et conserver les noms exacts. Ne pas ajouter de second `load()` ni conserver un ancien appel à `tic_v2.be`.
4. **Démarrer.** Entrer `Restart 1` dans la console Tasmota. Le lanceur attend 6 s avant les réglages, puis 4 s avant le chargement. Le premier dessin est programmé 2,5 s plus tard. Il peut précéder les mesures : laisser passer une période de télémétrie.
5. **Vérifier.** Chercher `TIC v3.0.0 LOCAL : pret` ou `TIC v3.0.0 MQTT : pret`, puis `TIC: METER W1 recu`. La première ligne confirme le chargement, la seconde l’arrivée de la puissance. Entrer `Event TicPage=7` pour contrôler la source, puis `Event TicPage=1` pour revenir à l’accueil. Ne pas refaire `Br load(...)` après un démarrage réussi.

> **Migration depuis la version monofichier** : l’ancien `autoexec.be` contenait toute l’application. Le nouveau est seulement un lanceur ; le déposer seul ne suffit pas. Pour revenir en arrière, remettre les fichiers sauvegardés, restaurer les réglages et règles modifiés si nécessaire, puis redémarrer. Ne pas effacer l’historique.

## Boutons

Les boutons parcourent **toutes les pages visibles** dans les deux modes. Les pages masquées ou incompatibles avec le contrat sont ignorées. Après la dernière page, on revient à l’accueil ; depuis l’accueil, le bouton haut rejoint la dernière page.

| Appui | Bouton haut (`Button2`, GPIO 14) | Bouton bas (`Button1`, GPIO 0) |
|---|---|---|
| Simple | Page précédente | Page suivante |
| Double | Accueil et arrêt du défilement | Activer ou arrêter le défilement automatique |
| Long | Luminosité +20 points | Luminosité −20 points |

En mode manuel, le repère est cyan et l’accueil revient après 60 s sans action. En automatique, le repère est vert et le défilement suit la séquence configurée (par défaut, pages 1 à 6 toutes les 10 s). Un appui long ajuste la luminosité entre 40 et 100 %. Relâcher dès que le niveau s’affiche. Les **24 h** correspondent au zoom par défaut de la courbe de puissance, page 2.

**Zoom, curseur et vues détaillées** : protéger l’administration Tasmota par mot de passe, puis ouvrir l’accueil de l’écran par son adresse IP locale. Une fois le script chargé, actualiser la page et cliquer sur **T-Display S3** (également dans **Configuration**). Ne pas saisir `/tic-s3` dans la barre d’adresse : sans page d’origine, Tasmota peut refuser l’accès. Sans panneau Web, `Event TicZoom=60` dans la console affiche la dernière heure et `Event TicZoom=1440` revient à 24 h. [Accès au panneau et dépannage](docs/configuration.md#configuration-web-facultative).

## Les onze pages

Ces rendus proviennent des commandes `DisplayText` émises par Berry avec des données d’illustration. Ce ne sont pas des photos du matériel. La couleur d’aujourd’hui est distincte de celle du tarif en cours. Les champs absents affichent `--`.

| Écran | Lecture |
|---|---|
| ![Accueil](docs/images/01-accueil.png) | **1 · Accueil** — Puissance, tendance, consommation du jour. Tarif actif en haut, annonce de demain ou prévision identifiée ; `*` signale un désaccord. |
| ![Puissance](docs/images/02-puissance.png) | **2 · Puissance** — 24 h par défaut. Chaque point représente une moyenne de tranche ; le pic est un maximum mesuré, pas celui des moyennes. Zoom et curseur par commande. |
| ![Installation](docs/images/03-installation.png) | **3 · Installation** — Tension, intensité, VA et marge sur la phase la plus chargée. La seconde vue précise le pic du jour, son heure, le seuil et l’injection si disponible. |
| ![Historique](docs/images/04-historique.png) | **4 · Historique** — 7 jours, 30 jours ou 12 mois. Comparaison à l’heure ronde commune si les relevés existent. Les périodes absentes ne sont pas comptées comme des zéros. |
| ![Tempo et EcoWatt](docs/images/05-tempo.png) | **5 · Tempo et EcoWatt** — Annonce de la section contrat en priorité ; prévisions en complément. `ECART` indique que les deux couleurs de demain diffèrent. Les pastilles concernent trois jours. |
| ![Budget](docs/images/06-budget.png) | **6 · Budget** — Coûts estimés, répartition de la dépense, projection si le début de mois est connu. Les données partielles sont signalées. |
| ![Diagnostic](docs/images/07-diagnostic.png) | **7 · Diagnostic** — Le bandeau indique le mode, LOCAL ou MQTT. En local, `Status 11` complète la télémétrie. En [mode MQTT](docs/images/07-diagnostic-mqtt.png), le Wi-Fi affiché est celui de la source ; la vue détaillée indique celui de l’écran. |
| ![Grille Tempo](docs/images/08-tarifs.png) | **8 · Grille Tempo** — Période active sur fond vert. Date du barème et état de la récupération. |
| ![Talon nocturne](docs/images/09-talon.png) | **9 · Talon nocturne** — Estimation de la charge permanente, évolution et extrapolation si elle reste constante. Ce n’est pas une prévision de facture. |
| ![Tension](docs/images/10-tension.png) | **10 · Tension** — Courbe sur 24 h de la phase 1, plage observée, facteur de puissance et événements. |
| ![Décaler un usage](docs/images/11-decalage.png) | **11 · Décaler un usage** — Coûts comparés pour une quantité d’énergie configurable, au tarif en cours et à la période suivante si connue. Aucune commande électrique. |

## Pour aller plus loin

- [Guide de configuration, commandes et dépannage](docs/configuration.md)
- [Génération depuis les sources, tests et archives](docs/developpement.md)
- [Changements](CHANGELOG.md)

Les scripts sont autonomes. **Ne pas installer** `src/`, `tools/`, les images ou le dossier `.github` sur le T-Display-S3.
