#!/bin/sh
# Render sing-box.json from sing-box.json.example: inject HY2_PASSWORD from ./.env.
# The rendered file holds the secret -> it is gitignored. Idempotent: safe to re-run.
# Set YOUR.DOMAIN and the ACME email in sing-box.json.example first.
#
# The password is read LITERALLY (not sourced by the shell). Avoid a literal " or \ in it.
set -eu

here=$(cd "$(dirname "$0")" && pwd)
stack_env="$here/.env"
tmpl="$here/sing-box.json.example"
out="$here/sing-box.json"

[ -f "$tmpl" ] || { echo "missing $tmpl" >&2; exit 1; }
[ -f "$stack_env" ] || { echo "missing $stack_env — run: cp .env.example .env and fill HY2_PASSWORD" >&2; exit 1; }

getval() { [ -f "$1" ] && sed -n "s/^$2=//p" "$1" | head -n1 || true; }
HY2_PASSWORD=$(getval "$stack_env" HY2_PASSWORD)
[ -n "$HY2_PASSWORD" ] || { echo "set HY2_PASSWORD in ./.env" >&2; exit 1; }

# escape sed-special chars in the password (delimiter is |)
esc=$(printf '%s' "$HY2_PASSWORD" | sed -e 's/[\\/&|]/\\&/g')
sed "s|__HY2_PASSWORD__|$esc|g" "$tmpl" > "$out"

if grep -q 'YOUR.DOMAIN' "$out"; then
  echo "WARNING: YOUR.DOMAIN still present in $out — edit sing-box.json.example (domain + email) and re-run" >&2
fi

echo "rendered $out"
echo "next: docker compose up -d   (open 443/udp and 80/tcp on the VPS firewall)"
