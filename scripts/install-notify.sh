#!/bin/sh
# Install the Outpost Telegram notifier on the box: host scripts + systemd timers.
# Idempotent. Run as root ON THE BOX from the repo root:  sudo sh scripts/install-notify.sh
set -eu
[ "$(id -u)" = 0 ] || { echo "run as root (sudo sh scripts/install-notify.sh)" >&2; exit 1; }

here=$(cd "$(dirname "$0")" && pwd)
repo=$(cd "$here/.." && pwd)

echo "== scripts -> /usr/local/bin =="
install -m 0755 "$here/outpost-notify.sh"      /usr/local/bin/outpost-notify.sh
install -m 0755 "$here/outpost-health.sh"      /usr/local/bin/outpost-health.sh
install -m 0755 "$here/outpost-boot-notify.sh" /usr/local/bin/outpost-boot-notify.sh

echo "== secrets -> /etc/outpost/telegram.env =="
install -d -m 0755 /etc/outpost
if [ ! -f /etc/outpost/telegram.env ]; then
  install -m 0600 "$repo/configs/systemd/telegram.env.example" /etc/outpost/telegram.env
  echo "  created /etc/outpost/telegram.env — FILL TG_TOKEN and TG_CHAT (chmod 0600)"
else
  echo "  keeping existing /etc/outpost/telegram.env"
fi

echo "== systemd units -> /etc/systemd/system =="
for u in outpost-health.service outpost-health.timer outpost-boot-notify.service; do
  install -m 0644 "$repo/configs/systemd/$u" "/etc/systemd/system/$u"
done

systemctl daemon-reload
systemctl enable --now outpost-health.timer
systemctl enable outpost-boot-notify.service   # fires on next boot

echo
echo "done. next:"
echo "  1) fill /etc/outpost/telegram.env (TG_TOKEN, TG_CHAT)"
echo "  2) test send:   /usr/local/bin/outpost-notify.sh 'тест Форпост'"
echo "  3) dry health:  DRY=1 /usr/local/bin/outpost-health.sh --dry"
echo "  4) timer:       systemctl list-timers outpost-health.timer"
