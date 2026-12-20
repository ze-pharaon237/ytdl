# Architecture du code

## Principe d'organisation

Le code de `lib/` est rangé **par type de fichier** : un dossier par rôle. Une fonctionnalité qui a plusieurs implémentations forme un module dans `features/`.

Il n'y a pas de dossier fourre-tout. Si un dossier grossit, on le découpe en sous-dossiers par module, sans mélanger les types.

```
lib/
├── main.dart                  point d'entrée : logs, providers, thème, page d'accueil
├── pages/                     écrans
│   ├── home.dart
│   ├── settings.dart          dossier de destination, version de yt-dlp, niveau minimum de log
│   └── logs.dart              logs : recherche, filtre par niveau, vidage
├── components/                widgets réutilisables
│   ├── form.dart              saisie du lien + réception des partages Android
│   ├── video_data.dart        infos de la vidéo trouvée + bouton de téléchargement
│   ├── download_progress.dart
│   ├── videos_list.dart       liste des vidéos téléchargées
│   ├── video_list_item.dart   ouvrir / partager / supprimer une vidéo
│   ├── video_delete_dialog.dart
│   ├── app_bar_menu.dart      rafraîchir la liste, ouvrir Settings et Logs
│   ├── log_list_item.dart     une ligne de log
│   ├── log_level_badge.dart   étiquette colorée du niveau
│   ├── log_detail_dialog.dart log complet (erreur, stacktrace), copie
│   ├── ytdlp_update_dialog.dart  versions de yt-dlp (installée, stable, nightly), installation au choix
│   └── container_shadow.dart
├── features/
│   └── downloader/            module de téléchargement
│       ├── downloader.dart                 classe abstraite commune (étapes, choix du dossier, écriture du fichier)
│       ├── ytdlp/
│       │   └── downloader_ytdlp_impl.dart      YouTube via yt-dlp
│       ├── youtube/                            ancien code, plus appelé, supprimé après validation de yt-dlp
│       │   ├── downloader_youtube_impl.dart    YouTube (youtube_explode_dart)
│       │   ├── youtube_clients.dart            clients YouTube essayés pour obtenir les flux
│       │   └── youtube_js_solver.dart          solveur des défis JS, dans une WebView invisible
│       └── tiktok/
│           └── downloader_tiktok_impl.dart     TikTok (tiktok_scraper + WebView)
├── providers/                 état de l'appli (package provider)
│   ├── downloader_provider.dart   étape du téléchargement, progression, dernière vidéo
│   ├── video_provider.dart        vidéos présentes dans le dossier
│   └── log_provider.dart          filtre et recherche de la page Logs
├── services/                  logique sans interface
│   ├── downloader_service.dart     choix du downloader d'après le lien
│   ├── file_service.dart           accès à tous les fichiers, choix du dossier, ouverture des fichiers
│   ├── local_videos_service.dart   lecture du dossier, miniatures (cache privé de l'appli)
│   ├── local_storage_service.dart  shared_preferences
│   ├── settings_service.dart       dossier de destination, niveau minimum de log
│   ├── ytdlp_service.dart          appels à yt-dlp par le pont Kotlin (infos, téléchargement, version, mise à jour)
│   ├── ytdlp_release_service.dart  dernières versions stable et nightly (API GitHub), mise à jour disponible ?
│   └── log_service.dart            enregistrement des logs (mémoire + fichier)
├── exceptions/
│   └── directory_pick_exception.dart   dossier impossible à choisir (permission refusée, sélecteur en erreur)
├── models/
│   ├── common_video.dart      vidéo commune aux plateformes (CommonVideo<T>)
│   ├── log_entry.dart         une entrée de log
│   ├── ytdlp_info.dart        infos d'une vidéo lues dans le JSON de yt-dlp
│   ├── ytdlp_event.dart       ligne et progression d'un yt-dlp en cours, résultat d'un appel
│   ├── ytdlp_release.dart     dernière version d'un canal de yt-dlp
│   └── enum.dart              étapes du téléchargement (DownloaderStatus), niveaux de log (LogLevel), canaux de yt-dlp (YtDlpChannel)
└── utils/
    └── tools.dart             formatage des dates et durées
```

