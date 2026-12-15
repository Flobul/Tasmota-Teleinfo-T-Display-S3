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

Les options de l’afficheur se changent au début du **script chargé**. Après modification, transférer ce fichier puis redémarrer. Le fichier inutilisé n’a aucun effet.

### Compteur : `tic_local.be`

Les événements `Tele#METER`, `Tele#CONTRACT`, `Tele#TEMPO`, `Tele#ECOWATT` et `Tele#ESP32` alimentent l’écran. `Status 11` complète le diagnostic local. Le script n’importe pas le module MQTT et n’ajoute aucun abonnement. Il ne désactive pas le client MQTT du firmware. Voir encore des publications `tele/…` ou des abonnements natifs `cmnd/…` est donc normal.

### Écran distant : `tic_mqtt.be`

Configurer le broker et ses identifiants dans Tasmota, jamais dans le fichier Berry. Chaque appareil doit avoir une identité MQTT distincte. La variable suivante est le **préfixe publié par le compteur**, pas le topic propre à l’écran :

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

Dans la console **de l’écran à piloter**, exécuter une commande par ligne. Les événements ne réécrivent pas les préférences du fichier.

| Commande | Effet |
|---|---|
| `Event TicPage=1` à `Event TicPage=8` | Afficher la page indiquée et sortir du défilement automatique. |
| `Event TicUp=10` / `Event TicDown=10` | Page précédente / suivante. |
| `Event TicUp=11` / `Event TicDown=11` | Retour manuel à l’accueil / bascule du défilement. |
| `Event TicUp=3` / `Event TicDown=3` | Éclaircir / assombrir de 20 points. |
| `Event TicNight=0` / `Event TicNight=1` | Suspendre le planning et rétablir le niveau mémorisé si disponible / réappliquer le créneau courant. |
| `Event TicSave=1` | Demander une sauvegarde dès qu’une tranche valide existe. Vérifier la confirmation dans le journal. |
| `Event TicTarifs=1` | Demander une actualisation HTTPS, même si le contrôle automatique est désactivé. L’heure doit être valide. |

### Défilement et luminosité

`auto_mode=false` démarre en manuel. `home_sec=60` et `rotation_sec=10` sont en secondes. `rotation_pages=[1,2,3,4,5,6]` peut devenir `[1,2,1,3,5,8]` pour revoir l’accueil plus souvent. Ne pas ajouter de numéro hors de 1 à 8.

```berry
var min_light=40
var night_enabled=true
var light_plan=[[7,60],[9,100],[19,80],[21,60],[22,40]]
```

| Heure locale | 07 h → 09 h | 09 h → 19 h | 19 h → 21 h | 21 h → 22 h | 22 h → 07 h |
|---|---:|---:|---:|---:|---:|
| Luminosité | 60 % | 100 % | 80 % | 60 % | 40 % |

Classer les heures entières de 0 à 23 par ordre croissant. Avant la première heure, le dernier créneau s’applique. Le planning attend l’heure Tasmota ; aucun capteur de lumière n’est requis. Un réglage manuel tient jusqu’au changement de créneau. Pour une désactivation durable, régler `night_enabled=false` dans le fichier.

### Puissance et alertes

`watts_limits=[500,1000,2000,4000]` colore la puissance **active** `W1` : bleu jusqu’à 500 W, vert jusqu’à 1 000, jaune jusqu’à 2 000, orange jusqu’à 4 000, rouge au-delà. `power_colors=false` désactive ces paliers. `show_marker`, `show_comparison` et `show_hourly` commandent respectivement le dernier point, la comparaison à hier et le coût horaire.

Les alertes de charge utilisent en revanche la puissance **apparente** : `100 × P1 / PSUB`. L’accueil affiche un seul message à la fois. Sur les autres pages, les traits colorés en bas invitent à revenir à la page 1. Par priorité décroissante :

1. `TIC ABSENTE` : absence de `W1` depuis `stale_seconds=120` s, ou annonce `Offline` en déporté (`warn_lost`).
2. `RISQUE` : au moins `danger_pct=95` % (`warn_danger`).
3. `ECOWATT ROUGE` aujourd’hui (`warn_ecowatt`).
4. `CHARGE` : au moins `warn_pct=80` % (`warn_load`).
5. `ECOWATT ORANGE` aujourd’hui (`warn_ecowatt`).
6. `DEMAIN ROUGE` selon `CONTRACT.tmrw` (`warn_tempo`).

Ce sont des indications visuelles, sans action sur une sortie. Les données instantanées expirent individuellement. La page 1 lit `CONTRACT.tday`, `CONTRACT.tmrw` et `hour` ; la page 5 lit le calendrier `TEMPO`. Les deux sources peuvent annoncer des couleurs différentes.

## 3. Historique, budget et tarifs

L’affichage est prévu pour les champs monophasés `W1`, `P1`, `U1`, `I1`, `C` et `PSUB` ; il ne somme pas les phases. `TDAY` et `YDAY` sont en Wh. Les tranches sans mesure restent vides. Les sept jours se remplissent progressivement : aucun historique n’est téléchargé depuis Jeedom.

