# Environnement de développement (devcontainer)

Tout le développement se fait dans un conteneur Docker. Rien n'est à installer sur la machine hôte en dehors de Docker et de VS Code.

## Contenu de l'image

| Élément | Version | Remarque |
|---|---|---|
| Ubuntu | 24.04 | version figée (pas `latest`) |
| Java | OpenJDK 17 (headless) | demandé par Gradle 8.3 / AGP 8.1 |
| Flutter | 3.27.2 (Dart 3.6.1) | Android uniquement : web et Linux desktop désactivés |
| Android SDK | platform-tools, plateformes 34 et 35, build-tools 33.0.1 | pas d'émulateur ni de NDK |
| Outils | git, curl, make, ping, sudo (sans mot de passe) | |

L'image fait environ 2,5 Go. Il n'y a pas d'émulateur : on débogue sur un vrai téléphone en adb Wi-Fi (voir [debug-android.md](debug-android.md)).

Les SDK sont dans `/home/ubuntu/android-sdk-linux`, chemin repris par `android/local.properties`.

## Fichiers

| Fichier | Rôle |
|---|---|
| `.devcontainer/devcontainer.json` | Config VS Code : service, utilisateur, extensions Dart/Flutter |
| `.devcontainer/docker-compose.yml` | Conteneur `ytdl-flutter`, montage du repo dans `/workspaces`, volumes |
| `.devcontainer/Dockerfile` | Construction de l'image |
| `.devcontainer/.dockerignore` | N'envoie rien au build : le Dockerfile n'a besoin d'aucun fichier local |

## Ce qui évite les téléchargements répétés

- **L'archive Flutter** est téléchargée une seule fois dans un cache de BuildKit (`RUN --mount=type=cache`), puis vérifiée par son SHA-256. Elle reste dans ce cache même après un rebuild sans cache de l'image. C'est ce qui remplace l'ancien `flutter.tar.xz` gardé dans le dossier.
- **Trois volumes Docker** survivent à la recréation du conteneur :

| Volume | Monté sur | Contenu |
|---|---|---|
| `gradle-cache` | `~/.gradle` | Dépendances Gradle (plusieurs Go après la première compilation) |
| `pub-cache` | `~/.pub-cache` | Paquets Dart |
| `android-user` | `~/.android` | Clés adb (le téléphone reste appairé) et config de `scripts/adb.sh` |

La première compilation dans un conteneur neuf est longue, le temps de remplir le cache Gradle. Les suivantes sont rapides.

## Changer de version

Les versions sont des `ARG` du Dockerfile. On peut les surcharger dans `docker-compose.yml`, sans toucher au Dockerfile :

```yaml
build:
  context: .
  args:
    FLUTTER_VERSION: "3.x.y"
    FLUTTER_SHA256: "…"        # sha256 de l'archive Linux, publié par Flutter
    ANDROID_PLATFORMS: "platforms;android-36"
    ANDROID_BUILD_TOOLS_VERSION: "35.0.0"
```

Chaque `ARG` est déclaré juste avant l'étape qui l'utilise. Changer la version d'Android ne refait donc pas l'étape Flutter.

Cette image convient à d'autres projets **Flutter Android** de version proche : il suffit de copier `.devcontainer/` et d'ajuster ces arguments. Elle ne convient ni pour iOS (il faut un Mac), ni pour React Native.

## Réactiver le web

Il faut retirer `--no-enable-web` de `flutter config` et la suppression de `flutter_web_sdk` dans le Dockerfile (environ +275 Mo), puis rebuild.

Lancer ensuite `flutter run -d web-server --web-hostname 0.0.0.0 --web-port 8080` et rediriger le port dans VS Code : il n'y a pas de navigateur dans le conteneur.

## Problèmes connus

- **`UnknownHostException` pendant une compilation Gradle.** Arrivé deux fois le 2026-12-19, lors de la toute première compilation (des centaines de téléchargements en parallèle), puis plus jamais. Relancer la commande suffit. Si ça devient fréquent, on peut forcer un serveur DNS avec `dns:` dans `docker-compose.yml`.
- **Après une modification de `docker-compose.yml` ou du Dockerfile**, lancer « Rebuild Container » dans VS Code.
