#!/usr/bin/env bash
# Module 1.1 debugging lab: "it works on my machine".
# Learners: run this, don't read it first. The diagnosis is in ../../solutions/debugging-lab.md.
#
# It builds two copies of a small repo under ~/adp-debug:
#   teammate/  the teammate's working copy, with the venv they have been using for weeks
#   fresh/     a fresh clone of the same commit, set up exactly as the README says
# No AWS, no GitHub, no cost. Remove it with:  rm -rf ~/adp-debug
set -euo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
ROOT="$HOME/adp-debug"

if [ -e "$ROOT" ]; then
  echo "$ROOT already exists. Remove it first:  rm -rf $ROOT" >&2; exit 1
fi
mkdir -p "$ROOT"

# --- the teammate's copy: a git repo with one commit ----------------------------------------
cp -r "$HERE/repo" "$ROOT/teammate"
cd "$ROOT/teammate"
printf '%s\n' '.venv/' '__pycache__/' '.pytest_cache/' '.env' > .gitignore
git init -q -b main
git add .
git -c user.name="Teammate" -c user.email="teammate@example.com" commit -q -m "Load settings from .env"

# The teammate's venv: the pinned requirements, plus one package they once installed by hand
python3 -m venv .venv
.venv/bin/pip install -q -r requirements-dev.txt
.venv/bin/pip install -q python-dotenv==1.2.4

echo "== teammate's copy: tests ==" >&2
.venv/bin/python -m pytest -q 2>&1 | tail -1 >&2

# --- a fresh clone, set up by the README's instructions ------------------------------------------
git clone -q "$ROOT/teammate" "$ROOT/fresh"
cd "$ROOT/fresh"
python3 -m venv .venv
.venv/bin/pip install -q -r requirements-dev.txt

echo >&2
echo "Ready. The teammate says: \"all tests pass for me\". Now try the fresh clone:" >&2
echo "  cd ~/adp-debug/fresh && source .venv/bin/activate && python -m pytest -q" >&2