**Budget Tempo.** Les six index entiers en Wh sont `HC BLEU`, `HP BLEU`, `HC BLANC`, `HP BLANC`, `HC ROUGE` et `HP ROUGE`. Pour chaque période, le script multiplie l’écart d’index en kWh par le tarif correspondant. Le relevé initial fixe la référence : un premier démarrage à midi n’inclut pas les heures précédentes dans le coût. À minuit, le dernier relevé complet de la veille sert de limite si les index se suivent dans la même session, à moins de `stale_seconds` d’intervalle. Si une interruption plus longue ou un redémarrage sépare les deux journées, le premier relevé complet du jour devient la nouvelle référence : `HIER` affiche `--` plutôt que d’attribuer toute la consommation manquante à aujourd’hui. Le cumul du mois reste valable si le mois et les index sont continus. Un recul d’index recrée les références. La page 6 est une estimation, pas une facture.

- `include_subscription=false` par défaut. Si activé, mettre `subscription` à son abonnement mensuel en euros. Les totaux incluent alors un prorata calendaire ; les lignes HP/HC et le coût en €/h restent hors abonnement.
- La grille de départ `rates` suit l’ordre des six index. Le profil de lecture GitHub cible **9 kVA**. Contrôler son contrat avant d’interpréter les montants. La date affichée est la date d’effet, et non le jour du dernier téléchargement.
- Avec `auto_prices=true`, contrôle chaque minute de l’échéance : mise à jour après 7 jours depuis le dernier succès et nouvelle tentative après 6 h en cas d’échec. Par défaut : historique JSON de JC144 sur GitHub puis API Couleur Tempo (`github_first=true`). Une mise à jour valide préserve les coûts déjà comptés. Si les deux sources échouent, la dernière grille est conservée. `auto_prices=false` coupe les demandes automatiques, pas la lecture du cache.
- Page 8 : `LOCAL` = grille initiale ou restaurée avec l’historique ; `CACHE` = grille relue dans le cache ; `GITHUB OK` / `API OK` = actualisation réussie ; `ECHEC - GRILLE CONSERVEE` = aucune mise à jour acceptée.

**Fichiers créés sur l’appareil.** Le premier enregistrement automatique intervient après acquisition et contrôle périodique. Ensuite, les modifications sont enregistrées environ toutes les 30 min, ainsi que lors de certaines mises à jour tarifaires. Deux fichiers alternent ; la copie valide la plus récente est relue au démarrage.

| Usage | Fichiers à conserver |
|---|---|
| Historique local | `tic2_LOCAL0.json`, `tic2_LOCAL1.json` |
| Historique déporté | `tic2_MQTT0.json`, `tic2_MQTT1.json` |
| Cache des tarifs | `tic_tarifs.json`, `tic_tarifs_b.json` |

Le mode distant associe aussi son historique au préfixe `source`. **Sauvegarder avant de le changer** : les mêmes noms de fichiers seront réutilisés pour la nouvelle source. Pour restaurer, remettre les deux copies compatibles dans la racine de l’appareil correspondant, puis redémarrer. Ne pas mélanger les compteurs.

## 4. Dépannage rapide

| Symptôme | Premier contrôle |
|---|---|
| `TIC demarrage impossible` ou `BRY: failed to load` | Comparer `tic_file` et le nom du fichier à la racine. Retélécharger le fichier depuis l’appareil et le comparer à l’original ; éviter le collage de longs scripts. Vérifier Berry et le module requis. |
| Écran vide ou textes superposés | Vérifier le pilote, le format 320 × 170, `DisplayMode 0`, les anciennes règles et les doubles chargements. Après sauvegarde, tester `DisplayText [Bi0zf0s2Ci1x10y10]TEST TIC`, puis `Event TicPage=1`. |
| `ATTENTE` en local | Regarder si la télémétrie périodique contient `METER.W1`. Un simple `Status 10` ne valide pas le déclenchement de `Tele#METER`. |
| `OFFLINE` ou `TIC ABSENTE` en déporté | Vérifier le broker, la casse du préfixe, ses droits de lecture, `LWT` et une nouvelle trame `LIVE` ou `SENSOR`. |
| `--`, historique vide ou luminosité décalée | Vérifier heure, fuseau, NTP, fraîcheur et présence du champ attendu. `--` ne signifie pas zéro. |
| `ATTENTE INDEX` | Vérifier la présence simultanée des six index entiers dans `CONTRACT`, même lorsque l’un vaut zéro. |
| Erreur HTTPS | Vérifier horloge et accès Internet. Contrôler l’état final de la page 8 : une erreur de la première source peut être suivie d’un succès de la seconde. |
| Double appui ignoré | Vérifier `Sleep`, `SO73`, `SO13`, `SO11`, `ButtonDebounce` et les affectations Button1 / Button2. Tester `Event TicDown=11` pour isoler la navigation du bouton physique. |

**Validation de cette version.** Tests locaux avec Berry 1.1.0, environnement Tasmota simulé et relecture de trames : chargement des deux modes, navigation, perte de source, historiques, tarifs et horaires. Aucun transfert automatique vers un appareil. Après installation, contrôler le premier relevé, les boutons, le rendu et la reprise de l’historique après redémarrage.
