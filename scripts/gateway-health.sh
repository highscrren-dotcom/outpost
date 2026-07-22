#!/bin/sh
# Outpost gateway health: verify the exit tunnel is up by echoing the external IP through
# the local proxy (127.0.0.1:1080, always routed to the exit). Prints the exit IP or fails.
# Observability only — fail-open is handled by sing-box routing (final: direct).
# Usage: sh gateway-health.sh [port]   (default port 1080). Good for cron/monitoring.
set -eu
PORT="${1:-1080}"
ip=$(curl -fsS -m8 -x "socks5h://127.0.0.1:$PORT" https://api.ipify.org 2>/dev/null || true)
if [ -n "$ip" ]; then
  echo "OK exit-ip=$ip"
  exit 0
fi
echo "FAIL: exit tunnel unreachable via 127.0.0.1:$PORT" >&2
exit 1
