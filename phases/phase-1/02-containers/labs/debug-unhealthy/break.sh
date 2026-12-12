#!/usr/bin/env bash
# Module 1.2 debugging lab: "the app works, but Compose says unhealthy".
# Learners: run this, don't read it first. The diagnosis is in ../../solutions/debugging-lab.md.
#
# It copies your aws-devops-platform repo (without .venv and .git) to ~/adp-debug-health, replaces its compose.yaml
# with a teammate's version, and starts it. Your own repo is not changed. No cloud, no cost.
# Remove it with:  cd ~/adp-debug-health && docker compose down; docker rmi orders-api:debug; cd ~ && rm -rf ~/adp-debug-health
set -euo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
SRC="$HOME/aws-devops-platform"
DST="$HOME/adp-debug-health"

[ -f "$SRC/Dockerfile" ] || { echo "No $SRC/Dockerfile: finish Labs 2-4 first." >&2; exit 1; }
[ -e "$DST" ] && { echo "$DST already exists. Remove it first (see the teardown in the module)." >&2; exit 1; }
if docker ps --format '{{.Ports}}' | grep -q ':8000->'; then
  echo "Something already publishes port 8000. Stop it first (in ~/aws-devops-platform: docker compose down)." >&2; exit 1
fi

mkdir -p "$DST"
tar -C "$SRC" --exclude=.venv --exclude=.git --exclude=__pycache__ --exclude=.pytest_cache -cf - . | tar -C "$DST" -xf -
cp "$HERE/compose.yaml" "$DST/compose.yaml"

cd "$DST"
docker compose up --build -d
echo >&2
echo "Started. Give it a minute, then look:" >&2
echo "  cd ~/adp-debug-health && docker compose ps" >&2
echo "  curl -s http://127.0.0.1:8000/health" >&2