## Déroulement d'un téléchargement

1. **`FormWidget`** reçoit le lien, tapé ou partagé depuis une autre appli via `flutter_sharing_intent`.
2. **`DownloaderService.find`** ajoute `https://` si le lien n'en a pas, puis le compare à deux expressions régulières : YouTube passe par `YtDlpDownloader`, TikTok par `TiktokDownloader` (WebView).
   - YouTube : `youtube.com` (`www.`, `m.`, `music.`) `/watch?…v=`, `/shorts/`, `/live/`, `/embed/`, `/v/`, ou `youtu.be/`, suivi de l'id de 11 caractères (paramètres acceptés après). Chaînes et playlists refusées.
   - TikTok : `tiktok.com/@nom/video/<numéro>`, `/t/<code>`, `/v/<numéro>.html`, liens courts `vm.` / `vt.tiktok.com/<code>`, avec ou sans `/` final et paramètres (`?_r=1&_t=…`). Profils refusés.
3. **`getMetadata`** renvoie un `CommonVideo`. Le champ `source` contient l'objet propre à la source : `YtDlpInfo` (JSON de `yt-dlp --dump-json`) pour YouTube, `TiktokVideo` pour TikTok. Pendant la recherche, le bouton Rechercher est désactivé.
4. **`DownloaderService.download`** choisit le downloader d'après le type de `source`, puis appelle `download()`. **YouTube**, avec yt-dlp :
   - le dossier est choisi (`Downloader.chooseDestination`) ;
   - yt-dlp repart du JSON de la recherche (`--load-info-json`) s'il a moins de 5 h : il ne redemande rien à YouTube et ne résout pas une 2e fois les défis JavaScript (~10 s avec QuickJS sur le téléphone). Plus vieux, les URL des flux ont pu expirer : il repart du lien ;
   - yt-dlp télécharge le meilleur format jusqu'à 1080p, H.264 + AAC de préférence (`--format-sort res:1080,vcodec:h264,acodec:m4a`), puis ffmpeg fusionne vidéo et son en MP4 ;
   - les morceaux (`.part`, `.f137.mp4`…) restent dans le cache de l'appli (`--paths temp:`) : seul le fichier final arrive dans le dossier, et un échec n'y laisse rien ;
   - chaque ligne de yt-dlp devient l'étape affichée et un log ; la progression (pourcentage, temps restant, « part 1/2 » pour la vidéo puis le son) remplit la barre ;
   - un HTTP 403 affiche « yt-dlp may be too old, update it in Settings » : c'est ce qu'obtient un yt-dlp trop vieux.

   - **TikTok** reste sur la WebView (plus bas). Testé avec yt-dlp le 2026-12-20 : sur le téléphone, le Python de yt-dlp n'arrivait pas à résoudre `vm.tiktok.com` (`[Errno 7] No address associated with hostname`), alors que le téléphone le résout.

   Ancien code YouTube, plus appelé (gardé jusqu'à validation de yt-dlp, puis supprimé) :
   - **YouTube (ancien)** : `YoutubeExplode` demande la liste des flux au client `tv`, puis à `mweb` si `tv` échoue (`youtube_clients.dart`). Il prend le flux « muxed » (vidéo et son ensemble), puis l'enregistre. Ce flux est l'itag 18, en 360p : c'est le seul muxed que YouTube sert encore. Son URL contient un défi JavaScript `n` : sans réponse, YouTube renvoie 403. `YoutubeJsSolver` le résout avec EJS, le solveur de yt-dlp (`assets/ejs/`), qui tourne dans une WebView invisible. Les flux HD (vidéo et son séparés, clients `android` et `ios`) sont coupés par un 403 après le premier Mo sans « PO token » anti-robot : ils ne sont pas utilisés.
   - **TikTok** : une WebView invisible ouvre la page et intercepte l'URL de la vidéo (ressource `webapp-prime.tiktok…`). Le fichier est ensuite téléchargé avec les cookies de la WebView.
5. `DownloaderProvider` met à jour l'étape et la progression affichées. (`Downloader.downloadFile`, qui écrit un flux Dart dans le dossier, ne sert plus qu'à l'ancien code.)

**Étapes affichées** : sous le statut (`DownloaderStatus`), l'écran montre l'étape en cours (`statusDetail`). Les downloaders la changent avec `Downloader.setStep`, qui la logue aussi. Elle reste affichée après un échec (« Stopped at: … »). Sans dossier de destination (sélecteur fermé, permission refusée, sélecteur en erreur), le téléchargement passe en « Download cancelled », avec la raison en étape. Un fichier incomplet (erreur ou taille différente de celle annoncée) est supprimé. Si un téléchargement bloque, l'écran montre donc où il s'est arrêté, sans passer par les logs.

**Pour ajouter une plateforme** : si yt-dlp la gère (plus de 1000 sites), ajouter son expression régulière dans `DownloaderService` avec `YtDlpDownloader(provider, site: '<Nom>')`. Sinon, créer `features/downloader/<plateforme>/downloader_<plateforme>_impl.dart` et son type de `source`.

## yt-dlp

yt-dlp tourne dans l'appli grâce à **youtubedl-android** (Python + yt-dlp + ffmpeg + QuickJS, bibliothèque Android utilisée par l'appli Seal, licence GPL-3).

