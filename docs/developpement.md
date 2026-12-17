# Génération et vérifications

[Retour à l’installation](../README.md) · [Données et préférences](configuration.md)

Les fichiers `src/*.inc` sont assemblés localement. `#@local` et `#@mqtt` délimitent les seules portions spécifiques, jusqu’à `#@end`. Modifier ces sources, puis exécuter `python3 tools/build.py`. Le lanceur est commun. L’archive MQTT remplace uniquement le nom du fichier à charger. L’ESP32 n’exécute aucun générateur.

## Reproduire les essais

Depuis la racine du projet, fournir `BERRY` (interpréteur Berry 1.1.0, révision du workflow), Python 3, Pillow et le fichier `glcdfont.c` de la police classique Adafruit GFX 1.11.9, téléchargé hors du dépôt. Le workflow indique la somme de contrôle et les commandes de compilation.[9][10]

```sh
export BERRY=/chemin/vers/berry
export PYTHONDONTWRITEBYTECODE=1
python3 tools/build.py --check
python3 tools/gallery.py /chemin/vers/glcdfont.c --check
python3 tools/build.py --check --dist dist
```

Retirer `--check` sur la galerie pour régénérer les PNG. Le générateur exécute le lanceur et les scripts dans une VM isolée avec des mesures synthétiques, une horloge et des périphériques simulés. Il reconstruit les commandes `DisplayText`, contrôle les coordonnées, la longueur et les 287 segments d’une journée complète, puis compare les pixels. Les tests approfondis de développement restent séparés du dépôt et des archives d’installation.

Le simulateur lance le vrai `autoexec.be` avec `berry -s -g` (mode strict et globales nommées comme dans Tasmota[16]), d’abord sans historique, puis dans une nouvelle VM avec la sauvegarde Tempo produite par la scène. Ne pas déplacer les temporaires de `tic_boot()` au niveau global : dans ce long script, la lecture des tarifs et l’enregistrement des commandes échouaient avec `-g` mais pas avec `-s` seul.

Le simulateur interprète le sous-ensemble de `DisplayText` utilisé ici, dont les tracés `L`, les rectangles pleins `R` et les rectangles arrondis pleins `U`. La police `f0` est la police classique GFX.[17] Il ne mesure pas les délais de dessin du contrôleur physique.

Le workflow `berry.yml` prépare les archives en tant qu’artefacts sur `main`, proposition de modification, lancement manuel ou contrôle hebdomadaire. Aucun tag, aucune Release, aucune mise à jour automatique de l’appareil. Un contrôle local du fichier YAML ne constitue pas un passage sur GitHub.

## Contrat de données

Le code de Nicolas Bernaerts définit `METER`, les index de `CONTRACT`, `CAL`, `ALERT` et la différence entre couleur de période et calendrier de midi. Les codes historiques et standard diffèrent selon le contrat.[2][7]

Les prévisions Tempo et EcoWatt sont distinctes des données de l’index. L’historique natif dépend du module compilé et ne remplace pas l’historique propre à l’afficheur.[4][3]

Le pilote MQTT de Tasmota réinscrit ses abonnements à la reconnexion. L’afficheur ne les duplique pas dans la boucle de rafraîchissement.[1][8]

Les cumuls sont enregistrés pour l’heure qui vient de se terminer. L’en-tête encode notamment le rang du jour dans l’année et l’heure locale. Le script ne prend pas la ligne d’initialisation sans date pour un relevé de minuit.[3][11]

Le module `webserver` expose notamment `arg_size`, `has_arg` et `header`. Le panneau s’appuie sur les contrôles d’administration et compare les en-têtes HTTP `Host` et `Referer` recueillis par Tasmota pour chaque soumission. Le firmware Téléinfo remplace le serveur HTTP standard : `HttpCheckPriviledgedAccess()` peut refuser un `Referer` absent sans envoyer de page. Le script redirige alors la navigation vers l’accueil **avant** le contrôle natif. En cas de refus natif, ne pas émettre de seconde réponse : une demande d’authentification peut déjà avoir été envoyée.[12][13][14][15]

## Intégration des modules

