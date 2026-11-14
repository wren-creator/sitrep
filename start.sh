#!/usr/bin/env bash
# Start sitrep in the background. Log: data/server.log, PID: data/server.pid
# Usage: ./start.sh [--lan]
#   --lan  bind to 0.0.0.0 instead of localhost, so other machines on the
#          network (e.g. a lab server) can reach it.
set -euo pipefail
cd "$(dirname "$0")"
PORT="${SITREP_PORT:-8765}"

HOST="127.0.0.1"
for arg in "$@"; do
  case "$arg" in
    --lan) HOST="0.0.0.0" ;;
    *) echo "Unknown option: $arg" >&2; exit 1 ;;
  esac
done

if [ -f data/server.pid ] && kill -0 "$(cat data/server.pid)" 2>/dev/null; then
  echo "Already running (pid $(cat data/server.pid)) at http://localhost:$PORT"
  exit 0
fi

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
    if [ "$HOST" = "0.0.0.0" ]; then
      lan_ip=$(ipconfig getifaddr en0 2>/dev/null || ipconfig getifaddr en1 2>/dev/null || hostname -I 2>/dev/null | awk '{print $1}')
      echo "Sitrep running at http://localhost:$PORT and http://${lan_ip:-<this-machine-ip>}:$PORT (pid $(cat data/server.pid))"
    else
      echo "Sitrep running at http://localhost:$PORT (pid $(cat data/server.pid))"
    fi
    exit 0
  fi
  sleep 0.5
done
echo "Started but not answering yet, check data/server.log"
