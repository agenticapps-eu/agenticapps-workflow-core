#!/usr/bin/env bash
# board-vps.sh — run the flow-mail board on a server, behind tailscale serve.
#
#   board-vps.sh --ssh <user@host> --tailnet-name <name.ts.net>
#                [--port 4117] [--https-port 4443] [--dir /srv/flow-board]
#                [--status | --remove]
#
# One SSH call runs the whole remote script. It prints `tailscale serve status`
# and `docker ps` first and last. Install refuses, changing nothing, if a
# container `flow-board` exists, the port is listening, or serve already has
# the HTTPS port. Otherwise it starts node:22-slim as `flow-board` (host
# network, restart unless stopped, labelled as ours and opted out of
# watchtower), installs @vercel/board 0.87.1 into <dir>/cli with install
# scripts off, and serves <dir>/data. Only once the board answers on 127.0.0.1
# and listens nowhere else is the serve entry added; otherwise the container is
# removed again. --remove takes back only a labelled container and a serve
# entry that proxies to the port, and keeps the data.
#
# The server needs docker, tailscale, ss, curl and jq. Nothing here names a
# host: this repository is public.
set -uo pipefail

no() { echo "board-vps: $1" >&2; exit 2; }
val() { [ $# -ge 2 ] || no "$1 needs a value"; }
target="" name="" port=4117 https=4443 dir=/srv/flow-board mode=install
while [ $# -gt 0 ]; do
  case "$1" in
    --ssh) val "$@"; target="$2"; shift 2 ;;
    --tailnet-name) val "$@"; name="$2"; shift 2 ;;
    --port) val "$@"; port="$2"; shift 2 ;;
    --https-port) val "$@"; https="$2"; shift 2 ;;
    --dir) val "$@"; dir="$2"; shift 2 ;;
    --status) mode=status; shift ;;
    --remove) mode=remove; shift ;;
    -h | --help) sed -n '2,20p' "$0"; exit 0 ;;
    *) no "unknown argument $1" ;;
  esac
done
[[ "$target" =~ ^[A-Za-z0-9_.@-]+$ ]] || no "--ssh needs user@host"
[[ "$name" =~ ^[A-Za-z0-9]([A-Za-z0-9-]*[A-Za-z0-9])?(\.[A-Za-z0-9]([A-Za-z0-9-]*[A-Za-z0-9])?)+$ ]] || no "--tailnet-name needs a DNS name"
for p in "$port" "$https"; do
  [[ "$p" =~ ^[0-9]+$ ]] && [ "$p" -ge 1024 ] && [ "$p" -le 65535 ] || no "ports must be 1024-65535"
done
[[ "$dir" =~ ^/[A-Za-z0-9_./-]+$ ]] || no "--dir needs an absolute path"

