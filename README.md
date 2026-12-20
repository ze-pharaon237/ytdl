# YT Downloader

Application Android personnelle (Flutter) qui télécharge des vidéos **YouTube** et **TikTok** dans `Movies/YT Downloader` (visible dans la galerie), pour les regarder hors connexion (en voyage, par exemple).

Usage strictement personnel : l'appli n'est pas destinée à être publiée sur un store.

## Ce que fait l'appli

Trois onglets :

1. **Download** : on colle un lien YouTube ou TikTok (l'appli propose celui du presse-papiers à l'ouverture). L'appli affiche la vidéo (miniature, titre, chaîne, description), la qualité au choix pour YouTube, puis télécharge en MP4 avec la progression et un bouton Cancel.
2. **Library** : les vidéos téléchargées en grille (recherche, filtre YouTube/TikTok, tri, espace occupé), sélection multiple pour partager ou supprimer (avec Undo), et l'historique avec les échecs et « Retry ».
3. **Settings** : image d'en-tête et thème (sombre, clair, auto, couleurs tirées de l'image), qualité par défaut, version de yt-dlp, logs.

**Partager** une vidéo depuis l'appli YouTube ou TikTok vers YT Downloader ouvre un panneau en bas de l'écran, par-dessus l'appli qui partage : on choisit la qualité et on télécharge sans ouvrir YT Downloader en entier.

| Plateforme | État | Bibliothèque |
|---|---|---|
| YouTube | Fonctionne, jusqu'à 1080p, miniature intégrée au MP4 | yt-dlp (youtubedl-android), mis à jour depuis Settings |
| TikTok | Fonctionne | `tiktok_scraper` + WebView invisible (`flutter_inappwebview`) |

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
assets/          images, polices (Space Grotesk, Inter, JetBrains Mono, licence OFL)
Makefile         raccourcis (make connect, make run…)
.vscode/         configuration de lancement F5 (prépare le téléphone avant flutter run)
```
