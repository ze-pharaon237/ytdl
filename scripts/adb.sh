#!/usr/bin/env bash
# Connexion adb en Wi-Fi au téléphone de debug. À lancer dans le devcontainer.
#
#   scripts/adb.sh              menu
#   scripts/adb.sh <commande>   connect | pair | tcp | disconnect | status | watch | prepare
#
# Tout se fait par questions, aucun argument à retenir. L'IP du téléphone et la
# dernière adresse qui a marché sont gardées dans ~/.android (volume du
# devcontainer, conservé entre les rebuilds), jamais dans le repo.
set -euo pipefail

CONF="${HOME}/.android/adb-wifi.conf"
TCP_PORT=5555
WATCH_INTERVAL=5

PHONE_IP=""
LAST_ADDR=""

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

ask_ip() {
  local ip
  while true; do
    ip=$(ask "IP du téléphone" "$PHONE_IP")
    [[ $ip =~ ^[0-9]{1,3}(\.[0-9]{1,3}){3}$ ]] && { echo "$ip"; return; }
    echo "  IP invalide (exemple : 192.168.1.42)" >&2
  done
}

ask_port() {
  local port
  while true; do
    port=$(ask "$1")
    [[ $port =~ ^[0-9]{1,5}$ ]] && { echo "$port"; return; }
    echo "  Port invalide (un nombre, exemple : 37415)" >&2
  done
}

ask_code() {
  local code
  while true; do
    code=$(ask "Code d'association (6 chiffres)")
    [[ $code =~ ^[0-9]{6}$ ]] && { echo "$code"; return; }
    echo "  Code invalide (6 chiffres)" >&2
  done
}

# --- Configuration ----------------------------------------------------------

conf_get() {
  if [[ -f $CONF ]]; then sed -n "s/^$1=//p" "$CONF" | tail -n1; fi
}

load_conf() {
  PHONE_IP=$(conf_get PHONE_IP)
  LAST_ADDR=$(conf_get LAST_ADDR)
}

save_conf() {
  mkdir -p "$(dirname "$CONF")"
  printf 'PHONE_IP=%s\nLAST_ADDR=%s\n' "$PHONE_IP" "$LAST_ADDR" > "$CONF"
}

# --- adb --------------------------------------------------------------------

connected_devices() {
  adb devices | awk 'NR > 1 && $2 == "device" { print $1 }'
}

is_connected() {
  connected_devices | grep -xF "$1" > /dev/null
}

# Retire les connexions mortes (« offline »), qui encombrent adb.
forget_dead() {
  adb devices | awk 'NR > 1 && $2 == "offline" { print $1 }' \
    | while read -r addr; do adb disconnect "$addr" > /dev/null 2>&1 || true; done
}

# try_connect ip:port [silencieux] : vrai si le téléphone est prêt à l'usage.
try_connect() {
  local addr=$1 quiet=${2:-} out i
  out=$(timeout 10 adb connect "$addr" 2>&1) || true
  [[ -z $quiet ]] && echo "  adb : $out"
  # « connected » ne suffit pas : on attend l'état « device ».
  for i in 1 2 3 4 5; do
    is_connected "$addr" && return 0
    sleep 1
  done
  adb disconnect "$addr" > /dev/null 2>&1 || true
  return 1
}

# prepare_logs ip:port : rend les logs de l'appli lisibles par flutter run.
#  - Les Honor / Huawei filtrent les logs (persist.log.tag = S). Le réglage
#    global « log.tag I » n'y change rien (testé sur Honor PTP-N49) : seul un
#    réglage par tag passe. On ouvre « flutter », qui porte l'annonce du VM
#    service et les print() de l'appli. Perdu au redémarrage du téléphone.
#  - flutter run lit logcat à partir de la dernière ligne déjà présente, incluse.
#    Si c'est l'annonce du VM service d'un lancement précédent, il se connecte à
#    un processus mort. Vider le buffer avant chaque lancement l'évite.
prepare_logs() {
  local addr=$1
  adb -s "$addr" shell setprop log.tag.flutter V \
    || info "$addr : impossible de régler log.tag.flutter (flutter run risque de rester bloqué)."
  adb -s "$addr" logcat -c > /dev/null 2>&1 \
    || info "$addr : impossible de vider logcat (flutter run peut viser un ancien processus)."
}

# --- Commandes --------------------------------------------------------------

cmd_pair() {
  cat <<'EOF'
Sur le téléphone : Options pour les développeurs → Débogage sans fil
→ « Associer l'appareil avec un code d'association » (pas le QR code).
Garde cette fenêtre ouverte : elle affiche l'IP, le port et le code.
EOF
  local ip port code out
  ip=$(ask_ip)
  port=$(ask_port "Port affiché dans la fenêtre d'association")
  code=$(ask_code)
  out=$(timeout 30 adb pair "$ip:$port" "$code" 2>&1) || true
  echo "  adb : $out"
  grep -q "Successfully paired" <<< "$out" \
    || die "Appairage échoué. Vérifie le port (celui de la fenêtre d'association) et que le code n'a pas expiré."
  PHONE_IP=$ip
  save_conf
  ok "Appairé. Ce n'est plus nécessaire tant que le volume ~/.android existe."
}

