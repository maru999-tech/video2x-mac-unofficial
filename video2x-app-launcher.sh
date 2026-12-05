#!/bin/bash
# Lifecycle helper embedded in Video2X.app.
# It starts the GUI server on demand and stops only a server started by this app.

set -u

RESOURCE_DIR="$(cd "$(dirname "$0")" && pwd)"
APP_DIR="$(cd "$RESOURCE_DIR/../.." && pwd)"
if [ "$(basename "$APP_DIR")" = "Video2X.app" ]; then
  ROOT="$(dirname "$APP_DIR")"
else
  # Convenient when running this source file directly while developing.
  ROOT="$RESOURCE_DIR"
fi
URL="http://127.0.0.1:8765/"
# /tmp is stable across separate `do shell script` calls from the app's run
# and quit handlers. macOS's per-process TMPDIR is not.
STATE_DIR="/tmp/com.video2x.mac.${UID}"
PID_FILE="$STATE_DIR/server.pid"
LOG_FILE="$STATE_DIR/server.log"

is_running() {
  [ -s "$PID_FILE" ] || return 1
  local pid
  pid="$(cat "$PID_FILE" 2>/dev/null)"
  case "$pid" in
    *[!0-9]*|'') return 1 ;;
  esac
  kill -0 "$pid" 2>/dev/null
}

is_listening() {
  /usr/sbin/lsof -nP -iTCP:8765 -sTCP:LISTEN >/dev/null 2>&1
}

open_interface() {
  /usr/bin/open "$URL"
}

start() {
  mkdir -p "$STATE_DIR"

  if is_running; then
    open_interface
    exit 0
  fi
  rm -f "$PID_FILE"

  # A server already running (for example, from Terminal) remains untouched.
  if is_listening; then
    open_interface
    exit 0
  fi

  /usr/bin/nohup /usr/bin/python3 "$ROOT/gui.py" >"$LOG_FILE" 2>&1 &
  local pid=$!
  printf '%s\n' "$pid" > "$PID_FILE"

  # Wait until the local server is reachable before opening the browser.
  local attempt
  for attempt in {1..40}; do
    if is_listening; then
      open_interface
      exit 0
    fi
    if ! kill -0 "$pid" 2>/dev/null; then
      rm -f "$PID_FILE"
      exit 1
    fi
    sleep 0.1
  done

  rm -f "$PID_FILE"
  exit 1
}

stop() {
  if ! is_running; then
    rm -f "$PID_FILE"
    exit 0
  fi

  local pid
  pid="$(cat "$PID_FILE")"
  kill -TERM "$pid" 2>/dev/null || true

  # The standard-library HTTP server normally exits immediately on SIGTERM.
  local attempt
  for attempt in {1..30}; do
    kill -0 "$pid" 2>/dev/null || break
    sleep 0.1
  done
  rm -f "$PID_FILE"
}

case "${1:-}" in
  start) start ;;
  stop) stop ;;
  *) exit 64 ;;
esac
