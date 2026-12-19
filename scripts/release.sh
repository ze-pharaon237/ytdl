#!/usr/bin/env bash
# Compile l'APK release. À lancer dans le devcontainer.
#
#   scripts/release.sh
#
# Tout se fait par questions : version (écrite dans pubspec.yaml), un APK par
# architecture ou un APK universel, puis installation sur le téléphone connecté.
#
# L'APK est signé avec les clés de debug (voir android/app/build.gradle) :
# suffisant pour l'installer soi-même, pas pour le distribuer.
set -euo pipefail

cd "$(dirname "$0")/.."

PUBSPEC=pubspec.yaml
APK_DIR=build/app/outputs/flutter-apk

# --- Affichage et questions -------------------------------------------------

info() { echo "→ $*"; }
ok()   { echo "✔ $*"; }
die()  { echo "✘ $*" >&2; exit 1; }

# ask "question" [défaut] : affiche la question, renvoie la réponse sur stdout.
ask() {
  local prompt=$1 def=${2:-} ans
  [[ -n $def ]] && prompt+=" [$def]"
  read -rp "$prompt : " ans || exit 1
  echo "${ans:-$def}"
}

# confirm "question" o|n : vrai si la réponse est oui. Le 2e argument est le défaut.
confirm() {
  local def=${2:-n} hint ans
  if [[ $def == o ]]; then hint="O/n"; else hint="o/N"; fi
  read -rp "$1 [$hint] " ans || exit 1
  ans=${ans:-$def}
  [[ ${ans,,} == o* || ${ans,,} == y* ]]
}

# --- Version ----------------------------------------------------------------

VERSION_RE='^[0-9]+\.[0-9]+\.[0-9]+\+[0-9]+$'

current_version() {
  sed -nE 's/^version:[[:space:]]*([^[:space:]]+).*/\1/p' "$PUBSPEC"
}

# 1.0.0+1 → 1.0.0+2
next_build() {
  local v=$1
  echo "${v%+*}+$(( ${v#*+} + 1 ))"
}

ask_version() {
  local current=$1 v
  while true; do
    v=$(ask "Nouvelle version (actuelle : $current)" "$(next_build "$current")")
    [[ $v =~ $VERSION_RE ]] && { echo "$v"; return; }
    echo "  Version invalide (format : 1.2.3+4, le nombre après + doit augmenter à chaque APK)" >&2
  done
}

set_version() {
  sed -i -E "s/^version:.*/version: $1/" "$PUBSPEC"
  ok "pubspec.yaml : version $1"
}

# --- Téléphone --------------------------------------------------------------

connected_devices() {
  adb devices | awk 'NR > 1 && $2 == "device" { print $1 }'
}

# Choisit le téléphone : le seul connecté, ou demande s'il y en a plusieurs.
pick_device() {
  local devices
  mapfile -t devices < <(connected_devices)
  case ${#devices[@]} in
    0) return 1 ;;
    1) echo "${devices[0]}" ;;
    *)
      local i
      for i in "${!devices[@]}"; do echo "$((i + 1))) ${devices[$i]}" >&2; done
      i=$(ask "Téléphone" 1)
      [[ $i =~ ^[0-9]+$ && $i -ge 1 && $i -le ${#devices[@]} ]] || die "Choix inconnu : $i"
      echo "${devices[$((i - 1))]}"
      ;;
  esac
}

# APK à installer : l'universel, ou celui de l'architecture du téléphone.
apk_for() {
  local device=$1 split=$2 abi
  if [[ $split == o ]]; then
    abi=$(adb -s "$device" shell getprop ro.product.cpu.abi | tr -d '\r')
    echo "$APK_DIR/app-$abi-release.apk"
  else
    echo "$APK_DIR/app-release.apk"
  fi
}

install_apk() {
  local split=$1 device apk
  command -v adb > /dev/null || die "adb introuvable : installation impossible."
  device=$(pick_device) || die "Aucun téléphone connecté : lancer « make connect », puis installer avec adb install -r <apk>."
  apk=$(apk_for "$device" "$split")
  [[ -f $apk ]] || die "APK introuvable pour ce téléphone : $apk"
  info "Installation de $(basename "$apk") sur $device…"
  adb -s "$device" install -r "$apk"
  ok "Installé"
}

# --- Programme --------------------------------------------------------------

main() {
  command -v flutter > /dev/null || die "flutter introuvable : ce script se lance dans le devcontainer."

  local current version split=n
  current=$(current_version)
  [[ $current =~ $VERSION_RE ]] || die "Version illisible dans $PUBSPEC : « $current »"

  version=$(ask_version "$current")
  [[ $version != "$current" ]] && set_version "$version"

  confirm "Un APK par architecture (plus légers) plutôt qu'un APK universel ?" n && split=o

  local args=(build apk --release)
  [[ $split == o ]] && args+=(--split-per-abi)
  info "flutter ${args[*]}"
  flutter "${args[@]}"

  echo
  ok "APK de la version $version :"
  ls -lh "$APK_DIR"/app*-release.apk | awk '{ printf "  %-6s %s\n", $5, $NF }'

  echo
  if confirm "Installer sur le téléphone connecté ?" n; then
    install_apk "$split"
  fi
}

main "$@"