cmd_connect() {
  local devices ip port
  forget_dead
  devices=$(connected_devices)
  if [[ -n $devices ]]; then
    ok "Déjà connecté : ${devices//$'\n'/ }"
    cmd_prepare
    return
  fi

  if [[ -n $LAST_ADDR ]]; then
    info "Essai sur la dernière adresse ($LAST_ADDR)…"
    if try_connect "$LAST_ADDR" quiet; then
      ok "Connecté : $LAST_ADDR"
      cmd_prepare
      return
    fi
    info "Pas de réponse (port changé ou débogage sans fil coupé)."
  fi

  if ! confirm "Le téléphone est-il déjà appairé avec ce devcontainer ?" o; then
    cmd_pair
  fi

  cat <<'EOF'
Sur le téléphone : écran principal de « Débogage sans fil »,
ligne « Adresse IP et port » (ce n'est pas le port de la fenêtre d'association).
EOF
  ip=$(ask_ip)
  port=$(ask_port "Port de connexion")
  try_connect "$ip:$port" \
    || die "Connexion échouée. « refused » : mauvais port ou débogage sans fil coupé. « failed to authenticate » : pas appairé, relance et réponds non à la question sur l'appairage."
  PHONE_IP=$ip
  LAST_ADDR="$ip:$port"
  save_conf
  ok "Connecté : $LAST_ADDR"
  cmd_prepare
}

# Bascule le téléphone en adb TCP classique sur un port fixe : indépendant de
# l'interrupteur « Débogage sans fil », tient jusqu'au redémarrage du téléphone.
# Contrepartie : connexion non chiffrée, port ouvert sur le réseau local.
cmd_tcp() {
  local devices addr ip
  devices=$(connected_devices)
  [[ -n $devices ]] || die "Aucun téléphone connecté : lance d'abord « connect »."
  addr=$(head -n1 <<< "$devices")
  ip=${addr%:*}
  if [[ $addr == "$ip:$TCP_PORT" ]]; then
    ok "Déjà en mode TCP : $addr"
    return
  fi
  echo "Le mode TCP n'est pas chiffré et laisse le port $TCP_PORT ouvert sur ton réseau jusqu'au redémarrage du téléphone."
  confirm "Passer $addr en mode TCP sur le port $TCP_PORT ?" n || return 0
  adb -s "$addr" tcpip "$TCP_PORT"
  sleep 2
  adb disconnect "$addr" > /dev/null 2>&1 || true
  try_connect "$ip:$TCP_PORT" || die "Le téléphone ne répond pas sur $ip:$TCP_PORT."
  PHONE_IP=$ip
  LAST_ADDR="$ip:$TCP_PORT"
  save_conf
  ok "Connecté en mode TCP : $LAST_ADDR"
  cmd_prepare
}

# Prépare chaque téléphone connecté avant un lancement (voir prepare_logs).
# Appelé par « make run » et par la tâche VS Code lancée avant chaque F5.
cmd_prepare() {
  local devices addr
  devices=$(connected_devices)
  [[ -n $devices ]] || die "Aucun téléphone connecté : lance d'abord « make connect »."
  while read -r addr; do
    prepare_logs "$addr"
  done <<< "$devices"
  ok "Logs prêts pour flutter run (tag flutter ouvert, logcat vidé)."
}

cmd_disconnect() {
  adb disconnect > /dev/null 2>&1 || true
  ok "Toutes les connexions adb sont fermées."
}

cmd_status() {
  adb devices -l
  echo "IP mémorisée : ${PHONE_IP:-aucune}"
  echo "Dernière adresse : ${LAST_ADDR:-aucune}"
}

# Surveille la connexion et la relance dès qu'elle tombe. Ctrl+C pour arrêter.
cmd_watch() {
  [[ -n $LAST_ADDR ]] || die "Aucune adresse connue : lance d'abord « connect »."
  local state="" new
  info "Surveillance de $LAST_ADDR toutes les ${WATCH_INTERVAL} s (Ctrl+C pour arrêter)."
  while true; do
    if is_connected "$LAST_ADDR" || try_connect "$LAST_ADDR" quiet; then
      new=up
    else
      new=down
    fi
    if [[ $new != "$state" ]]; then
      if [[ $new == up ]]; then
        ok "$(date +%T) connecté"
      else
        info "$(date +%T) connexion perdue, nouvelles tentatives…"
      fi
      state=$new
    fi
    sleep "$WATCH_INTERVAL"
  done
}

menu() {
  local choice
  cat <<'EOF'
1) Connecter (appairage si besoin)
2) Appairer seulement
3) Passer en mode TCP (port fixe)
4) Surveiller et reconnecter
5) État
6) Déconnecter
7) Préparer les logs avant flutter run
EOF
  choice=$(ask "Choix")
  case $choice in
    1) cmd_connect ;;
    2) cmd_pair ;;
    3) cmd_tcp ;;
    4) cmd_watch ;;
    5) cmd_status ;;
    6) cmd_disconnect ;;
    7) cmd_prepare ;;
    *) die "Choix inconnu : $choice" ;;
  esac
}

main() {
  command -v adb > /dev/null || die "adb introuvable : ce script se lance dans le devcontainer."
  load_conf
  case ${1:-menu} in
    connect)    cmd_connect ;;
    pair)       cmd_pair ;;
    tcp)        cmd_tcp ;;
    watch)      cmd_watch ;;
    status)     cmd_status ;;
    disconnect) cmd_disconnect ;;
    prepare)    cmd_prepare ;;
    menu)       menu ;;
    *) die "Commande inconnue : $1 (connect, pair, tcp, watch, status, disconnect, prepare)" ;;
  esac
}

main "$@"
