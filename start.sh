#!/usr/bin/env bash
# Start sitrep in the background. Log: data/server.log, PID: data/server.pid
# Usage: ./start.sh [--lan] [--auto-port]
#   --lan        bind to 0.0.0.0 instead of localhost, so other machines on the
#                network (e.g. a lab server) can reach it.
#   --auto-port  if the port is already taken, move to the next free one
#                instead of stopping. SITREP_AUTO_PORT=1 does the same.
set -euo pipefail
cd "$(dirname "$0")"
PORT="${SITREP_PORT:-8765}"

HOST="127.0.0.1"
AUTO_PORT="${SITREP_AUTO_PORT:-}"
case "$AUTO_PORT" in ''|0|off|no) AUTO_PORT="" ;; *) AUTO_PORT=1 ;; esac
for arg in "$@"; do
  case "$arg" in
    --lan) HOST="0.0.0.0" ;;
    --auto-port) AUTO_PORT=1 ;;
    *) echo "Unknown option: $arg" >&2; exit 1 ;;
  esac
done

if [ -f data/server.pid ] && kill -0 "$(cat data/server.pid)" 2>/dev/null; then
  echo "Already running (pid $(cat data/server.pid)) at http://localhost:$PORT"
  exit 0
fi

# True if something on the host is already using TCP port $1.
port_in_use() {
  if command -v lsof >/dev/null 2>&1; then
    lsof -nP -iTCP:"$1" -sTCP:LISTEN >/dev/null 2>&1 && return 0
  fi
  (exec 3<>"/dev/tcp/127.0.0.1/$1") 2>/dev/null
}

while port_in_use "$PORT"; do
  if [ -n "$AUTO_PORT" ]; then
    new=$((PORT + 1))
    [ "$new" -gt 65535 ] && { echo "No free port found above $PORT." >&2; exit 1; }
    echo "Port $PORT is in use, trying $new instead"
    PORT="$new"
  else
    echo "Port $PORT is already in use. Set SITREP_PORT to another, or run with --auto-port" >&2
    exit 1
  fi
done

if [ ! -x .venv/bin/uvicorn ]; then
  echo "Setting up venv..."
  python3 -m venv .venv
  .venv/bin/pip install -q -r backend/requirements.txt
fi

mkdir -p data
cd backend
nohup ../.venv/bin/uvicorn main:app --host "$HOST" --port "$PORT" > ../data/server.log 2>&1 &
echo $! > ../data/server.pid
cd ..

for _ in $(seq 1 20); do
  if curl -s -o /dev/null "http://localhost:$PORT/"; then
    echo
    echo "Services:"
    printf '  %-6s %-5s %s\n' "$PORT" "up" "sitrep web UI (pid $(cat data/server.pid))"
    echo
    if [ "$HOST" = "0.0.0.0" ]; then
      lan_ip=$(ipconfig getifaddr en0 2>/dev/null || ipconfig getifaddr en1 2>/dev/null || hostname -I 2>/dev/null | awk '{print $1}')
      echo "Sitrep running at http://localhost:$PORT and http://${lan_ip:-<this-machine-ip>}:$PORT"
    else
      echo "Sitrep running at http://localhost:$PORT"
    fi
    exit 0
  fi
  sleep 0.5
done
echo "Started but not answering yet, check data/server.log"
