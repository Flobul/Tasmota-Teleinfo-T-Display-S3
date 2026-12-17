# Réglages et dépannage

[← Installation, boutons et galerie](../README.md)

## 1. Démarrage et source

`autoexec.be` contient uniquement le choix du fichier, les réglages Tasmota et le chargement différé. Cette commande est réappliquée à **chaque démarrage** :

```text
Backlog Sleep 10; SO73 1; SO13 0; SO1 0; SO11 0; ButtonDebounce 50; SO32 40; DisplayMode 0; TelePeriod 30
```

- `Sleep 10` et `ButtonDebounce 50` reprennent les réglages de réactivité des boutons. `SO73 1` dissocie les boutons des sorties ; `SO13 0` autorise les appuis multiples et `SO11 0` ne permute pas simple et double appui.
- `SO32 40` fixe le maintien à environ 4 s. `SO1 0` laisse les gestes système de Tasmota disponibles : éviter les répétitions rapides et les maintiens très prolongés.
- `DisplayMode 0` réserve l’affichage aux commandes `DisplayText`. Ne pas confondre avec `DisplayModel 17`, le pilote universel déjà configuré. Le lanceur ne change ni le modèle, ni la rotation, ni les broches.
- `TelePeriod 30` demande une télémétrie périodique toutes les 30 s. C’est un réglage Tasmota global, pas la fréquence de dessin. Si une autre intégration dépend d’une période différente, modifier le lanceur et garder une marge par rapport à `stale_seconds`.

Les préférences se placent dans `tic_config.json` à la racine. Sans fichier de configuration, les valeurs intégrées s’appliquent. Un script généré ne doit pas servir de sauvegarde des réglages.

### Compteur : `tic_local.be`

Les événements `Tele#METER`, `Tele#CONTRACT`, `Tele#TEMPO`, `Tele#ECOWATT`, `Tele#CAL`, `Tele#ALERT` et `Tele#ESP32` alimentent l’écran. `Status 11` complète le diagnostic local. Le script n’importe pas le module MQTT et n’ajoute aucun abonnement. Il ne désactive pas le client MQTT du firmware. Voir encore des publications `tele/…` ou des abonnements natifs `cmnd/…` est donc normal.

### Écran distant : `tic_mqtt.be`

Configurer le broker et ses identifiants dans Tasmota, jamais dans le fichier Berry. Chaque appareil doit avoir une identité MQTT distincte. La valeur par défaut suivante est le **préfixe publié par le compteur**, pas le topic propre à l’écran :

```berry
var source='tele/teleinfo_E30C90/'
```

Conserver le `/` final. En cas de `FullTopic` personnalisé, reprendre exactement la partie précédant `SENSOR` dans la console du compteur. Le script demande les cinq abonnements suivants, sans joker :

| Suffixe | Données utilisées |
|---|---|
| `LIVE` | Mesures rapides de `METER` si le firmware les publie. |
| `SENSOR` | Mesures, contrat, index, prévisions et température disponibles. |
| `RTE` | Prévisions `TEMPO` et `ECOWATT` complémentaires. |
| `STATE` | `Wifi.RSSI`, `Heap` et `UptimeSec` du compteur. |
| `LWT` | `Offline` invalide les valeurs courantes ; après `Online`, attendre une nouvelle trame. |

`TIC: abonnements demandes` confirme la demande, pas la réception. Le compteur peut alimenter l’écran par `SENSOR` même en l’absence de `LIVE`. Le mode local et le mode distant peuvent échantillonner à des rythmes différents : leurs courbes et leurs pointes ne seront pas forcément identiques.

## 2. Commandes et préférences

