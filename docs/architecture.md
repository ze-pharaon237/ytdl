# Architecture du code

## Principe d'organisation

Le code de `lib/` est rangé **par type de fichier** : un dossier par rôle. Une fonctionnalité qui a plusieurs implémentations forme un module dans `features/`.

Il n'y a pas de dossier fourre-tout. Si un dossier grossit, on le découpe en sous-dossiers par module, sans mélanger les types.

```
lib/
├── main.dart                  deux points d'entrée : main (l'appli) et shareMain (panneau de partage)
├── pages/                     écrans
│   ├── shell.dart             les 3 onglets + barre du bas, message « yt-dlp … is available »
│   ├── download.dart          onglet Download : lien, recherche, carte, qualité, téléchargement
│   ├── library.dart           onglet Library : grille, recherche, filtres, tri, sélection, espace occupé
│   ├── history.dart           historique (échecs compris), Retry
│   ├── settings.dart          onglet Settings : apparence, qualité par défaut, yt-dlp, logs
│   ├── header_crop.dart       recadrage de l'image d'en-tête
│   ├── share_panel.dart       panneau du bas ouvert par « Partager » (ShareActivity)
│   └── logs.dart              logs : recherche, filtre par niveau, vidage
├── components/                widgets réutilisables
│   ├── animations/            motion (animations réduites), fondu + montée / cascade,
│   │                          squelette à reflet, secousse, « pop », point pulsant
│   ├── app_header.dart        image d'en-tête (196 px, ou 112 px floutée)
│   ├── link_field.dart        champ du lien : Paste / ✕, pastille du site, secousse, bouton Rechercher
│   ├── search_skeleton.dart   squelette de la carte pendant la recherche + étape en cours
│   ├── video_card.dart        carte du résultat (description repliable)
│   ├── quality_chips.dart     puces « 1080p · 80 MB »
│   ├── morph_button.dart      bouton Download → progression + Cancel → Saved
│   ├── library_tile.dart      carte de la grille de la bibliothèque
│   ├── storage_bar.dart       espace occupé, YouTube / TikTok
│   ├── glow_nav_bar.dart      barre d'onglets floutée
│   ├── ytdlp_sheet.dart       panneau yt-dlp : versions, installation au choix
│   ├── app_snack_bar.dart     messages flottants (info, succès, erreur)
│   ├── settings_group.dart, site_badge.dart, duration_badge.dart, video_thumbnail.dart, empty_state.dart
│   └── log_list_item.dart, log_level_badge.dart, log_detail_dialog.dart
├── theme/
│   ├── app_colors.dart        couleurs sombre / clair (ThemeExtension), lueur
│   └── app_theme.dart         ThemeData de chaque composant, polices, rayons, styles de texte
├── features/
│   └── downloader/            module de téléchargement
│       ├── downloader.dart                 classe commune : étapes, annulation, cache, publication MediaStore
│       ├── ytdlp/downloader_ytdlp_impl.dart    YouTube via yt-dlp
│       └── tiktok/downloader_tiktok_impl.dart  TikTok (tiktok_scraper + WebView)
├── providers/                 état de l'appli (package provider)
│   ├── downloader_provider.dart   recherche / téléchargement en cours : statut, étape, progression, qualité, Cancel
│   ├── library_provider.dart      bibliothèque et historique (library.json)
│   ├── theme_provider.dart        thème, image d'en-tête, couleur tirée de l'image
│   ├── navigation_provider.dart   onglet courant, lien à chercher (Retry)
│   └── log_provider.dart          filtre et recherche de la page Logs
├── services/                  logique sans interface
│   ├── downloader_service.dart     lien → site → downloader, recherche, téléchargement + ajout à la bibliothèque
│   ├── library_service.dart        lecture / écriture de library.json, copie des miniatures
│   ├── media_store_service.dart    enregistrement et suppression via MediaStore (pont Kotlin)
│   ├── share_service.dart          canal de ShareActivity (texte partagé, fermeture)
│   ├── file_service.dart           ouverture d'une vidéo
│   ├── settings_service.dart       réglages (thème, en-tête, qualité par défaut, niveau de log)
│   ├── local_storage_service.dart  shared_preferences
│   ├── ytdlp_service.dart          appels à yt-dlp par le pont Kotlin
│   ├── ytdlp_release_service.dart  dernières versions stable et nightly (API GitHub)
│   └── log_service.dart            enregistrement des logs (mémoire + fichier)
├── exceptions/
│   └── download_cancelled_exception.dart
├── models/                    common_video, video_record, video_quality, published_video,
│                              ytdlp_info, ytdlp_format, ytdlp_event, ytdlp_release, log_entry, enum
└── utils/
    └── tools.dart             formatage des dates, durées, tailles, noms de fichier
```