{
  printf 'PORT=%q HTTPS=%q DIR=%q NAME=%q MODE=%q WAIT=%q\n' "$port" "$https" "$dir" "$name" "$mode" "${FLOW_BOARD_WAIT:-120}"
  cat <<'REMOTE'
set -u
# node:22-slim as pulled 2026-12-21; the board CLI needs Node >= 22.18.
IMAGE=node:22-slim@sha256:c88745c2d38bc82ba20d2bdfdb18423b1d2b8968dbcfc6dbae140044ed14b31e
show() { echo "== tailscale serve status"; tailscale serve status 2>&1; echo "== docker ps"; docker ps 2>&1; }
# Inspections fail loudly: a failed one must never read as "nothing there".
listeners() { local o; o="$(ss -ltnH)" || return 1; printf '%s\n' "$o" | awk -v p=":$PORT" 'substr($4, length($4) - length(p) + 1) == p { print $4 }'; }
serve_json() { local j; j="$(tailscale serve status --json)" || return 1; [ -n "$j" ] || j='{}'; jq -e 'type == "object"' >/dev/null 2>&1 <<<"$j" || return 1; printf '%s' "$j"; }
serve_has() { jq -e --arg k "$HTTPS" '(.TCP // {}) | has($k)' >/dev/null <<<"$1"; }
serve_proxy() { jq -r --arg k ":$HTTPS" '(.Web // {}) | to_entries[] | select(.key | endswith($k)) | .value.Handlers["/"].Proxy // empty' <<<"$1"; }
ours() { [ "$(docker container inspect -f '{{index .Config.Labels "agenticapps.flow-board"}}' flow-board 2>/dev/null)" = "$HTTPS" ]; }
show
rc=0
case "$MODE" in
status) ;;
install)
  if ! docker info >/dev/null 2>&1; then echo "refused: docker does not answer"; rc=1
  elif ! l="$(listeners)"; then echo "refused: ss failed, so port $PORT cannot be checked"; rc=1
  elif ! sj="$(serve_json)"; then echo "refused: tailscale serve status --json failed or is not JSON"; rc=1
  elif docker container inspect flow-board >/dev/null 2>&1; then echo "refused: a container flow-board exists"; rc=1
  elif [ -n "$l" ]; then echo "refused: port $PORT is already listening"; rc=1
  elif serve_has "$sj"; then echo "refused: tailscale serve already has port $HTTPS"; rc=1
  else
    mkdir -p "$DIR/data" "$DIR/cli"
    docker run -d --name flow-board \
      --label "agenticapps.flow-board=$HTTPS" --label com.centurylinklabs.watchtower.enable=false \
      --network host --restart unless-stopped \
      -v "$DIR/data:/data" -v "$DIR/cli:/cli" "$IMAGE" \
      sh -c 'v=$(node -p "require(\"/cli/node_modules/@vercel/board/package.json\").version" 2>/dev/null); [ "$v" = 0.87.1 ] || npm install --prefix /cli --ignore-scripts --no-audit --no-fund @vercel/board@0.87.1 || exit 1; exec /cli/node_modules/.bin/vb serve --port "$0" --no-open --dir /data --tailscale "$1"' \
      "$PORT" "$NAME:$HTTPS" >/dev/null
    up=0 i=0
    while [ "$i" -lt "$WAIT" ]; do
      code="$(curl -s -o /dev/null -w '%{http_code}' --max-time 2 "http://127.0.0.1:$PORT/api/board")"
      [ -n "$code" ] && [ "$code" != 000 ] && { up=1; break; }
      sleep 1; i=$((i + 1))
    done
    if [ "$up" != 1 ]; then echo "failed: the board did not answer on 127.0.0.1:$PORT within ${WAIT}s; removing the container"; rc=1
    elif ! l="$(listeners)"; then echo "failed: ss failed, so the board's address cannot be checked; removing the container"; rc=1
    elif [ -n "$(printf '%s\n' "$l" | grep -v '^127\.0\.0\.1:')" ]; then echo "failed: the board listens beyond 127.0.0.1 ($l); removing the container"; rc=1
    elif ! tailscale serve --bg --https="$HTTPS" "http://127.0.0.1:$PORT" >/dev/null; then echo "failed: tailscale serve did not add port $HTTPS; removing the container"; rc=1
    fi
    if [ "$rc" = 1 ]; then docker logs --tail 20 flow-board 2>&1; docker rm -f flow-board >/dev/null || echo "failed: could not remove container flow-board"
    else echo "board: https://$NAME:$HTTPS/api/board"
    fi
  fi ;;
remove)
  if ours; then
    if docker rm -f flow-board >/dev/null; then echo "removed container flow-board (data kept in $DIR)"
    else echo "failed: could not remove container flow-board"; rc=1; fi
  elif docker container inspect flow-board >/dev/null 2>&1; then echo "container flow-board is not ours; left"
  fi
  if ! sj="$(serve_json)"; then echo "failed: tailscale serve status --json failed or is not JSON; serve entry not checked"; rc=1
  else
    px="$(serve_proxy "$sj")"
    if [ "$px" = "http://127.0.0.1:$PORT" ]; then
      if tailscale serve --https="$HTTPS" off >/dev/null; then echo "removed serve entry $HTTPS"
      else echo "failed: could not remove serve entry $HTTPS"; rc=1; fi
    elif [ -n "$px" ]; then echo "serve entry $HTTPS proxies to $px, not the board; left"
    fi
  fi ;;
esac
show
exit "$rc"
REMOTE
} | ssh -o BatchMode=yes "$target" bash -s
