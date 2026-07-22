#!/bin/sh
# One-shot boot notification: the box came online. Wired as a systemd oneshot after
# network-online.target (see configs/systemd/outpost-boot-notify.service).
set -u
here=$(cd "$(dirname "$0")" && pwd)
NOTIFY="$here/outpost-notify.sh"

host=$(hostname 2>/dev/null || echo box)
ip=$(hostname -I 2>/dev/null | awk '{print $1}')
up=$(uptime -p 2>/dev/null || true)

"$NOTIFY" "🟢 Форпост онлайн: $host (${ip:-?}) загрузился. ${up:-}"
