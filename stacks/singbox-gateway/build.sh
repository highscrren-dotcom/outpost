#!/bin/sh
# Render config.json from config.json.example: inject the exit per EXIT_MODE.
# Network params come from ../../.env; secrets from ./.env (gitignored). The rendered
# config.json embeds secrets -> it is gitignored. Idempotent: safe to re-run.
#
# The exit comes in two shapes, injected at two placeholders in the template:
#   __EXIT_OUTBOUND__  — a normal outbound (VLESS/Reality/xhttp, Hysteria2, ...) in "outbounds"
#   __EXIT_ENDPOINT__  — a wireguard/AmneziaWG endpoint in "endpoints" (WG is an endpoint since 1.11)
# Exactly one is filled; the other placeholder line is dropped. Both carry tag "exit".
#
# Values are read LITERALLY (KEY=<rest of line>), NOT sourced by the shell, so special
# chars and the JSON survive intact. Avoid a literal " or \ in passwords.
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

# swap a placeholder LINE for content (or drop the line if content is empty). Split on the
# literal token — no regex over secret content, so special chars in the JSON stay intact.
swap() { # <infile> <outfile> <token> <content>
  _before=$(sed -n "1,/$3/p" "$1" | sed '$d')
  _after=$(sed "1,/$3/d" "$1")
  { printf '%s\n' "$_before"; [ -n "$4" ] && printf '    %s\n' "$4"; printf '%s\n' "$_after"; } > "$2"
}

EXIT_MODE=$(getval "$root_env" EXIT_MODE); EXIT_MODE="${EXIT_MODE:-subscription}"
exit_outbound=""   # goes into "outbounds" (needs a trailing comma: direct/block follow it)
exit_endpoint=""   # goes into "endpoints" (alone in the array: no trailing comma)
exit_kind=""

case "$EXIT_MODE" in
  vps)
    VPS_HOST=$(getval "$root_env" VPS_HOST)
    VPS_HY2_PORT=$(getval "$root_env" VPS_HY2_PORT); VPS_HY2_PORT="${VPS_HY2_PORT:-443}"
    VPS_HY2_PASSWORD=$(getval "$stack_env" VPS_HY2_PASSWORD)
    [ -n "$VPS_HOST" ] || { echo "set VPS_HOST in ../../.env" >&2; exit 1; }
    [ -n "$VPS_HY2_PASSWORD" ] || { echo "set VPS_HY2_PASSWORD in ./.env" >&2; exit 1; }
    exit_outbound=$(printf '{ "type": "hysteria2", "tag": "exit", "server": "%s", "server_port": %s, "password": "%s", "tls": { "enabled": true, "server_name": "%s" } },' \
      "$VPS_HOST" "$VPS_HY2_PORT" "$VPS_HY2_PASSWORD" "$VPS_HOST")
    exit_kind="hysteria2 outbound"
    ;;
  subscription)
    # Paste a ready exit (tag "exit") into ./.env. ENDPOINT_JSON (wireguard/AmneziaWG) takes
    # precedence over OUTBOUND_JSON — clear it to fall back to the outbound. See README/.env.example.
    ENDPOINT_JSON=$(getval "$stack_env" ENDPOINT_JSON)
    OUTBOUND_JSON=$(getval "$stack_env" OUTBOUND_JSON)
    if [ -n "$ENDPOINT_JSON" ]; then
      exit_endpoint="$ENDPOINT_JSON"; exit_kind="wireguard/awg endpoint"
    elif [ -n "$OUTBOUND_JSON" ]; then
      exit_outbound="$OUTBOUND_JSON,"; exit_kind="outbound"
    else
      echo "subscription mode: set ENDPOINT_JSON (wireguard/awg) or OUTBOUND_JSON (tag \"exit\") in ./.env — see README" >&2; exit 1
    fi
    ;;
  *)
    echo "unknown EXIT_MODE=$EXIT_MODE (want: vps | subscription)" >&2; exit 1;;
esac

# Two passes: endpoint first, then outbound (via a temp file so both placeholders resolve).
tmp="$out.tmp.$$"
swap "$tmpl" "$tmp"  __EXIT_ENDPOINT__ "$exit_endpoint"
swap "$tmp"  "$out"  __EXIT_OUTBOUND__ "$exit_outbound"
rm -f "$tmp"

echo "rendered $out (EXIT_MODE=$EXIT_MODE, exit=$exit_kind)"
echo "next: docker compose up -d"
