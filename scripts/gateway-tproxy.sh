#!/bin/sh
# Transparent-proxy plumbing for the Outpost gateway: steer ONLY forwarded LAN traffic into
# sing-box's "tproxy-in" inbound, while the box's OWN traffic stays direct. The box's own
# packets originate in the OUTPUT chain and never hit the prerouting hook below, so they are
# never captured — this is the whole reason we use tproxy instead of TUN auto_route (which is
# greedy and also grabs the box's own traffic). Pairs with the tproxy inbound in config.json
# (TPROXY_PORT must match its listen_port). Idempotent. Needs nftables + iproute2. Run as root.
#   gateway-tproxy.sh up     install policy routing + nft
#   gateway-tproxy.sh down   remove them
set -eu
PATH="/usr/sbin:/sbin:$PATH"   # nft lives in /usr/sbin

TPROXY_PORT="${TPROXY_PORT:-7895}"
FWMARK="${FWMARK:-1}"
RT_TABLE="${RT_TABLE:-100}"

[ "$(id -u)" = 0 ] || { echo "run as root" >&2; exit 1; }

up() {
  # Deliver fwmark'd packets locally (to the tproxy listener) via a dedicated routing table.
  ip rule list | grep -q "fwmark 0x${FWMARK} lookup ${RT_TABLE}" \
    || ip rule add fwmark "$FWMARK" lookup "$RT_TABLE"
  ip route replace local 0.0.0.0/0 dev lo table "$RT_TABLE"

  # tproxy delivers the packet locally but it keeps its ORIGINAL dst (e.g. 1.1.1.1:443), so
  # ufw's INPUT default-deny would drop it. Let fwmark'd packets past ufw before its drops.
  iptables -C ufw-before-input -m mark --mark "0x${FWMARK}/0x${FWMARK}" -j ACCEPT 2>/dev/null \
    || iptables -I ufw-before-input 1 -m mark --mark "0x${FWMARK}/0x${FWMARK}" -j ACCEPT 2>/dev/null || true

  nft delete table ip outpost_tproxy 2>/dev/null || true
  nft -f - <<NFT
table ip outpost_tproxy {
  set reserved4 {
    type ipv4_addr
    flags interval
    elements = {
      0.0.0.0/8, 10.0.0.0/8, 100.64.0.0/10, 127.0.0.0/8, 169.254.0.0/16,
      172.16.0.0/12, 192.168.0.0/16, 224.0.0.0/4, 240.0.0.0/4
    }
  }
  chain prerouting {
    type filter hook prerouting priority mangle; policy accept;
    # transit traffic only: locally-destined (ssh, DNS to the box) and LAN/reserved dests
    # pass through untouched, so only internet-bound forwarded traffic enters the tunnel.
    fib daddr type local return
    ip daddr @reserved4 return
    meta l4proto tcp tproxy to :${TPROXY_PORT} meta mark set ${FWMARK}
    meta l4proto udp tproxy to :${TPROXY_PORT} meta mark set ${FWMARK}
  }
}
NFT
  echo "tproxy up: fwmark ${FWMARK} -> table ${RT_TABLE}, nft ip/outpost_tproxy -> :${TPROXY_PORT}"
}

down() {
  iptables -D ufw-before-input -m mark --mark "0x${FWMARK}/0x${FWMARK}" -j ACCEPT 2>/dev/null || true
  nft delete table ip outpost_tproxy 2>/dev/null || true
  # drop every duplicate fwmark rule that earlier runs may have left
  while ip rule list | grep -q "fwmark 0x${FWMARK} lookup ${RT_TABLE}"; do
    ip rule del fwmark "$FWMARK" lookup "$RT_TABLE" 2>/dev/null || break
  done
  ip route flush table "$RT_TABLE" 2>/dev/null || true
  echo "tproxy down"
}

case "${1:-up}" in
  up) up ;;
  down) down ;;
  *) echo "usage: $0 {up|down}" >&2; exit 1 ;;
esac
