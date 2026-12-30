#!/data/data/com.termux/files/usr/bin/env bash
set -euo pipefail
# Put background jobs in their own process group so cleanup can stop proot and bun together.
set -m

CONTAINER_NAME="degoog"

proot-distro login "$CONTAINER_NAME" -- \
  bash -lc 'export PATH="$HOME/.bun/bin:$PATH" && cd "$HOME/degoog" && exec bun run start "$@"' _ "$@" \
  </dev/null &
PID=$!

cleanup() {
  trap - EXIT
  kill -- "-$PID" 2>/dev/null || kill "$PID" 2>/dev/null || true
  wait "$PID" 2>/dev/null || true
}

trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

while kill -0 "$PID" 2>/dev/null; do
  if read -r -t 1; then
    break
  else
    rc=$?
    # Exit on EOF/error, keep polling on the 1-second timeout (>128).
    if [ "$rc" -le 128 ]; then
      break
    fi
  fi
done
