#!/bin/sh
# Render config.json from config.json.example: inject the exit outbound per EXIT_MODE.
# Network params come from ../../.env; secrets from ./.env (gitignored). The rendered
# config.json embeds secrets -> it is gitignored. Idempotent: safe to re-run.
#
# Values are read LITERALLY (KEY=<rest of line>), NOT sourced by the shell, so special
# chars and the JSON in OUTBOUND_JSON survive intact. Avoid a literal " or \ in passwords.
set -eu

here=$(cd "$(dirname "$0")" && pwd)
root_env="$here/../../.env"
stack_env="$here/.env"
tmpl="$here/config.json.example"
out="$here/config.json"

[ -f "$tmpl" ] || { echo "missing $tmpl" >&2; exit 1; }
[ -f "$stack_env" ] || { echo "missing $stack_env — run: cp .env.example .env and fill secrets" >&2; exit 1; }

# read a KEY's value (everything after the first '='); strips a trailing " # inline comment"
# (comment must be whitespace-preceded, so a '#' inside a pasted secret/JSON is kept) and
# trims trailing spaces. Empty if file/key absent.
getval() { [ -f "$1" ] && sed -n "s/^$2=//p" "$1" | head -n1 | sed 's/[[:space:]]\{1,\}#.*$//; s/[[:space:]]*$//' || true; }

EXIT_MODE=$(getval "$root_env" EXIT_MODE); EXIT_MODE="${EXIT_MODE:-subscription}"

case "$EXIT_MODE" in
  vps)
    VPS_HOST=$(getval "$root_env" VPS_HOST)
    VPS_HY2_PORT=$(getval "$root_env" VPS_HY2_PORT); VPS_HY2_PORT="${VPS_HY2_PORT:-443}"
    VPS_HY2_PASSWORD=$(getval "$stack_env" VPS_HY2_PASSWORD)
    [ -n "$VPS_HOST" ] || { echo "set VPS_HOST in ../../.env" >&2; exit 1; }
    [ -n "$VPS_HY2_PASSWORD" ] || { echo "set VPS_HY2_PASSWORD in ./.env" >&2; exit 1; }
    exit_outbound=$(printf '{ "type": "hysteria2", "tag": "exit", "server": "%s", "server_port": %s, "password": "%s", "tls": { "enabled": true, "server_name": "%s" } },' \
      "$VPS_HOST" "$VPS_HY2_PORT" "$VPS_HY2_PASSWORD" "$VPS_HOST")
    ;;
  subscription)
    # DRAFT: subscription -> sing-box outbound is provider-specific. For now require a
    # ready outbound (tag "exit") in ./.env as OUTBOUND_JSON. See README.
    OUTBOUND_JSON=$(getval "$stack_env" OUTBOUND_JSON)
    [ -n "$OUTBOUND_JSON" ] || { echo "subscription mode: set OUTBOUND_JSON (a sing-box outbound, tag \"exit\") in ./.env — see README" >&2; exit 1; }
    exit_outbound="$OUTBOUND_JSON,"
    ;;
  *)
    echo "unknown EXIT_MODE=$EXIT_MODE (want: vps | subscription)" >&2; exit 1;;
esac

# Stitch: template up to the placeholder line, then the exit outbound, then the rest.
# Split on the literal placeholder — no regex over secret content, so special chars are safe.
before=$(sed -n '1,/__EXIT_OUTBOUND__/p' "$tmpl" | sed '$d')
after=$(sed '1,/__EXIT_OUTBOUND__/d' "$tmpl")
{ printf '%s\n' "$before"; printf '    %s\n' "$exit_outbound"; printf '%s\n' "$after"; } > "$out"

echo "rendered $out (EXIT_MODE=$EXIT_MODE)"
echo "next: docker compose up -d"