- **Serveur Web** : `src/web.inc` termine les deux scripts, après `web_info()`, `route_event()` et `apply_settings()`. Le pilote enregistre une route GET et une route POST sur `/tic-s3`. L’événement `web_add_handler` peut précéder le chargement différé. Hors de cet événement, le pilote vérifie le serveur et le réseau au chargement et à `network_up`, ou profite du rendu du menu administrateur pour rattraper une inscription manquée. Le drapeau `bound` évite les doublons. Vérifier les deux menus et les accès sans `Referer` après un démarrage à froid.[16] L’absence du module ne bloque pas le démarrage du tableau de bord. Aucun second `load()` n’est nécessaire.
- **CSV local** : `src/native.inc` est absent du script MQTT. Avec `native` activé, la boucle appelle `native_step()` au plus une fois par seconde, après synchronisation de l’heure. Les lectures sont limitées à 768 octets et 32 lignes par appel. `native_row()` reçoit les cumuls de fin d’heure ; `native_budget()` n’utilise que les références de minuit compatibles. Les fichiers sources sont ouverts en lecture seule. Les limites et les noms acceptés figurent dans [le guide](configuration.md).

## Essais indispensables sur l’écran de test

Sauvegarder avant le transfert, puis vérifier : chargement sans erreur Berry, mémoire libre au démarrage et après remplissage des historiques, cadence des mesures et fonctionnement des boutons pendant une mise à jour de tarifs. Sur l’écran déporté, contrôler la reprise après une perte réseau. Pour la validation locale, utiliser une carte d’essai qui reçoit effectivement la TIC. Les essais sur ordinateur ne démontrent ni la mémoire disponible sur l’ESP32, ni le câblage, ni le rendu exact, ni la réactivité d’un serveur distant.

## Sources

[1] https://tasmota.github.io/docs/Berry
[2] https://raw.githubusercontent.com/NicolasBernaerts/tasmota/f2b78d60f80b6c8ae4437ec0ae80296197b9e6e8/teleinfo/xdrv_98_teleinfo.ino
[3] https://raw.githubusercontent.com/NicolasBernaerts/tasmota/f2b78d60f80b6c8ae4437ec0ae80296197b9e6e8/teleinfo/xdrv_98_03_teleinfo_histo.ino
[4] https://raw.githubusercontent.com/NicolasBernaerts/tasmota/f2b78d60f80b6c8ae4437ec0ae80296197b9e6e8/teleinfo/xdrv_98_10_teleinfo_rte.ino
[7] https://raw.githubusercontent.com/NicolasBernaerts/tasmota/f2b78d60f80b6c8ae4437ec0ae80296197b9e6e8/teleinfo/xdrv_98_00_teleinfo_data.ino
[8] https://github.com/arendst/Tasmota/blob/v16.0.0/lib/libesp32/berry_tasmota/src/embedded/mqtt.be
[9] https://github.com/berry-lang/berry/commit/9f6fbc97da31881e12391b1c2812bd0b33500c12
[10] https://raw.githubusercontent.com/adafruit/Adafruit-GFX-Library/1.11.9/glcdfont.c
[11] https://raw.githubusercontent.com/NicolasBernaerts/tasmota/f2b78d60f80b6c8ae4437ec0ae80296197b9e6e8/common/support_calendar.ino
[12] https://raw.githubusercontent.com/arendst/Tasmota/v16.0.0/tasmota/tasmota_xdrv_driver/xdrv_52_3_berry_webserver.ino
[13] https://raw.githubusercontent.com/arendst/Tasmota/v16.0.0/tasmota/tasmota_xdrv_driver/xdrv_01_9_webserver.ino
[14] https://raw.githubusercontent.com/NicolasBernaerts/tasmota/f2b78d60f80b6c8ae4437ec0ae80296197b9e6e8/teleinfo/xdrv_01_9_webserver.ino
[15] https://raw.githubusercontent.com/arendst/Tasmota/v16.0.0/lib/libesp32/berry_tasmota/src/be_webserver_lib.c
[16] https://raw.githubusercontent.com/arendst/Tasmota/v16.0.0/tasmota/tasmota_xdrv_driver/xdrv_52_9_berry.ino
[17] https://tasmota.github.io/docs/Displays — Tasmota — DisplayText, primitives et police