Côté Android (`android/app/src/main/kotlin/com/zepharaon237/ytdownloader/`) :

```
MainActivity.kt          l'appli ; enregistre les ponts yt-dlp et MediaStore
ShareActivity.kt         fenêtre transparente du partage (entrée Dart shareMain)
ytdlp/YtDlpBridge.kt     canal ytdl/ytdlp : init, execute, cancel, update
media/MediaBridge.kt     canal ytdl/media : sdkInt, publish, list, thumbnail, delete
```

## Déroulement d'un téléchargement

1. **Lien** : tapé, collé, proposé depuis le presse-papiers à l'ouverture, ou partagé (voir « Partager d'abord »). `DownloaderService.siteOf` reconnaît le site dès la saisie (pastille YouTube / TikTok) ; un lien inconnu fait trembler le champ.
   - YouTube : `youtube.com` (`www.`, `m.`, `music.`) `/watch?…v=`, `/shorts/`, `/live/`, `/embed/`, `/v/`, ou `youtu.be/`, suivi de l'id de 11 caractères. Chaînes et playlists refusées.
   - TikTok : `tiktok.com/@nom/video/<numéro>`, `/t/<code>`, `/v/<numéro>.html`, liens courts `vm.` / `vt.tiktok.com/<code>`, avec paramètres. Profils refusés.
