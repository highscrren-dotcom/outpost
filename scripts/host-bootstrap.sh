#!/bin/sh
# Outpost host bootstrap for Debian 13 (also works on Ubuntu 24.04). Idempotent.
# Installs Docker CE + compose plugin, enables IP forwarding (needed for the gateway),
# sets timezone, unattended-upgrades, and a conservative ufw. Run ON THE BOX as root/sudo.
set -eu

here=$(cd "$(dirname "$0")" && pwd)
# shellcheck disable=SC1091
[ -f "$here/../.env" ] && . "$here/../.env" || true
TIMEZONE="${TIMEZONE:-Etc/UTC}"
LAN_SUBNET="${LAN_SUBNET:-192.168.0.0/16}"

[ "$(id -u)" = 0 ] || { echo "run as root (sudo sh scripts/host-bootstrap.sh)" >&2; exit 1; }
export DEBIAN_FRONTEND=noninteractive

echo "== apt update/upgrade =="
apt-get update -qq
apt-get upgrade -y -qq
apt-get install -y -qq ca-certificates curl gnupg ufw unattended-upgrades rsync nftables

echo "== timezone: $TIMEZONE =="
timedatectl set-timezone "$TIMEZONE" || true

echo "== Docker CE =="
if ! command -v docker >/dev/null 2>&1; then
  install -m 0755 -d /etc/apt/keyrings
  # shellcheck disable=SC1091
  . /etc/os-release
  curl -fsSL "https://download.docker.com/linux/$ID/gpg" -o /etc/apt/keyrings/docker.asc
  chmod a+r /etc/apt/keyrings/docker.asc
  echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.asc] https://download.docker.com/linux/$ID $VERSION_CODENAME stable" \
    > /etc/apt/sources.list.d/docker.list
  apt-get update -qq
  apt-get install -y -qq docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
  systemctl enable --now docker
else
  echo "docker already installed: $(docker --version)"
fi

echo "== IP forwarding (gateway needs it to route LAN clients) =="
cat > /etc/sysctl.d/99-outpost.conf <<EOF
net.ipv4.ip_forward=1
net.ipv6.conf.all.forwarding=1
EOF
sysctl --system >/dev/null

echo "== unattended-upgrades =="
dpkg-reconfigure -f noninteractive unattended-upgrades || true

echo "== auto power-on after AC power loss =="
# Apple firmware re-arms "stay off after power loss" on every boot; a oneshot unit
# clears the bit each boot (see configs/systemd/outpost-autopoweron.service).
product=$(cat /sys/class/dmi/id/product_name 2>/dev/null || echo unknown)
case "$product" in
  Macmini*)
    apt-get install -y -qq pciutils
    install -m 0644 "$here/../configs/systemd/outpost-autopoweron.service" \
      /etc/systemd/system/outpost-autopoweron.service
    systemctl daemon-reload
    systemctl enable --now outpost-autopoweron.service
    echo "  enabled: box powers on when AC returns (GEN_PMCON_3=$(setpci -s 00:1f.0 0xa4.b))"
    ;;
  *)
    echo "  skipped ($product is not a Mac mini) — set BIOS 'Restore on AC Power Loss' instead"
    ;;
esac

echo "== ufw (allow ssh + LAN services; forwarding ON for the gateway) =="
# The box forwards LAN client traffic through sing-box -> ufw must allow forwarding.
sed -i 's/^DEFAULT_FORWARD_POLICY=.*/DEFAULT_FORWARD_POLICY="ACCEPT"/' /etc/default/ufw || true
ufw allow OpenSSH >/dev/null 2>&1 || ufw allow 22/tcp >/dev/null 2>&1 || true
ufw allow from "$LAN_SUBNET" to any port 53 proto udp >/dev/null 2>&1 || true
ufw allow from "$LAN_SUBNET" to any port 53 proto tcp >/dev/null 2>&1 || true
ufw allow from "$LAN_SUBNET" to any port 3080 proto tcp >/dev/null 2>&1 || true  # AdGuard UI
ufw allow from "$LAN_SUBNET" to any port 8222 proto tcp >/dev/null 2>&1 || true  # Vaultwarden
# OpenSSH is already allowed, so enabling won't drop the current session.
ufw --force enable >/dev/null 2>&1 || true
ufw status verbose || true

echo "== done: docker + ip_forward + timezone + ufw ready =="
