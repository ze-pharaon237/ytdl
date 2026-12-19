# YT Downloader

Application Android personnelle (Flutter) qui télécharge des vidéos **YouTube** et **TikTok** dans un dossier du téléphone, pour les regarder hors connexion (en voyage, par exemple).

Usage strictement personnel : l'appli n'est pas destinée à être publiée sur un store.

## Ce que fait l'appli

1. On colle un lien YouTube ou TikTok, ou on **partage** la vidéo depuis l'appli YouTube ou TikTok vers YT Downloader.
2. L'appli reconnaît la plateforme d'après le lien et affiche les infos de la vidéo (titre, auteur, durée, miniature).
3. Le téléchargement enregistre la vidéo en MP4 dans le dossier choisi. Le dossier est demandé la première fois et peut être changé dans le menu.
4. La liste des vidéos téléchargées permet de les ouvrir, de les partager ou de les supprimer.

| Plateforme | État | Bibliothèque |
|---|---|---|
| TikTok | Fonctionne | `tiktok_scraper` + WebView invisible (`flutter_inappwebview`) |
| YouTube | En test, 360p seulement | `youtube_explode_dart` + solveur JS EJS dans une WebView invisible |

Seul Android est ciblé. Sur le web, le téléchargement et la gestion des fichiers ne peuvent pas fonctionner : voir [docs/architecture.md](docs/architecture.md).

## Démarrage rapide

Prérequis : Docker et VS Code avec l'extension Dev Containers. Le téléphone et le PC doivent être sur le même réseau Wi-Fi.

1. Ouvrir le repo dans VS Code, puis lancer **« Reopen in Container »**.
2. Dans le terminal du conteneur, connecter le téléphone :
   ```bash
   make connect
   ```
3. Lancer l'appli en debug, avec **F5** dans VS Code ou :
   ```bash
   make run
   ```
   Ne pas lancer `flutter run` directement : sur les téléphones Honor, il peut se connecter à un ancien processus (voir [docs/debug-android.md](docs/debug-android.md)).

Pour compiler un APK : `make release`. Le script demande la version (écrite dans `pubspec.yaml`), un APK universel ou un par architecture, puis propose de l'installer sur le téléphone connecté. Les fichiers sont créés dans `build/app/outputs/flutter-apk/`. L'APK est signé avec les clés de debug : il s'installe sans problème sur son propre téléphone, mais ne convient pas pour être distribué.

`make` seul affiche toutes les commandes disponibles.

## Documentation

| Document | Contenu |
|---|---|
| [docs/architecture.md](docs/architecture.md) | Organisation du code, déroulement d'un téléchargement, compatibilité web |
| [docs/devcontainer.md](docs/devcontainer.md) | L'environnement de développement Docker : contenu, caches, versions |
| [docs/debug-android.md](docs/debug-android.md) | Connexion adb en Wi-Fi, `scripts/adb.sh`, problèmes connus |

## Structure du repo

```
.devcontainer/   environnement de développement (Docker)
docs/            documentation
scripts/         scripts de développement (adb.sh)
lib/             code de l'appli
android/         projet Android natif (Gradle)
assets/          images
test/            tests
Makefile         raccourcis (make connect, make run…)
.vscode/         configuration de lancement F5 (prépare le téléphone avant flutter run)
```