2. **Recherche** : `DownloaderService.search` ajoute `https://` si besoin, appelle `getMetadata` (→ `CommonVideo`, avec `source` = `YtDlpInfo` ou `TiktokVideo`), puis choisit la qualité par défaut (la meilleure jusqu'à celle de Settings). Pendant la recherche YouTube, les lignes de yt-dlp donnent l'étape affichée (« Solving YouTube challenge… », « Reading formats… »).
3. **Qualités** : lues dans le JSON de la recherche (`YtDlpInfo.qualities`, aucune requête en plus), une par résolution jusqu'à 1080p, avec la taille estimée (vidéo H.264 + son m4a).
4. **Téléchargement** (`DownloaderService.download`) :
   - **YouTube** : yt-dlp repart du JSON de la recherche (`--load-info-json`) s'il a moins de 5 h, sinon du lien. Format : `-S res:<qualité>,vcodec:h264,acodec:m4a`, fusion en MP4 par ffmpeg, miniature intégrée (`--embed-thumbnail`). Si seule la miniature échoue, la vidéo est gardée. Tout se fait dans le cache de l'appli ; la ligne sous le bouton dit « video 1/2 · 1080p », « audio 2/2 », « merging video and sound ».
   - **TikTok** : une WebView invisible ouvre la page et intercepte l'URL de la vidéo (`webapp-prime.tiktok…`, 10 s max), puis le fichier est téléchargé dans le cache avec les cookies de la WebView. Reste sur la WebView : le Python de yt-dlp ne résolvait pas `vm.tiktok.com` sur le téléphone (`[Errno 7]`).
   - Le fichier fini est copié dans `Movies/YT Downloader` par MediaStore (`Downloader.publish`), puis le dossier de travail du cache est supprimé.
5. **Bibliothèque** : la fin du téléchargement (réussi ou échoué, pas annulé) ajoute une fiche à `library.json` (`LibraryProvider.add`), puis sa miniature est copiée dans le dossier privé.

**Annuler** : `DownloaderProvider.cancel` appelle `Downloader.cancel`. yt-dlp est arrêté par son `processId` ; pour TikTok, la WebView et la requête HTTP sont coupées. Le cache est vidé, rien n'arrive dans le dossier.

**Étapes affichées** : `Downloader.setStep` change l'étape (`statusDetail`) et la logue. Elle reste affichée après un échec (« Stopped at: … »). Un HTTP 403 sur YouTube affiche « yt-dlp may be too old », avec un bouton vers Settings.

**Pour ajouter une plateforme** : si yt-dlp la gère, ajouter son expression régulière et sa valeur de `VideoSite`, et l'envoyer vers `YtDlpDownloader`. Sinon, créer `features/downloader/<plateforme>/downloader_<plateforme>_impl.dart` et son type de `source`.

## Bibliothèque

`files/library.json` (dossier privé, `LibraryService`) : une fiche par téléchargement (`VideoRecord`) avec id de la vidéo, site, lien, titre, chaîne, durée, date, chemin et URI MediaStore du fichier, taille, qualité, miniature (URL + copie dans `files/thumbnails/`), état (ok / échec + message). Écrit dans un fichier temporaire puis renommé : un crash ne laisse jamais un fichier à moitié écrit. Un fichier illisible est mis de côté (`library.json.bad`).

- Au chargement, les vidéos dont le fichier a disparu (supprimé hors de l'appli) sont retirées ; les échecs restent dans l'historique.
- « Already in your library » : même site et même id qu'une vidéo présente.
- Supprimer cache d'abord les vidéos (Undo pendant 5 s), puis les supprime par MediaStore.
- Le panneau de partage tourne dans un autre moteur Flutter : l'appli relit `library.json` quand elle revient au premier plan.
- **↻ / tirer pour actualiser** (et chaque retour au premier plan) : relit `library.json`, puis ajoute les vidéos de `Movies/YT Downloader` sans fiche (déplacées à la main), classées « Other » (site inconnu), avec la miniature fournie par Android (`MediaBridge.list` / `thumbnail`). Ces fichiers n'ont pas été créés par l'appli : il faut la permission « Vidéos » (`READ_MEDIA_VIDEO`, `READ_EXTERNAL_STORAGE` avant Android 13), demandée seulement au ↻. Sans elle, seules les vidéos de l'appli sont vues.
- Les vidéos restées dans l'ancien dossier (`Download/Videos`) ne sont pas reprises.

## Partager d'abord

« Partager → YT Downloader » depuis YouTube ou TikTok ouvre **`ShareActivity`**, pas l'appli. C'est une activité au thème transparent (`ShareTheme`), dont le moteur Flutter démarre sur `shareMain` (`@pragma('vm:entry-point')` dans `main.dart`) et ne dessine que `SharePanelPage` : un panneau en bas, par-dessus l'appli qui partage.

- Canal `ytdl/share` : `sharedText` (le texte partagé, souvent un lien entouré de mots : `DownloaderService.findLink` en extrait le lien), `close`, et `onShared` si on repartage pendant que le panneau est ouvert.
- Le panneau cherche la vidéo, propose la qualité, télécharge. Il reste ouvert pendant le téléchargement (pas d'arrière-plan) : toucher à côté ou Retour ne le ferme qu'une fois fini.
- Le panneau est translucide et flouté (`BackdropFilter`), sous un voile léger.
- Les ponts yt-dlp et MediaStore sont aussi enregistrés dans cette activité.

## Stockage (MediaStore)

Les vidéos vont dans **`Movies/YT Downloader`** par MediaStore (`media/MediaBridge.kt`, `MediaStoreService`) :

```
yt-dlp / TikTok ─► cache de l'appli ─► MediaBridge.publish ─► Movies/YT Downloader/
                                       (IS_PENDING pendant la copie)   ├─ visible dans la galerie
                                                                       ├─ aucune permission (Android 10+)
                                                                       └─ suppression : MediaStore
```

- Android 10 et plus : aucune permission. L'appli lit et supprime librement les vidéos qu'elle a créées. Pour une vidéo qu'elle n'a pas créée (par exemple après une réinstallation), Android 11+ affiche sa propre demande de confirmation (`createDeleteRequest`). Un refus fait revenir les vidéos dans la bibliothèque.
- Android 9 et moins (minSdk 24) : pas de dossiers MediaStore. La permission de stockage est demandée, le fichier est copié dans le dossier puis scanné.
- Plus de choix de dossier ni d'« accès à tous les fichiers » (`MANAGE_EXTERNAL_STORAGE` retiré).

## Interface

- **Thème** « néon sombre » (`lib/theme/`) : couleurs dans `AppColors` (extension de thème, sombre et clair), chaque composant Material réglé dans `AppTheme.build`. Lueur (`AppColors.glow`) sur ce qui est actif. Dark / Light / Auto dans Settings.
- **Couleurs de l'en-tête** : `ColorScheme.fromImageProvider` (inclus dans Flutter) tire l'accent de l'image d'en-tête (« Colors from the header »). Un 2e interrupteur, « Tint dark backgrounds », donne au thème sombre la teinte de l'image : fonds, cartes, traits et textes secondaires changent de teinte en gardant leur luminosité (`AppColors.tintedWith`).
- **Image d'en-tête** : choisie dans la galerie (`file_picker`, **sans compression** : sinon il écrit une copie JPEG dans `Pictures/`, visible en double dans la galerie), recadrée par `HeaderCropPage` (l'image entière couvre le cadre et se déplace dans les deux sens, `InteractiveViewer` + `RepaintBoundary.toImage`), enregistrée en PNG dans le dossier privé ; la copie de `file_picker` est effacée.
- **Polices** : Space Grotesk (titres), Inter (texte), JetBrains Mono (chiffres), en fichiers variables dans `assets/fonts/` (licences OFL à côté). Le poids est passé aussi en `FontVariation`.
- **Animations** réduites à zéro si Android le demande (`Motion`, `MediaQuery.disableAnimations`).
- Petites vibrations (`HapticFeedback`) sur le bouton principal, les puces et les onglets.

## yt-dlp

yt-dlp tourne dans l'appli grâce à **youtubedl-android** (Python + yt-dlp + ffmpeg + QuickJS, licence GPL-3).

```
Dart                                   Kotlin (ytdlp/YtDlpBridge.kt)
YtDlpService ── MethodChannel ytdl/ytdlp ──► init, execute, cancel, update
             ◄─ EventChannel ytdl/ytdlp/events ── une ligne de sortie + progression
                                               └─► youtubedl-android ─► python yt-dlp …
```

- Le pont reste **générique** : les options sont choisies côté Dart (`YtDlpDownloader`).
- **Initialisation** : `YoutubeDL.init` et `FFmpeg.init` décompressent Python et ffmpeg (quelques secondes, la première fois). Lancé en arrière-plan au démarrage.
- **Défis JavaScript de YouTube** : youtubedl-android passe `--js-runtimes quickjs:<libqjs.so>` à yt-dlp. Environ 10 s sur le téléphone.
- **Mise à jour** : Settings → yt-dlp ouvre un panneau avec la version installée, la dernière stable et la dernière nightly (API GitHub). On choisit, rien n'est automatique. À chaque lancement, un message propose la mise à jour si la version installée est plus vieille que la dernière de son canal (la version embarquée, 2025.11.12, prend un 403 sur YouTube).
- **Android** : minSdk 24. `packaging.jniLibs.useLegacyPackaging = true` dans `android/app/build.gradle`.

## Logs

`LogService.d / i / w / e(source, message, {error, stack})` enregistre un log. `source` indique d'où il vient (`YouTube`, `TikTok`, `Library`, `MediaStore`…).

- Gardés en mémoire pour la page Logs (Settings → Advanced), et ajoutés à `<dossier privé>/logs/app.log` (un objet JSON par ligne). Seules les 2000 dernières entrées sont gardées.
- Les logs sous le niveau minimum choisi dans Settings ne sont pas enregistrés.
- `main.dart` enregistre aussi les erreurs que personne n'attrape.
- Une erreur est loguée avec sa stacktrace là où elle est attrapée sans être relancée. Ne jamais loguer de secret (cookies, jetons).

Pour lire le fichier sans l'appli : `adb shell run-as com.zepharaon237.ytdownloader cat files/logs/app.log` (build debug uniquement).

## Compatibilité web

Seule l'interface est testable dans un navigateur : les downloaders (CORS, `dart:io`), MediaStore, yt-dlp et le partage n'existent que sur Android. Le web est désactivé dans le devcontainer : voir [devcontainer.md](devcontainer.md).

## Versions des bibliothèques principales

| Paquet | Version verrouillée |
|---|---|
| youtubedl-android (Gradle, `io.github.junkfood02.youtubedl-android`) | 0.18.1 (yt-dlp mis à jour depuis l'appli) |
| tiktok_scraper | 0.0.9 |
| flutter_inappwebview | 6.1.5 |

Flutter 3.27.2, Dart 3.6.1.
