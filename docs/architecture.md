# Architecture du code

## Principe d'organisation

Le code de `lib/` est rangé **par type de fichier** : un dossier par rôle. Une fonctionnalité qui a plusieurs implémentations forme un module dans `features/`.

Il n'y a pas de dossier fourre-tout. Si un dossier grossit, on le découpe en sous-dossiers par module, sans mélanger les types.

```
lib/
├── main.dart                  point d'entrée : logs, providers, thème, page d'accueil
├── pages/                     écrans
│   ├── home.dart
│   ├── settings.dart          dossier de destination, niveau minimum de log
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
│   └── container_shadow.dart
├── features/
│   └── downloader/            module de téléchargement
│       ├── downloader.dart                 classe abstraite commune (étapes, écriture du fichier)
│       ├── youtube/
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
│   └── log_service.dart            enregistrement des logs (mémoire + fichier)
├── exceptions/
│   └── directory_pick_exception.dart   dossier impossible à choisir (permission refusée, sélecteur en erreur)
├── models/
│   ├── common_video.dart      vidéo commune aux plateformes (CommonVideo<T>)
│   ├── log_entry.dart         une entrée de log
│   └── enum.dart              étapes du téléchargement (DownloaderStatus), niveaux de log (LogLevel)
└── utils/
    └── tools.dart             formatage des dates et durées
```

## Déroulement d'un téléchargement

1. **`FormWidget`** reçoit le lien, tapé ou partagé depuis une autre appli via `flutter_sharing_intent`.
2. **`DownloaderService.find`** compare le lien à deux expressions régulières (YouTube, TikTok) et choisit l'implémentation de `Downloader` qui correspond.
3. **`getMetadata`** renvoie un `CommonVideo`. Le champ `source` contient l'objet propre à la plateforme (`Video` pour YouTube, `TiktokVideo` pour TikTok).
4. **`DownloaderService.download`** choisit le downloader d'après le type de `source`, puis appelle `download()` :
   - **YouTube** : `YoutubeExplode` demande la liste des flux au client `tv`, puis à `mweb` si `tv` échoue (`youtube_clients.dart`). Il prend le flux « muxed » (vidéo et son ensemble), puis l'enregistre. Ce flux est l'itag 18, en 360p : c'est le seul muxed que YouTube sert encore. Son URL contient un défi JavaScript `n` : sans réponse, YouTube renvoie 403. `YoutubeJsSolver` le résout avec EJS, le solveur de yt-dlp (`assets/ejs/`), qui tourne dans une WebView invisible. Les flux HD (vidéo et son séparés, clients `android` et `ios`) sont coupés par un 403 après le premier Mo sans « PO token » anti-robot : ils ne sont pas utilisés.
   - **TikTok** : une WebView invisible ouvre la page et intercepte l'URL de la vidéo (ressource `webapp-prime.tiktok…`). Le fichier est ensuite téléchargé avec les cookies de la WebView.
5. `Downloader.downloadFile` écrit le fichier dans le dossier choisi, et `DownloaderProvider` met à jour l'étape et la progression affichées.

**Étapes affichées** : sous le statut (`DownloaderStatus`), l'écran montre l'étape en cours (`statusDetail`). Les downloaders la changent avec `Downloader.setStep`, qui la logue aussi. Elle reste affichée après un échec (« Stopped at: … »). Sans dossier de destination (sélecteur fermé, permission refusée, sélecteur en erreur), le téléchargement passe en « Download cancelled », avec la raison en étape. Un fichier incomplet (erreur ou taille différente de celle annoncée) est supprimé. Si un téléchargement bloque, l'écran montre donc où il s'est arrêté, sans passer par les logs.

**Pour ajouter une plateforme** : créer `features/downloader/<plateforme>/downloader_<plateforme>_impl.dart`, puis ajouter son expression régulière et son type de `source` dans `DownloaderService`.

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
| youtube_explode_dart | 3.1.0 (avec `path` forcé en 1.9.1 par `dependency_overrides` : Flutter 3.27 impose 1.9.0) |
| EJS (yt-dlp, fichiers JS dans `assets/ejs/`) | 0.9.0 |
| tiktok_scraper | 0.0.9 |
| flutter_inappwebview | 6.1.5 |

Flutter 3.27.2, Dart 3.6.1.
