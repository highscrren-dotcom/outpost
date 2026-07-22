#!/bin/sh
# Outpost health -> Telegram. Runs ~every 5 min (systemd timer). Alerts ONLY on state
# transitions (state file, no noise). Covers: exit tunnel (обход), docker containers,
# disk usage. Daily heartbeat (>=09:00) with a summary + pending apt updates.
#   usage: outpost-health.sh [--dry]   (--dry: print, never send/save state)
set -u
DRY=0; [ "${1:-}" = "--dry" ] && DRY=1; export DRY

here=$(cd "$(dirname "$0")" && pwd)
NOTIFY="$here/outpost-notify.sh"

# Optional config overrides may live in telegram.env (PROXY_PORT, DISK_WARN, CONTAINERS...)
ENVF="${OUTPOST_TG_ENV:-/etc/outpost/telegram.env}"
# shellcheck disable=SC1090
[ -f "$ENVF" ] && . "$ENVF"

STATE="${OUTPOST_STATE:-/var/lib/outpost/health.state}"
[ "$DRY" = 1 ] || mkdir -p "$(dirname "$STATE")" 2>/dev/null || true

PROXY_PORT="${PROXY_PORT:-1080}"
DISK_MOUNT="${DISK_MOUNT:-/}"
DISK_WARN="${DISK_WARN:-85}"; DISK_CRIT="${DISK_CRIT:-93}"
CONTAINERS="${CONTAINERS:-singbox-gateway adguardhome}"

st_get() { sed -n "s/^$1=//p" "$STATE" 2>/dev/null | head -1; }
st_set() {
  [ "$DRY" = 1 ] && return 0
  tmp="$STATE.tmp"
  grep -v "^$1=" "$STATE" 2>/dev/null > "$tmp" || true
  echo "$1=$2" >> "$tmp"; mv "$tmp" "$STATE"
}

msgs=""
add() { msgs="$msgs
$1"; }

# 1) exit tunnel (обход) — 127.0.0.1:PROXY_PORT is routed straight to the exit
exip=$(curl -fsS -m8 -x "socks5h://127.0.0.1:$PROXY_PORT" https://api.ipify.org 2>/dev/null || true)
[ -n "$exip" ] && tun=up || tun=down
old=$(st_get tunnel); old=${old:-up}
if [ "$tun" != "$old" ]; then
  [ "$tun" = down ] && add "🔴 Обход недоступен: exit-туннель молчит (127.0.0.1:$PROXY_PORT)."
  [ "$tun" = up ]   && add "✅ Обход восстановлен (exit $exip)."
  st_set tunnel "$tun"
fi

# 2) docker containers
for c in $CONTAINERS; do
  cur=$(docker inspect -f '{{.State.Status}}' "$c" 2>/dev/null | tr -d '\r\n')
  [ -n "$cur" ] || cur=missing
  [ "$cur" = running ] && cst=up || cst=down
  key="cont_$(echo "$c" | tr -c 'a-zA-Z0-9_' '_')"
  oc=$(st_get "$key"); oc=${oc:-up}
  if [ "$cst" != "$oc" ]; then
    [ "$cst" = down ] && add "🔴 Сервис $c: $cur."
    [ "$cst" = up ]   && add "✅ Сервис $c снова работает."
    st_set "$key" "$cst"
  fi
done

# 3) disk
use=$(df -P "$DISK_MOUNT" 2>/dev/null | awk 'NR==2{gsub("%","",$5);print $5}')
if [ -n "$use" ]; then
  if   [ "$use" -ge "$DISK_CRIT" ]; then dlvl=crit
  elif [ "$use" -ge "$DISK_WARN" ]; then dlvl=warn
  else dlvl=ok; fi
  od=$(st_get disk); od=${od:-ok}
  if [ "$dlvl" != "$od" ]; then
    [ "$dlvl" = crit ] && add "🔴 Диск $DISK_MOUNT: ${use}% — критично."
    [ "$dlvl" = warn ] && add "🌡 Диск $DISK_MOUNT: ${use}% — заполняется."
    [ "$dlvl" = ok ]   && add "✅ Диск $DISK_MOUNT: ${use}% — норма."
    st_set disk "$dlvl"
  fi
fi

# 4) daily heartbeat (>=09:00) + apt updates
TODAY=$(date +%F); HR=$(date +%H); HR=${HR#0}; [ -z "$HR" ] && HR=0
if [ "$(st_get hb)" != "$TODAY" ] && [ "$HR" -ge 9 ]; then
  upd=$(apt-get -s upgrade 2>/dev/null | grep -c '^Inst'); upd=${upd:-0}
  sec=$(apt-get -s upgrade 2>/dev/null | grep '^Inst' | grep -ci security); sec=${sec:-0}
  add "✅ Форпост жив. обход=$tun, диск $DISK_MOUNT=${use:-?}%, апдейтов=$upd (security ~$sec)."
  st_set hb "$TODAY"
fi

# send one message, only if something changed
[ -n "$msgs" ] && "$NOTIFY" "Форпост:$msgs"
echo "tunnel=$tun disk=${use:-?}% containers=[$CONTAINERS] dry=$DRY"