Dans la console **de l’écran à piloter**, exécuter une commande par ligne. Les événements ne réécrivent pas les préférences du fichier. `TicUp` et `TicDown` reproduisent les [boutons haut et bas](../README.md#boutons) : `10` pour un appui simple, `11` pour un double et `3` pour un appui long. La navigation manuelle parcourt toute la liste `visible`, indépendamment de la séquence `rotation_pages` du défilement automatique.

| Commande | Effet |
|---|---|
| `Event TicPage=1` à `Event TicPage=11` | Afficher la page indiquée et sortir du défilement automatique. |
| `Event TicUp=10` / `Event TicDown=10` | Page précédente / suivante. |
| `Event TicUp=11` / `Event TicDown=11` | Retour manuel à l’accueil / bascule du défilement. |
| `Event TicUp=3` / `Event TicDown=3` | Éclaircir / assombrir de 20 points. |
| `Event TicNight=0` / `Event TicNight=1` | Suspendre le planning et rétablir le niveau mémorisé si disponible / réappliquer le créneau courant. |
| `Event TicSave=1` | Demander une sauvegarde dès qu’une tranche valide existe. Vérifier la confirmation dans le journal. |
| `Event TicTarifs=1` | Demander une actualisation HTTPS, même si le contrôle automatique est désactivé. L’heure doit être valide. |
| `Event TicZoom=15`, `60`, `360`, `1440` | Puissance : 15 min, 1 h, 6 h ou **24 h**. La prochaine entrée dans la page reprend la durée configurée. |
| `Event TicCursor=0` à `287` | Lire la courbe de gauche à droite. `Event TicCursor=-1` masque le curseur. |
| `Event TicHistory=7`, `30`, `12` | Historique : semaine, 30 jours ou 12 mois. |
| `Event TicView=0`, `1`, `2` | Vue par défaut / détail 1 / détail 2. Essayer page 7 puis vue 2 pour le journal, page 6 puis vue 1 pour la projection. |

### Configuration Web facultative

Sur un réseau de confiance, protéger l’administration de l’appareil avec `WebPassword` avant utilisation. Ne pas exposer l’interface sur Internet. Le tableau de bord utilise le contrôle d’accès de Tasmota : il ne crée ni compte ni mot de passe supplémentaire.

Ouvrir **l’accueil Tasmota du T-Display-S3** en HTTP par son adresse IP locale, en mode administrateur. Pour le mode MQTT, c’est l’adresse de l’afficheur, pas celle du compteur. Attendre le lancement du script, puis actualiser l’accueil et cliquer sur **T-Display S3**. Le même bouton figure sous **Configuration**. Avec la protection d’origine active, une ouverture directe de `/tic-s3` sans `Referer` renvoie vers le bouton de l’accueil ; la version initiale 3.0.0 pouvait rester sans réponse. Ne pas désactiver la protection pour contourner ce refus.

Utiliser **Pilotage temporaire** pour afficher directement une page, changer le zoom, l’historique, la vue ou déplacer le curseur. Pour revenir à 24 h, choisir 1440 minutes. La tension reste sur 24 h. Ces commandes ne modifient pas le JSON.

Déplier **Réglages au démarrage** pour personnaliser la rotation, les pages, les seuils, le budget, la luminosité et, suivant le mode, la lecture CSV ou le préfixe du compteur. Conserver les crochets des listes. Après **Enregistrer**, attendre la confirmation puis redémarrer manuellement ; le panneau empêche une seconde sauvegarde avant le redémarrage. Pour sauvegarder ou restaurer ses réglages sur ordinateur, télécharger ou redéposer `tic_config.json` par le gestionnaire de fichiers. Ne pas y mettre de secret.

**Si le panneau ne s’ouvre pas :**

- **« Fichier introuvable » et erreur Berry au démarrage** : si la console indique `unsupported operand type(s) for -: 'real' and 'string'` ou `'string' value is not callable`, le script peut s’être arrêté avant de créer la page. Sauvegarder les fichiers, remplacer uniquement `tic_local.be` ou `tic_mqtt.be` par le script corrigé du même mode et redémarrer. Ne pas supprimer les historiques, les tarifs ni les réglages JSON. `/tic-s3` est une adresse créée par le script, pas un fichier à transférer.
- **Bouton absent ou erreur 404** : recharger l’accueil après `TIC v3.0.0 LOCAL : pret` ou `TIC v3.0.0 MQTT : pret`. Ce message concerne l’écran. Dans les scripts corrigés, `TIC: Web pret /tic-s3` confirme l’enregistrement des deux routes, pas une requête réussie. `TIC: Web desactive` indique que `"web": false` est actif. En cas de `TIC: Web indisponible` ou `TIC: routes Web indisponibles`, noter l’erreur qui suit.
- **Page blanche, retour à l’accueil ou `Referer ... denied`** : repartir de l’accueil et cliquer sur le bouton dans le même onglet. Éviter les favoris pointant vers le panneau et les alias de serveur. Une soumission sans en-tête `Referer` ou provenant d’un autre hôte ne modifie aucun réglage.
- **Diagnostic sans modification** : dans la console Tasmota, saisir `Br import webserver as w; print(w.state(), w.HTTP_ADMIN, tasmota.is_network_up(), tasmota.get_option(128))`. Les deux premières valeurs doivent être égales pour le mode administrateur, la troisième indique si le réseau est actif. La dernière vaut `0` quand le contrôle de provenance est actif. Une erreur d’import signale un problème de disponibilité du module Berry `webserver`. Ne pas recharger le script à la main.

La console reste disponible sans ce module. Pour retirer le panneau, mettre `"web": false` dans le JSON puis redémarrer.

### Préférences persistantes

Exemple minimal, commun aux deux modes. Adapter l’objectif et la séquence à ses besoins. Les clés absentes reprennent les valeurs par défaut ; les clés inconnues, les chaînes à la place des nombres et les intervalles incohérents font refuser **l’ensemble du fichier**. En cas d’erreur au démarrage, le script essaie `tic_config_b.json`, puis les valeurs intégrées. Un fichier modifié à la main ne crée pas automatiquement de copie de secours.

```json
{
  "zoom": 1440,
  "history": 7,
  "auto_mode": false,
  "rotation_pages": [1, 2, 1, 5, 6],
  "rotation_sec": 10,
  "home_sec": 60,
  "budget": 0,
  "load_kwh": 1,
  "warn_pct": 80,
  "danger_pct": 95,
  "night_enabled": true,
  "light_plan": [[7,60],[9,100],[19,80],[21,60],[22,40]]
}
```

- `visible` : liste des numéros accessibles, sans doublons, commençant par 1. Les onze pages sont autorisées par défaut ; les pages exclusivement Tempo sont retirées pour les autres contrats. `rotation_pages` accepte les répétitions (24 entrées au plus) et ignore les pages masquées ; la séquence intégrée est 1 à 6. `rotation_sec` : 3 à 600 s ; `home_sec` : 5 à 3 600 s. `view` : 0 à 2.
- `light_plan` : heures locales entières croissantes de 0 à 23, niveaux de 40 à 100 %. Avant le premier créneau, le dernier s’applique. Le réglage manuel reste en place jusqu’au créneau suivant. Ce n’est pas une mesure de lumière ambiante.
- En déporté uniquement : `"source": "tele/teleinfo_E30C90/"`. Aucun identifiant de connexion dans le JSON. Changer de source impose de sauvegarder les historiques avant redémarrage.
- `warn_pct` et `danger_pct` : seuils relatifs à la puissance souscrite, 80 et 95 % par défaut, hystérésis de trois points. `PMAX` est un seuil distinct du pic réellement observé. `watts_limits` : quatre seuils croissants pour la couleur des watts. `warn_load`, `warn_danger`, `warn_lost`, `warn_tempo`, `warn_ecowatt` : booléens. Les alertes natives `ALERT` restent indépendantes de ces options. Les six derniers événements restent en mémoire vive ; les barres latérales du bas reprennent la couleur de l’alerte, son texte apparaît sur l’accueil.
- `stale_seconds` : de 10 à 900 s, 120 s par défaut. Laisser une marge par rapport à la cadence de publication. Les informations RTE expirent après 6 h au maximum ou au changement de date locale. Une prévision seule ne déclenche pas l’alerte « demain rouge ».

## 3. Mesures et historiques

`W` et `P` sont les totaux ; à défaut, le script additionne les phases disponibles seulement si elles sont toutes présentes. Les seuils triphasés se comparent à la phase la plus chargée. `PW` et `PP` décrivent l’injection ; `PTDAY` en donne le cumul journalier. L’injection n’est ni soustraite des achats ni valorisée au tarif de consommation.

Les courbes rapides restent en RAM. La puissance sur 24 h combine 288 moyennes de 5 minutes et les pics correspondants. La courbe de tension conserve le dernier relevé de chaque tranche, tandis que les extrêmes du jour utilisent toutes les mesures reçues depuis minuit. Une interruption crée un trou. La comparaison horaire utilise les cumuls proches du début de l’heure, pas le total d’hier. Les valeurs des jours et des mois incomplets ne sont pas extrapolées sur le graphique. Un changement d’heure peut répéter ou supprimer un repère local ; les tranches de puissance utilisent l’UTC.

Le talon utilise le 20ᵉ percentile des moyennes de cinq minutes de 1 h à 5 h, à partir de 24 tranches renseignées. Il dépend des échantillons reçus. L’extrapolation annuelle utilise le prix moyen observé sur les index du mois, hors abonnement. Les min/max et les alertes ne remplacent pas un appareil de mesure certifié.

En MQTT, les paquets horodatés trop anciens, trop en avance ou arrivant dans le désordre sont ignorés. Régler la même heure locale sur les deux appareils. Sans `Time`, notamment pour `LIVE`, seule l’heure de réception est disponible : éviter de conserver des messages de mesures sur le broker. Deux échantillons identiques à moins de 1,2 s d’intervalle ne comptent qu’une fois dans les moyennes.

### Contrat et tarifs

`kind` vaut `AUTO`, `TEMPO`, `BASE`, `HCHP` ou `EJP`. En cas de tarif non reconnu, vérifier les noms des index. Pour les contrats autres que Tempo, fournir ses propres prix TTC en euros/kWh : `base` (une valeur), `hchp` (HC puis HP) ou `ejp` (normal puis pointe). Une liste vide signifie prix indisponible : la grille Tempo n’est pas utilisée à la place. `budget` est un objectif mensuel en euros, 0 le masque. `load_kwh` indique la quantité d’énergie à comparer. `hours` est une paire d’heures locales `[début HP, début HC]` ; par défaut 6 et 22 pour Tempo, aucune plage supposée pour HP/HC. La comparaison est masquée si l’horaire est inconnu ou contredit la période reçue. Elle ne modélise pas les contrats à plusieurs plages ni une charge à cheval sur plusieurs périodes.

Pour Tempo, `CONTRACT.color` avec `hour` détermine le prix en cours ; `CAL` peut compléter l’information. `tday` et `tmrw` décrivent les journées du calendrier. Pour imposer une grille manuelle, `tempo` attend six valeurs : HC puis HP de chaque couleur, dans l’ordre bleu, blanc, rouge. `show_hourly` pilote le coût horaire. `include_subscription` vaut `false` par défaut. En l’activant, renseigner `subscription` avec le montant mensuel réel : le forfait intégré ne s’adapte pas automatiquement à la puissance souscrite.

En l’absence de grille manuelle, `auto_prices` autorise un contrôle HTTPS hebdomadaire pour Tempo, avec une nouvelle tentative au plus tôt six heures après échec. La grille de secours intégrée est datée : vérifier qu’elle correspond au contrat. Le script essaie l’historique EDF_Simulateur_Prix puis API Couleur Tempo, conserve la grille en cas d’échec et utilise les fichiers `tic_tarifs.json` / `tic_tarifs_b.json`. L’appel est synchrone et peut retarder le rafraîchissement. Désactiver cette option pour fonctionner sans accès Internet aux tarifs.

### Import de l’historique du firmware — mode local uniquement

L’import est **désactivé par défaut**. Ne l’activer que si les CSV à la racine correspondent à ce compteur. Sélectionner **Historique natif → Oui** ou ajouter `"native": true` au JSON. Après redémarrage et synchronisation de l’heure, le script cherche l’année précédente puis l’année en cours. Il lit progressivement les fichiers, sans les modifier ni les renommer. Le journal donne le nombre de lignes retenues (`TIC CSV`). Sur une année complète, l’opération peut prendre plusieurs minutes.

- Un fichier par année : le premier reconnu contenant des lignes valides est utilisé. Modèles recherchés : `teleinfo-<code>-AAAA.csv` avec `BBR`, `TEMPO`, `Tempo`, `TEMPOAP7`, `TempoAP7`, `BASE`, `HC..`, `HCHP`, `HEURESCREUSES`, puis l’ancien `teleinfo-AAAA.csv`. Si plusieurs contrats coexistent, vérifier le fichier retenu avant d’interpréter les résultats. Un autre nom, un format incompatible ou des cumuls hors plage ne sont pas importés.
- Les index de fin d’heure servent à compléter les cases manquantes de l’historique. Une journée nécessite deux fins de journée consécutives ; aucune estimation à partir d’une ligne isolée. Les relevés du tableau de bord restent prioritaires. Le CSV ne reconstitue pas les mesures de puissance ou de tension sur cinq minutes.
- Seuls les fichiers `BBR`, `TEMPO` ou `Tempo` à six index cohérents avec les index courants peuvent compléter les références du budget. Les autres servent au total uniquement. Un budget reconstitué utilise la grille disponible, pas une facture historique.

### Reprise et sauvegarde

Une sauvegarde périodique alterne entre `tic3_LOCAL0.json` et `tic3_LOCAL1.json` ou leurs équivalents `tic3_MQTT0.json` et `tic3_MQTT1.json`. Le mode et le préfixe du compteur distant sont contrôlés. À défaut de sauvegarde v3 compatible, le script peut lire une sauvegarde `tic2_…` sans la remplacer. Si l’heure n’est pas encore synchronisée, il attend avant de reprendre les journées et d’écrire la première sauvegarde v3. Les relevés plus récents restent prioritaires. Ne jamais mélanger les fichiers de deux compteurs. Pour revenir en arrière, restaurer l’ancien script, son lanceur et ses propres sauvegardes.

Pour un pic récupéré de la version 2 sans heure précise, le graphique conserve la puissance maximale et indique `PIC --:--` plutôt que d’inventer une heure.

Le budget part des différences entre index. En mode `AUTO`, une fois les premiers index reçus, un changement de contrat nécessite tous les index valides du nouveau contrat. Une trame incomplète ne remet donc pas les compteurs du budget à zéro. Une première observation en cours de journée est marquée partielle. Après rupture, remise à zéro ou changement de journée non observé, le script ne reporte pas tout l’écart d’index sur le nouveau jour. La projection nécessite un début de mois connu et au moins 24 h écoulées. Ce sont des estimations, pas une facture.

## 4. Dépannage rapide

| Symptôme | Premier contrôle |
|---|---|
| `TIC demarrage impossible` ou `BRY: failed to load` | Comparer `tic_file` et le nom du fichier à la racine. Retélécharger le fichier depuis l’appareil et le comparer à l’original ; éviter le collage de longs scripts. Vérifier Berry et le module requis. |
| Écran vide ou textes superposés | Vérifier le pilote, le format 320 × 170, `DisplayMode 0`, les anciennes règles et les doubles chargements. Après sauvegarde, tester `DisplayText [Bi0zf0s2Ci1x10y10]TEST TIC`, puis `Event TicPage=1`. |
| `ATTENTE` en local | Regarder si la télémétrie périodique contient `METER.W1`. Un simple `Status 10` ne valide pas le déclenchement de `Tele#METER`. |
| `OFFLINE` ou `TIC ABSENTE` en déporté | Vérifier le broker, la casse du préfixe, ses droits de lecture, `LWT` et une nouvelle trame `LIVE` ou `SENSOR`. |
| `--`, historique vide ou luminosité décalée | Vérifier heure, fuseau, NTP, fraîcheur et présence du champ attendu. `--` ne signifie pas zéro. |
| `ATTENTE INDEX` | Vérifier la présence simultanée des index entiers du contrat (six pour Tempo) dans `CONTRACT`, même lorsque l’un vaut zéro. |
| Erreur HTTPS | Vérifier horloge et accès Internet. Contrôler l’état final de la page 8 : une erreur de la première source peut être suivie d’un succès de la seconde. |
| Les boutons ne répondent pas comme prévu | Vérifier les pages visibles, puis tester `Event TicDown=10` et `Event TicUp=11`. Si la console fonctionne, contrôler `SO73`, `SO13`, `SO11`, `SO32`, `ButtonDebounce` et les affectations Button1 (bas) et Button2 (haut). |

**Validation de cette version.** Tests locaux avec Berry 1.1.0, environnement Tasmota simulé et relecture de trames : chargement des deux modes, navigation, perte de source, historiques, tarifs et horaires. Aucun transfert automatique vers un appareil. Après installation, contrôler le premier relevé, les boutons, le rendu et la reprise de l’historique après redémarrage.