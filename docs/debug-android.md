# Déboguer sur un téléphone Android en Wi-Fi

Le devcontainer n'a pas d'émulateur. On installe et débogue l'appli sur un vrai téléphone avec **adb en Wi-Fi** (« Débogage sans fil », Android 11 et plus).

## Préparer le téléphone (une seule fois)

1. Activer les **options pour les développeurs** : taper 7 fois sur le numéro de build dans « À propos du téléphone ».
2. Dans les options pour les développeurs, activer **Débogage sans fil**.
3. Désactiver si possible **« Vérifier les applis installées via ADB »** : Play Protect ralentit chaque installation.
4. Le téléphone et le PC doivent être sur le même réseau Wi-Fi.

## Se connecter : `make connect`

Toutes les commandes se lancent **dans le terminal du devcontainer**. Elles posent leurs questions, il n'y a pas d'argument à retenir.

| Commande | Rôle |
|---|---|
| `make connect` | Réessaie la dernière adresse qui a marché. Sinon, demande si le téléphone est déjà appairé (et fait l'appairage si non), puis demande l'IP et le port. |
| `make pair` | Appairage seul |
| `make tcp` | Passe le téléphone connecté en adb TCP sur le port fixe 5555 |
| `make watch` | Vérifie la connexion toutes les 5 s et la relance si elle tombe (Ctrl+C pour arrêter) |
| `make status` | Appareils connectés, IP et dernière adresse mémorisées |
| `make disconnect` | Ferme les connexions adb |
| `make prepare` | Ouvre les logs `flutter` du téléphone et vide logcat (fait aussi par `connect` et `tcp`) |
| `make run` | `make prepare`, puis `flutter run` |

Le script appelé est [`scripts/adb.sh`](../scripts/adb.sh). Lancé sans argument, il affiche un menu. Il mémorise l'IP et la dernière adresse dans `~/.android/adb-wifi.conf` : ce fichier est dans le volume du conteneur, jamais dans le repo.

### Appairage : les deux ports à ne pas confondre

Dans **Débogage sans fil**, le téléphone affiche deux adresses :
- **Fenêtre « Associer l'appareil avec un code d'association »** : IP, **port d'appairage** et code à 6 chiffres. Elle sert seulement à `pair`, une fois. Il faut la garder ouverte pendant l'appairage, sinon le code expire.
- **Écran principal, « Adresse IP et port »** : le **port de connexion**, demandé par `connect`.

L'appairage par **QR code ne fonctionne pas** depuis le conteneur. Il repose sur des annonces mDNS, qui ne traversent pas le réseau Docker et WSL. Le téléphone répond alors « make sure the two devices are connected to the same network », alors qu'ils le sont. Il faut utiliser le code d'association.

L'appairage est conservé tant que le volume `android-user` existe, même après un rebuild du conteneur.

### Le port de connexion change

Android choisit un nouveau port à chaque réactivation du débogage sans fil, et le désactive quand le téléphone perd le Wi-Fi. Il faut alors relancer `make connect` et donner le nouveau port.

`make tcp` évite ça : le port 5555 reste valable jusqu'au redémarrage du téléphone, même si l'interrupteur se coupe. En contrepartie, la connexion n'est pas chiffrée, et le port reste ouvert sur le réseau local jusqu'au redémarrage.

## Lancer l'appli

```bash
make run
```

Depuis VS Code, **F5** utilise la configuration « ytdl (debug) » de `.vscode/launch.json`. Elle lance d'abord la tâche `prepare-phone` (`scripts/adb.sh prepare`). Il ne faut pas lancer `flutter run` directement : voir les problèmes connus ci-dessous.

- **Le premier lancement est long** : remplissage du cache Gradle, puis envoi en Wi-Fi d'un APK debug d'environ 75 Mo. Ensuite, utiliser le **hot reload** (`r`) et le **hot restart** (`R`) plutôt que de relancer : ils n'ont pas besoin de réinstaller l'appli.
- Il faut réinstaller seulement après une modification de `pubspec.yaml`, des assets ou du code natif Android.

## Problèmes connus

### `flutter run` bloqué après l'installation (Honor / Huawei)

L'appli est installée et tourne, mais `flutter run` reste bloqué. Pour se connecter à l'appli, Flutter attend le message `The Dart VM service is listening on …` dans les logs du téléphone. Or les téléphones Honor et Huawei **filtrent les logs des applis** (`persist.log.tag = S`), donc ce message n'arrive jamais.

`make prepare` (appelé par `make connect`, `make run` et F5) ouvre le tag `flutter` :
```bash
adb shell setprop log.tag.flutter V
```
Le réglage est perdu au redémarrage du téléphone. Le réglage global `adb shell setprop log.tag I` **ne marche pas** sur le Honor PTP-N49 (Android 17) : seuls les réglages par tag (`log.tag.<tag>`) passent le filtre.

### `Error connecting to the service protocol … Connection closed before full header was received`

`flutter run` se connecte au VM service d'une instance de l'appli **qui n'existe plus**. L'adresse `127.0.0.1:<port>` est normale : c'est le bout local d'un tunnel `adb forward` vers le téléphone.

Cause : avant de lancer l'appli, Flutter note l'heure de la dernière ligne de logcat, puis lit les logs à partir de cette heure, **ligne comprise**. Comme le téléphone filtre presque tout, cette dernière ligne est souvent l'annonce `The Dart VM service is listening on …` du lancement précédent. Flutter prend alors l'ancien port.

Solution : vider logcat avant chaque lancement (`adb logcat -c`). `make run` et F5 le font via `make prepare`.

### Le téléphone décroche du Wi-Fi toutes les minutes (Honor 50 Pro)

Constaté sur un Honor 50 Pro, et sur ce téléphone seulement : il quitte le Wi-Fi lui-même (`DEAUTH_LEAVING`) environ 61 s après chaque connexion, puis se reconnecte. Le débogage sans fil se coupe à chaque fois, et le mode TCP aussi.

Cause probable : une incompatibilité de son pilote Wi-Fi avec un réseau en WPA3-SAE (PMF obligatoire) ou en 802.11ax. Pistes non testées : réseau en WPA2-AES, ou mode 11ac seul. Changer d'adresse MAC n'y fait rien.

Pour diagnostiquer, depuis le conteneur :
```bash
ping -D -O -i 2 <ip-du-téléphone>                     # repérer les coupures
adb shell dumpsys wifi | grep -A40 StaEventList     # raison de chaque déconnexion
```
