# EJS (solveur JavaScript de yt-dlp)

Ces deux fichiers résolvent les défis JavaScript (`n`, signature) des URL de flux YouTube. Sans eux, YouTube répond 403 au téléchargement. Ils tournent dans une WebView invisible : voir `lib/features/downloader/youtube/youtube_js_solver.dart`.

| Fichier | Rôle | SHA-256 |
|---|---|---|
| `yt.solver.lib.min.js` | analyseur et générateur JS (meriyah, ISC ; astring, MIT) | `e6fe4b2737342acc9d89fa5f92d396327f70e4eb440502559dd10698db4eeb92` |
| `yt.solver.core.min.js` | le solveur, point d'entrée `jsc.default(input)` | `0d53402acfb7633a0cef0f7721a4c6afcaf535e69b9929b3735cd91d86b4d304` |

- Version : **0.9.0** (5 décembre 2026), licence Unlicense.
- Source : https://github.com/yt-dlp/ejs/releases/tag/0.9.0

## Mettre à jour

Quand YouTube change son player, le solveur peut ne plus trouver ses fonctions. Les logs montrent alors `JS solver could not solve n` ou `JS solver failed`, puis un 403 au téléchargement.

1. Télécharger `yt.solver.lib.min.js` et `yt.solver.core.min.js` de la dernière release de https://github.com/yt-dlp/ejs/releases.
2. Les remplacer ici et mettre à jour ce fichier (version, SHA-256 : `sha256sum assets/ejs/*.js`).
3. Si le format a changé (nom du point d'entrée, `require`), adapter `_glue` et `_helper` dans `youtube_js_solver.dart`.
