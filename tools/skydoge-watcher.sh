#!/bin/sh
# Restart skydoged if it stops or stops making block progress.
# Same timing used on the Raspberry Pi wallet: check every 30 seconds,
# add the seed nodes after 6 stalls, restart after 12 stalls.
set -eu

INTERVAL=30
MAX_STALL=12
PEER_THRESHOLD=6
RPC_PORT=9325
SEEDS="treenode.net:12345 skydoge.org:12345"
DAEMON=${SKYDOGED:-skydoged}
CLI=${SKYDOGE_CLI:-skydoge-cli}
COOKIE=${SKYDOGE_COOKIE:-"$HOME/.skydoge/.cookie"}

last_blocks=-1
stall_count=0

rpc() {
  if [ ! -f "$COOKIE" ]; then
    return 1
  fi
  curl -s --max-time 10 --user "$(cat "$COOKIE")" \
    --data-binary "{\"jsonrpc\":\"1.0\",\"id\":\"1\",\"method\":\"$1\",\"params\":[]}" \
    -H 'content-type: text/plain' \
    "http://127.0.0.1:${RPC_PORT}/"
}

start_daemon() {
  if [ -f "$HOME/.skydoge/reindex-once" ]; then
    "$DAEMON" -daemon -reindex
    rm -f "$HOME/.skydoge/reindex-once"
  else
    "$DAEMON" -daemon
  fi
}

if ! pgrep -x skydoged >/dev/null 2>&1; then
  start_daemon
fi

while true; do
  sleep "$INTERVAL"
  if ! pgrep -x skydoged >/dev/null 2>&1; then
    start_daemon
    stall_count=0
    last_blocks=-1
    continue
  fi
  blocks=$(rpc getblockcount | python3 -c 'import json,sys
try:
    print(json.load(sys.stdin).get("result", -1))
except Exception:
    print(-1)' 2>/dev/null || echo -1)
  if [ "$blocks" = "-1" ]; then
    stall_count=0
    continue
  fi
  if [ "$blocks" = "$last_blocks" ]; then
    stall_count=$((stall_count + 1))
    if [ "$stall_count" -eq "$PEER_THRESHOLD" ]; then
      for seed in $SEEDS; do
        "$CLI" addnode "$seed" add >/dev/null 2>&1 || true
      done
    fi
    if [ "$stall_count" -ge "$MAX_STALL" ]; then
      "$CLI" stop >/dev/null 2>&1 || kill "$(pgrep -x skydoged)" || true
      sleep 5
      start_daemon
      stall_count=0
      last_blocks=-1
    fi
  else
    stall_count=0
    last_blocks=$blocks
  fi
done
