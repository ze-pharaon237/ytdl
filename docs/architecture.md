# Architecture du code

## Principe d'organisation

Le code de `lib/` est rangé **par type de fichier** : un dossier par rôle. Une fonctionnalité qui a plusieurs implémentations forme un module dans `features/`.

Il n'y a pas de dossier fourre-tout. Si un dossier grossit, on le découpe en sous-dossiers par module, sans mélanger les types.

```
lib/
├── main.dart                  point d'entrée : providers, thème, page d'accueil
├── pages/                     écrans
│   └── home.dart
├── components/                widgets réutilisables
│   ├── form.dart              saisie du lien + réception des partages Android
│   ├── video_data.dart        infos de la vidéo trouvée + bouton de téléchargement
│   ├── download_progress.dart
│   ├── videos_list.dart       liste des vidéos téléchargées
│   ├── video_list_item.dart   ouvrir / partager / supprimer une vidéo
│   ├── video_delete_dialog.dart
│   ├── app_bar_menu.dart      changer de dossier, rafraîchir la liste
│   └── container_shadow.dart
├── features/
│   └── downloader/            module de téléchargement
│       ├── downloader.dart                 classe abstraite commune
│       ├── downloader_youtube_impl.dart    YouTube (youtube_explode_dart)
│       └── downloader_tiktok_impl.dart     TikTok (tiktok_scraper + WebView)
├── providers/                 état de l'appli (package provider)
│   ├── downloader_provider.dart   étape du téléchargement, progression, dernière vidéo
│   └── video_provider.dart        vidéos présentes dans le dossier
├── services/                  logique sans interface
│   ├── downloader_service.dart     choix du downloader d'après le lien
│   ├── file_service.dart           permissions, choix du dossier, ouverture des fichiers
│   ├── local_videos_service.dart   lecture du dossier, miniatures (.thumbnail)
│   ├── local_storage_service.dart  shared_preferences
│   └── settings_service.dart       dossier de destination
├── models/
│   ├── common_video.dart      vidéo commune aux plateformes (CommonVideo<T>)
│   └── enum.dart              étapes du téléchargement (DownloaderStatus)
└── utils/
    └── tools.dart             formatage des dates et durées
```

## Déroulement d'un téléchargement

1. **`FormWidget`** reçoit le lien, tapé ou partagé depuis une autre appli via `flutter_sharing_intent`.
2. **`DownloaderService.find`** compare le lien à deux expressions régulières (YouTube, TikTok) et choisit l'implémentation de `Downloader` qui correspond.
3. **`getMetadata`** renvoie un `CommonVideo`. Le champ `source` contient l'objet propre à la plateforme (`Video` pour YouTube, `TiktokVideo` pour TikTok).
4. **`DownloaderService.download`** choisit le downloader d'après le type de `source`, puis appelle `download()` :
   - **YouTube** : `YoutubeExplode` récupère la liste des flux avec les clients `android` et `androidVr`, prend le flux « muxed » (vidéo et son ensemble) de meilleur débit, puis l'enregistre.
   - **TikTok** : une WebView invisible ouvre la page et intercepte l'URL de la vidéo (ressource `webapp-prime.tiktok…`). Le fichier est ensuite téléchargé avec les cookies de la WebView.
5. `Downloader.downloadFile` écrit le fichier dans le dossier choisi, et `DownloaderProvider` met à jour l'étape et la progression affichées.

**Pour ajouter une plateforme** : créer `features/downloader/downloader_<plateforme>_impl.dart`, puis ajouter son expression régulière et son type de `source` dans `DownloaderService`.

## Compatibilité web

Seule l'interface est testable dans un navigateur :
- Les **downloaders** ne marchent pas : le navigateur bloque les requêtes vers YouTube et TikTok (CORS), et ils utilisent `dart:io`.
- La **gestion des fichiers** non plus : `file_service`, `local_videos_service`, `video_provider` et les composants de la liste utilisent `dart:io`, `file_picker` (choix de dossier) et `permission_handler`.
- Le **partage entrant** (`flutter_sharing_intent`) n'existe que sur mobile.

Le web est aussi désactivé dans le devcontainer : voir [devcontainer.md](devcontainer.md).

## Versions des bibliothèques principales

| Paquet | Version verrouillée |
|---|---|
| youtube_explode_dart | 2.5.3 |
| tiktok_scraper | 0.0.9 |
| flutter_inappwebview | 6.1.5 |

Flutter 3.27.2, Dart 3.6.1.
