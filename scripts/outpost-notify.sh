#!/bin/sh
# Outpost Telegram sender. Usage: outpost-notify.sh "message text"
# Honors DRY=1 (print instead of send). Secrets: /etc/outpost/telegram.env
# (TG_TOKEN=..., TG_CHAT=...), 0600, NOT in git. Override path via OUTPOST_TG_ENV.
set -u
[ $# -ge 1 ] || { echo "usage: $0 <message>" >&2; exit 2; }

ENVF="${OUTPOST_TG_ENV:-/etc/outpost/telegram.env}"
TG_TOKEN=""; TG_CHAT=""
# shellcheck disable=SC1090
[ -f "$ENVF" ] && . "$ENVF"

if [ "${DRY:-0}" = 1 ]; then
  echo "TG(dry): $*"
  exit 0
fi

[ -n "$TG_TOKEN" ] || { echo "no TG_TOKEN in $ENVF" >&2; exit 1; }
curl -sS -m 15 "https://api.telegram.org/bot${TG_TOKEN}/sendMessage" \
  -d chat_id="${TG_CHAT}" --data-urlencode "text=$*" >/dev/null 2>&1 \
  || { echo "tg send failed" >&2; exit 1; }