```
Dart                                   Kotlin (android/app/src/main/kotlin/…/ytdlp/YtDlpBridge.kt)
YtDlpService ── MethodChannel ytdl/ytdlp ──► init, execute, cancel, update
             ◄─ EventChannel ytdl/ytdlp/events ── une ligne de sortie + progression
                                               └─► youtubedl-android ─► python yt-dlp …
```

- Le pont Kotlin reste **générique** : il exécute yt-dlp avec les options qu'on lui donne. Les options sont choisies côté Dart (`YtDlpDownloader`), donc un réglage ne demande qu'un hot restart.
- **Initialisation** : `YoutubeDL.init` et `FFmpeg.init` décompressent Python et ffmpeg dans le dossier privé de l'appli (quelques secondes, la première fois seulement). `main.dart` le lance en arrière-plan au démarrage.
- **Défis JavaScript de YouTube** : youtubedl-android passe lui-même `--js-runtimes quickjs:<libqjs.so>` à yt-dlp. Le solveur EJS est inclus dans yt-dlp.
- **Mise à jour** : Settings → « yt-dlp version » affiche la version installée (`yt-dlp --version`), la dernière stable et la dernière nightly (API GitHub, `YtDlpReleaseService`). On choisit ce qu'on installe, rien n'est automatique. Le nouveau yt-dlp remplace l'ancien dans le dossier privé, sans recompiler l'appli.
- **Version embarquée trop vieille** : youtubedl-android 0.18.1 contient yt-dlp 2025.11.12, qui prend un 403 sur YouTube. À chaque lancement, la page d'accueil compare la version installée à la dernière de son canal (stable, ou nightly si la version a 4 parties) et, si elle est plus vieille, affiche un message avec un bouton « Update » qui ouvre la fenêtre de Settings.
- **Vitesse** : QuickJS met environ 10 s à résoudre les défis de YouTube sur le téléphone (Deno : moins d'une seconde sur PC). Le cache de yt-dlp (`--cache-dir`, coupé par youtubedl-android) n'y change rien : il ne garde que les fonctions de signature, QuickJS tourne quand même (testé le 2026-12-20).
- **Android** : minSdk 24 (minimum de la bibliothèque). Les binaires natifs doivent être extraits à l'installation : `packaging.jniLibs.useLegacyPackaging = true` dans `android/app/build.gradle`.
- **Écriture** : yt-dlp écrit par chemin de fichier, ce qui demande l'accès à tous les fichiers (voir plus bas).

## Fichiers et permissions

Depuis Android 11, une appli ne peut modifier, supprimer ou lire (hors photos et vidéos) que les fichiers partagés qu'elle a créés elle-même. Et elle les « oublie » quand elle est désinstallée puis réinstallée : après une réinstallation, ou pour des vidéos copiées depuis un autre téléphone, l'accès est refusé (`Permission denied, errno = 13`). Choisir de nouveau le dossier n'y change rien : `file_picker` ne renvoie qu'un chemin.

L'appli demande donc l'**accès à tous les fichiers** (`MANAGE_EXTERNAL_STORAGE`, écran des réglages Android) avec `FileService.requestStorageAccess`. Sous Android 10, c'est la permission de stockage classique. La demande se fait :
- au démarrage, si un dossier est déjà enregistré (`VideoProvider`) ; un refus est seulement logué ;
- au choix du dossier (Settings ou premier téléchargement) ;
- avant chaque téléchargement, si le dossier est déjà enregistré. Un refus annule le téléchargement, avec la raison en étape.

L'accès survit aux mises à jour de l'appli, pas à sa désinstallation : il est alors redemandé. Cette permission est contrôlée par le Play Store, ce qui ne gêne pas une appli perso.

Les **miniatures** sont dans le cache privé de l'appli (`<cache>/thumbnails/<dossier des vidéos>/`), pas dans le dossier des vidéos : elles ne demandent aucune permission. Android peut vider ce cache, elles sont alors recalculées.

## Logs

`LogService.d / i / w / e(source, message, {error, stack})` enregistre un log. `source` indique d'où il vient (`YouTube`, `TikTok`, `Files`…).

- Les logs sont gardés en mémoire pour la page Logs, et ajoutés à `<dossier privé de l'appli>/logs/app.log` (un objet JSON par ligne, écrit immédiatement). Ils survivent donc à un redémarrage ou à un crash. Seules les 2000 dernières entrées sont gardées.
- Les logs sous le niveau minimum choisi dans Settings ne sont pas enregistrés. Ils restent visibles dans la console de debug (`dart:developer`).
- `main.dart` enregistre aussi les erreurs que personne n'attrape (`FlutterError.onError`, `PlatformDispatcher.instance.onError`).
- Règle : une erreur est loguée avec sa stacktrace là où elle est attrapée sans être relancée (en général dans l'interface). Les downloaders loguent leurs étapes, ce qui montre où un téléchargement s'est arrêté.
- Ne jamais loguer de secret (cookies, jetons).

Pour lire le fichier sans l'appli : `adb shell run-as com.zepharaon237.ytdownloader cat files/logs/app.log` (build debug uniquement).

## Compatibilité web

Seule l'interface est testable dans un navigateur :
- Les **downloaders** ne marchent pas : le navigateur bloque les requêtes vers YouTube et TikTok (CORS), et ils utilisent `dart:io`.
- La **gestion des fichiers** non plus : `file_service`, `local_videos_service`, `video_provider` et les composants de la liste utilisent `dart:io`, `file_picker` (choix de dossier) et `permission_handler`.
- Le **partage entrant** (`flutter_sharing_intent`) n'existe que sur mobile.

Le web est aussi désactivé dans le devcontainer : voir [devcontainer.md](devcontainer.md).

## Versions des bibliothèques principales

| Paquet | Version verrouillée |
|---|---|
| youtubedl-android (Gradle, `io.github.junkfood02.youtubedl-android`) | 0.18.1 (yt-dlp mis à jour depuis l'appli) |
| youtube_explode_dart | 3.1.0 (avec `path` forcé en 1.9.1 par `dependency_overrides` : Flutter 3.27 impose 1.9.0) |
| EJS (yt-dlp, fichiers JS dans `assets/ejs/`) | 0.9.0 |
| tiktok_scraper | 0.0.9 |
| flutter_inappwebview | 6.1.5 |

Flutter 3.27.2, Dart 3.6.1.
