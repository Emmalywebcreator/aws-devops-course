#!/usr/bin/env bash
# Module 1.6 debugging lab: "the image says it's version local".
# Learners: run this, don't read it first. The diagnosis is in ../../solutions/debugging-lab.md.
#
# It copies your aws-devops-platform repo (without .venv and .git) to ~/adp-debug-version, swaps in a teammate's
# Dockerfile, and builds an image exactly the way CI's publish job does (with --build-arg APP_VERSION=…).
# Local only: no AWS, no GitHub, no cost. Remove it with the module's section 7 teardown.
set -euo pipefail

SRC="$HOME/aws-devops-platform"
DST="$HOME/adp-debug-version"

[ -f "$SRC/Dockerfile" ] || { echo "No $SRC/Dockerfile." >&2; exit 1; }
[ -e "$DST" ] && { echo "$DST already exists. Remove it first (see the module)." >&2; exit 1; }

mkdir -p "$DST"
tar -C "$SRC" --exclude=.venv --exclude=.git --exclude=__pycache__ --exclude=.pytest_cache --exclude=.terraform -cf - . | tar -C "$DST" -xf -

# The teammate's version of the Dockerfile: it declares the build argument... and that's all.
python3 - "$DST/Dockerfile" <<'PY'
import sys
p = sys.argv[1]
lines = open(p).read().splitlines()
# drop whatever ARG/ENV lines set APP_VERSION (and the course's comment), however they were written
keep = [l for l in lines if not l.strip().startswith(("ARG APP_VERSION", "ENV APP_VERSION", "# The version this image reports"))]
out = []
for l in keep:
    if l.strip().startswith("EXPOSE") and not any(x.startswith("ARG APP_VERSION") for x in out):
        out += ["ARG APP_VERSION=local", ""]
    out.append(l)
open(p, "w").write("\n".join(out) + "\n")
PY
cd "$DST"
docker build -q --build-arg APP_VERSION=sha-0123456789ab -t orders-api:debug-version . >/dev/null
echo "Built orders-api:debug-version with --build-arg APP_VERSION=sha-0123456789ab (as CI does). Now run it:" >&2
echo "  docker run -d --rm --name debug-version -p 8000:8000 orders-api:debug-version && sleep 3 && curl -s http://127.0.0.1:8000/version; docker stop debug-version" >&2
