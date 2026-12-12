---
phase: "phase-1"
moduleId: "1.2"
title: "Containers: Dockerfile and Compose"
goal: "Package orders-api as a small, non-root container image and run it healthy with Docker Compose."
timeEstimate: "5-6.5h"
costEstimate: "$0"
costAssumptions: "none"
lastVerified: null
prerequisites: ["1.1"]
hasDebuggingLab: true
hasTeardown: true
toolsPinned:
  "docker.io": "29.1.3-0ubuntu3~24.04.2"
  "docker-compose-v2": "2.40.3+ds1-0ubuntu1~24.04.1"
  "docker-buildx": "0.30.1-0ubuntu1~24.04.1"
  "docker-desktop-macos": "4.99.0"
  "python-image": "3.12.16-slim"
  "busybox-image": "1.37.0"
---

# Phase 1 · Module 1.2 — Containers: Dockerfile and Compose

## 1. Goal

Package orders-api as a small, non-root container image and run it healthy with Docker Compose.

## 2. Prerequisites

- **Modules:** [1.1 The app: build and test locally](../01-app-local/module.md): the `aws-devops-platform` repo with `orders-api`, its tests and its two requirements files. Also used directly:
  - [0.1 Linux & the shell](../../phase-0/01-linux-shell/module.md): Docker installed (Engine 29.1.3 on Linux/WSL 2, Docker Desktop 4.99.0 on macOS), your user in the `docker` group, `docker run` and images.
  - [0.2 Networking fundamentals](../../phase-0/02-networking/module.md): ports, `127.0.0.1` vs every interface, curl's error codes.
- **Tools installed:** Docker (0.1). Lab 1 adds Compose and buildx on Linux/WSL 2.
- **Access:** your GitHub account (to push and open a pull request). No AWS in this module.
- Update the course clone for the lab files: `git -C ~/aws-devops-course pull`.

## 3. Time estimate

**5–6.5 hours**, including the first image download (about 180 MB).

| Lab | Time |
|---|---|
| 1 — Compose and buildx | 0.5 h |
| 2 — A Dockerfile for orders-api | 1–1.5 h |
| 3 — `.dockerignore`: what goes into a build | 0.5–1 h |
| 4 — Compose, with a healthcheck | 1 h |
| 5 — Network drill: three broken containers | 1 h |
| Debugging lab | 0.5–1 h |
| Reading the concepts | 0.5 h |

## 4. Cost estimate

**USD 0.** Everything runs on your own computer.

| Resource | Billed while idle? | Unit price (assumption) | Expected use | Cost |
|---|---|---|---|---|
| Docker Engine (Linux/WSL 2) / Docker Desktop (macOS) | no | free; Docker Desktop is free for personal use, education, non-commercial open source and small businesses (fewer than 250 employees **and** under USD 10 million annual revenue; terms as checked 2026-11-17 in 0.1: https://docs.docker.com/subscription-billing/desktop-license/) | all labs | USD 0 |
| Images pulled from Docker Hub (`python:3.12.16-slim`, `busybox:1.37.0`) | no | free, within Docker Hub's pull limits (lower without `docker login`; a shared office or campus address can hit them sooner): https://docs.docker.com/docker-hub/usage/pulls/ | 2 images, pulled once | USD 0 |
| GitHub private repo (pull request) | no | free personal plan (checked 2026-11-18: https://github.com/pricing) | one PR | USD 0 |

- **Pricing assumptions:** Region: none (no AWS resources); Docker licence and GitHub plan as above.
- **Disk:** the kept images use about 200 MB in total. `orders-api:local` (about 200 MB) is built on top of `python:3.12.16-slim` (about 180 MB), and the two share those layers on disk; `busybox:1.37.0` adds about 4 MB.
- **Total if you follow the teardown steps:** USD 0.
- **If you skip teardown: USD 0/day.** (Teardown stops local containers and removes practice images.)

## 5. Concepts

> Each concept is short and used straight away in a lab.

### Why containers, when 1.1 already pinned everything

- **Problem it solves:** 1.1 made the Python *packages* reproducible. But a fresh clone still depends on the machine: which Python version is installed (your 3.12.3, someone else's 3.11), which operating-system libraries are there, and how the app is started. "Works on my machine" is still possible, one level down.
- **How it works:** a container **image** packs the app *together with* its exact Python and the operating-system files it needs. A **container** is that image running: an isolated process with its own filesystem and network (you ran one in 0.1). The same image runs the same way on your laptop, a colleague's laptop or a server. The recipe for an image is a text file called a **Dockerfile**, kept in the repo next to the code.
- **The command that shows it:** `docker run --rm orders-api:local python --version` prints the image's Python (3.12.16), whatever your own computer has.
- **Applied in:** all labs.
- **Source:** https://docs.docker.com/learn/content/what-is-a-container/

### A Dockerfile, its layers and the build cache

- **Problem it solves:** building an image from scratch every time (download Python, install every package) takes minutes. You change one line of code and wait for all of it again.
- **How it works:** each instruction in a Dockerfile (`FROM`, `COPY`, `RUN` …) produces a **layer**: a snapshot of the files it changed. Docker keeps layers in a **cache**. On the next build it reuses each layer whose instruction and inputs haven't changed. At the first one that changed, it stops reusing: that layer and every one after it is rebuilt. So **order matters**: things that rarely change go first, things that change often go last. Worked example, the order this module uses:

  ```text
  FROM python:3.12.16-slim              ← changes almost never
  RUN useradd … appuser                 ← almost never
  COPY app/requirements.txt …           ← when you change a dependency
  RUN pip install -r app/requirements.txt   ← the slow step: reused from cache unless requirements.txt changed
  COPY app ./app                        ← every code change: rebuilt, but it takes a second
  ```

  Swap the last two `COPY` steps around (copy all the code, then install) and *every* code change re-runs `pip install`.
- **The command that shows it:** build twice after changing only `app/main.py`: the `pip install` step says `CACHED`.
- **Applied in:** Lab 2.
- **Sources:** https://docs.docker.com/reference/dockerfile/ · https://docs.docker.com/build/cache/

### Base image, pinned; and why not root

- **Problem it solves:** the base image is most of what's in your image, so "which one, exactly?" matters as much as pinning packages. And by default a container's process runs as **root**: if someone breaks into the app, they have every permission inside the container.
- **How it works:**
  - **`python:3.12.16-slim`** is the official Python image: Debian Linux plus Python 3.12.16, and little else (*slim*). Tags like `python:3.12` or `:latest` move to new versions without warning (the course rule since 0.1: never `:latest`).
  - Even an exact tag gets rebuilt now and then with security fixes. The **digest** (`sha256:…`) is a fingerprint of one exact build. Record it, and you can always say exactly what you built on. Lab 2 shows you yours.
  - `useradd` creates an ordinary user, and **`USER appuser`** makes everything after it, including the running app, use that user. The app only needs to read its own files and listen on port 8000, which an ordinary user can do (ports above 1023 need no special rights, 0.1).
- **The command that shows it:** `docker run --rm orders-api:local id` prints `uid=10001(appuser)`, not `uid=0(root)`.
- **Applied in:** Lab 2.
- **Sources:** https://hub.docker.com/_/python · https://docs.docker.com/reference/dockerfile/#user

### Ports: `0.0.0.0` inside, `-p` outside

- **Problem it solves:** the container has its own network (0.2 showed this with `docker network`). An app that's happy on your laptop can be unreachable inside a container, and the error looks like a network fault.
- **How it works:** two settings must line up:
  - **inside**, the app must listen on **`0.0.0.0`** (every interface of the container), not `127.0.0.1`. In 1.1 `127.0.0.1` was the safe default because it meant "only this computer". Inside a container it means "only this container", so traffic coming in from your computer never reaches the app.
  - **outside**, `-p 8000:8000` (**publishing** a port) means "connect port 8000 on my computer to port 8000 in the container". The number on the **left** is your computer's, the **right** is the container's.
- **The command that shows it:** `docker ps` shows `0.0.0.0:8000->8000/tcp` in the PORTS column.
- **Applied in:** Labs 2 and 5.
- **Source:** https://docs.docker.com/engine/network/port-publishing/

### The build context and `.dockerignore`

- **Problem it solves:** `docker build .` first sends the folder `.` to the **builder**, the part of Docker that runs your Dockerfile. That folder is the **build context**. Your repo folder also holds `.venv` (tens of MB), `.git` (your whole history) and maybe `.env` (local secrets, 0.3). A careless `COPY . .` then puts all of it in the image, and anyone who has the image can read it.
- **How it works:** a **`.dockerignore`** file lists what never to send, in a style like `.gitignore`. Only what's needed reaches the build at all, so nothing else can be copied in by mistake, and builds start faster. One difference from `.gitignore`: a plain name like `__pycache__` only matches at the top of the folder; `**/__pycache__` matches it at any depth (such as `app/__pycache__`).
- **Applied in:** Lab 3.
- **Source:** https://docs.docker.com/build/concepts/context/#dockerignore-files

### Compose and healthchecks

- **Problem it solves:** `docker run --rm -p 8000:8000 -e APP_VERSION=… orders-api:local` is long and easy to get wrong, and it lives only in your shell history. And "the container is running" doesn't mean "the app answers": the process can be up and stuck.
- **How it works:**
  - **Compose** reads a file, `compose.yaml`, that describes how to run your containers (image, ports, environment variables). Each container you want run, with its settings, is a **service**; you choose its name (this module calls it `api`). `docker compose up` starts them, `docker compose down` removes them. The file goes in Git like any other code.
  - The file is written in **YAML**, a format where **indentation** (spaces, never tabs) shows what belongs to what. Worked example: `ports:` indented two spaces further than `api:` belongs to `api`; moved to the left edge, it becomes a separate top-level setting and Compose rejects the file.
  - A **healthcheck** is a command Docker runs *inside* the container every few seconds. Exit code 0 means healthy; anything else counts as a failure, and after a few failures in a row the container is marked **unhealthy**. Because it runs inside the container, it can only use programs that exist **in the image**. The slim image has Python but no `curl`, so this module's check asks Python to fetch `/health`.
- **The command that shows it:** `docker compose ps` shows `(healthy)` or `(unhealthy)` in the STATUS column; `docker inspect --format '{{json .State.Health}}' <container>` shows each check's output. (`--format` picks fields out of Docker's long description of the container; the `{{ }}` marks which field.)
- **Applied in:** Lab 4 and the debugging lab.
- **Sources:** https://docs.docker.com/compose/ · Compose healthcheck settings: https://docs.docker.com/reference/compose-file/workload-spec/ · how retries and the start period count: https://docs.docker.com/reference/dockerfile/ (`HEALTHCHECK`)

## 6. Labs

> **Region:** none. Nothing in this module touches AWS.
>
> **Where:** `~/aws-devops-platform`, the repo from 1.1. Start each lab with `cd ~/aws-devops-platform`.
>
> **Port 8000:** each lab uses your computer's port 8000. If a uvicorn from 1.1 is still running, stop it first (Ctrl+C in its terminal). Check nothing is listening: `ss -ltn 'sport = :8000' | tail -n +2` should print nothing (macOS: `lsof -iTCP:8000 -sTCP:LISTEN`).
>
> **Reference solution:** `~/aws-devops-course/phases/phase-1/02-containers/solutions/aws-devops-platform/` holds the finished `Dockerfile`, `.dockerignore` and `compose.yaml`.

### Lab 1 — Compose and buildx

- **Region:** none.
- **Task:** add the two Docker add-ons this module uses: **Compose** (`docker compose`) and **buildx**, the current image builder. Without buildx, `docker build` falls back to Docker's older builder, which prints a deprecation warning and shows its steps differently from what Lab 2 describes.

**Linux and Windows (inside Ubuntu/WSL 2):** Ubuntu ships both as packages alongside the `docker.io` you installed in 0.1. Pin them the same way:

```bash
sudo apt-get update
sudo apt-get install -y docker-compose-v2=2.40.3+ds1-0ubuntu1~24.04.1 docker-buildx=0.30.1-0ubuntu1~24.04.1
```

If `apt` says an exact version isn't available (Ubuntu replaces builds over time), run `apt-cache policy docker-compose-v2 docker-buildx`, install the versions it lists, and **write them down** in your notes, as in 0.1.

**macOS:** nothing to install. Docker Desktop 4.99.0 (0.1) already includes both.

- **Expected result:** both commands below print a version, and neither says `unknown command`.
- **Verification command:**

```bash
docker compose version          # expect (Linux/WSL 2): a version containing 2.40.3
docker buildx version           # expect (Linux/WSL 2): a version containing 0.30.1
```

- **Teardown command:** none. Both stay for the rest of the course. (To remove them later: `sudo apt-get remove docker-compose-v2 docker-buildx`.)
- **Cost note:** USD 0.

### Lab 2 — A Dockerfile for orders-api

- **Region:** none.
- **Task:** write a Dockerfile, build the image, run it, and prove three things: it answers, it runs as an ordinary user, and a code change rebuilds in seconds.

```bash
cd ~/aws-devops-platform
git switch main && git pull
git switch -c feature/container
```

Create `Dockerfile` (no extension) in the repo root:

```dockerfile
# Dockerfile: orders-api as a container image.
# Base image: the official Python image, exact version, "slim" variant (Debian with only what Python needs).
FROM python:3.12.16-slim

# Don't write .pyc files into the image; print logs immediately instead of buffering them.
ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1

# An ordinary user to run the app as (created early: this layer almost never changes).
RUN useradd --create-home --uid 10001 appuser

WORKDIR /code

# Dependencies first: this layer is rebuilt only when app/requirements.txt changes.
COPY app/requirements.txt app/requirements.txt
RUN pip install --no-cache-dir -r app/requirements.txt

# Then the code, which changes far more often.
COPY app ./app

# From here on, and when the container runs, act as that user, not root.
USER appuser

EXPOSE 8000
# 0.0.0.0: listen on every interface of the container, so traffic from outside it can arrive.
CMD ["uvicorn", "app.main:app", "--host", "0.0.0.0", "--port", "8000"]
```

Reading it, line by line:
- `FROM` picks the base image. `ENV` sets environment variables for everything after it. A `\` at the end of a line continues it on the next.
- `RUN` runs a command while **building** (here: create a user, install packages). `WORKDIR /code` makes `/code` the current folder, creating it if needed.
- `COPY <from your repo> <to the image>` copies files in. Only `app/requirements.txt` first, then the rest of `app`: that's the cache order from the concepts.
- `pip install --no-cache-dir` doesn't keep pip's download cache inside the image (smaller image). It installs only `app/requirements.txt`: the image runs the app, so it doesn't need pytest (1.1).
- `EXPOSE 8000` documents which port the app uses; it doesn't publish anything by itself (`-p` does).
- `CMD` is what runs when the container **starts**. Writing it as a list (each word in quotes) is called the **exec form**: Docker starts uvicorn directly, with no shell in between, so when you `docker stop` the container the stop signal reaches uvicorn and it shuts down cleanly. Source: https://docs.docker.com/reference/dockerfile/ (shell and exec form)

Build it and run it (the first build downloads the base image, about 180 MB, and installs the packages: a few minutes):

```bash
docker build -t orders-api:local .
docker run --rm -d --name orders-try -p 8000:8000 -e APP_VERSION=docker-test orders-api:local
curl -s --retry 15 --retry-all-errors --retry-delay 1 http://127.0.0.1:8000/health; echo    # retries for up to ~15 s while uvicorn starts
curl -s http://127.0.0.1:8000/version; echo
curl -s -X POST http://127.0.0.1:8000/orders -H 'content-type: application/json' -d '{"item":"x"}'; echo
docker logs orders-try
docker stop orders-try
```

`-t orders-api:local` gives the image a name and tag. `--rm` removes the container when it stops; `-d` runs it in the background; `-e` sets an environment variable inside it.

Now look inside the image. Each `docker run --rm orders-api:local <command>` starts a throwaway container that runs `<command>` instead of the `CMD`:

```bash
docker run --rm orders-api:local id                      # which user?
docker run --rm orders-api:local python --version        # which Python?
docker run --rm orders-api:local ls -A /code /code/app   # which files?
docker images orders-api:local                           # how big?
docker image inspect python:3.12.16-slim --format '{{index .RepoDigests 0}}'   # the exact build of the base image you got
```

Write the digest (`python@sha256:…`) in your notes: it says exactly which build of the base image this image was made from.

**The cache, in action.** Add a comment line to the end of `app/main.py` (`echo "# cache test" >> app/main.py`), build again with `--progress=plain` (which prints every step), then undo the change:

```bash
docker build --progress=plain -t orders-api:local . 2>&1 | grep -E 'pip install|COPY app|CACHED'
git checkout -- app/main.py
```

With buildx, each step has a number like `#8`; a reused step prints its own line `#8 CACHED`, so match the number to the step. If the grep prints nothing, run the build again without `| grep …` and read the whole output.

- **Expected result:**
  - the three `curl` lines print `{"status":"ok"}`, `{"version":"docker-test"}` and `{"item":"x","quantity":1,"id":1}`; `docker logs` shows `Uvicorn running on http://0.0.0.0:8000`;
  - `id` prints `uid=10001(appuser) gid=10001(appuser) groups=10001(appuser)`; `python --version` prints `Python 3.12.16`; `ls` shows only `app` in `/code`, and `__init__.py`, `main.py`, `requirements.txt` in `/code/app` (plus a `__pycache__` folder if 1.1's test runs left one in `app/`: Lab 3 keeps it out);
  - the image is about 200 MB (the exact figure depends on your Docker's storage settings);
  - in the second build, the `pip install` step is marked `CACHED` and `COPY app` is not: only the code layer was rebuilt, in seconds.
- **Verification command:**

```bash
docker run --rm orders-api:local id -u                   # expect: 10001  (not 0, which is root)
docker run --rm orders-api:local python --version        # expect: Python 3.12.16
docker image inspect orders-api:local --format '{{.Config.User}} {{json .Config.Cmd}}'
# expect: appuser ["uvicorn","app.main:app","--host","0.0.0.0","--port","8000"]
```

- **Teardown command:** the container removed itself (`--rm`). Confirm: `docker ps -a --filter name=orders-try -q` (expect: no output). The image stays: the next labs use it.
- **Cost note:** USD 0.

### Lab 3 — `.dockerignore`: what goes into a build

- **Region:** none.
- **Task:** see what your build context contains, then cut it down to what the image needs.

**First, look.** This builds a throwaway image whose only job is to copy the *whole* context in and list it. `-f -` means "read the Dockerfile from the input" (here, the `printf`), so you don't have to create a file:

```bash
cd ~/aws-devops-platform
echo 'API_KEY=not-a-real-secret' > .env        # a stand-in for a local secrets file (Git ignores it: 1.1)
printf 'FROM busybox:1.37.0\nCOPY . /ctx\nCMD ["sh","-c","cd /ctx && ls -A && du -sh ."]\n' \
  | docker build -q -t ctx-peek -f - . >/dev/null && docker run --rm ctx-peek
```

`busybox` is a tiny image with basic shell tools, used here only to list files. In the `printf`, `\n` starts a new line, so it prints a three-line Dockerfile; `-q` and `>/dev/null` only hide the build's own output (a warning may still appear).

Everything listed went to the builder, including `.env`, `.git` and `.venv`. A Dockerfile that said `COPY . .` would have copied all of it into the image.

**Now cut it down.** Create `.dockerignore` in the repo root:

```text
.git
.gitignore
.dockerignore
.venv
**/__pycache__
**/.pytest_cache
.env
tests
requirements-dev.txt
README.md
Dockerfile
compose.yaml
```

(`compose.yaml` doesn't exist yet; Lab 4 creates it, and it's listed now so you don't have to come back.) Then look again, rebuild the real image, and clean up:

```bash
printf 'FROM busybox:1.37.0\nCOPY . /ctx\nCMD ["sh","-c","cd /ctx && ls -A && du -sh ."]\n' \
  | docker build -q -t ctx-peek -f - . >/dev/null && docker run --rm ctx-peek
docker build -t orders-api:local .
docker rmi ctx-peek
rm .env
```

- **Expected result:** the first listing shows, one name per line, `.env`, `.git`, `.gitignore`, `.pytest_cache`, `.venv`, `Dockerfile`, `README.md`, `app`, `requirements-dev.txt`, `tests`, then a size of tens of MB (about 50 MB, mostly `.venv`). The second shows only `app` and a few tens of KB. The real image builds as before.
- **Verification command:**

```bash
docker run --rm orders-api:local ls -A /code /code/app   # expect: app, then only __init__.py  main.py  requirements.txt (no __pycache__)
git check-ignore -q .env && echo "Git ignores .env"   # expect: Git ignores .env
grep -cx '.env' .dockerignore                      # expect: 1
```

- **Teardown command:** done above (`docker rmi ctx-peek`, `rm .env`). Confirm: `docker images ctx-peek -q` (expect: no output) and `[ ! -e .env ] && echo removed` (expect: `removed`).
- **Cost note:** USD 0.

### Lab 4 — Compose, with a healthcheck

- **Region:** none.
- **Task:** describe how to run the container in `compose.yaml`, start it with one command, and watch Docker decide it's healthy. Then commit and merge through a pull request.

Create `compose.yaml` in the repo root:

```yaml
# compose.yaml: run orders-api in a container with one command.
#   docker compose up --build -d     build the image and start it in the background
#   docker compose ps                is it running, and is it healthy?
#   docker compose logs -f api       follow its output (Ctrl+C stops following, not the app)
#   docker compose down              stop it and remove the container and its network
services:
  api:
    build: .
    image: orders-api:local
    ports:
      - "8000:8000"          # your computer's port 8000 -> the container's port 8000
    environment:
      APP_VERSION: compose
    healthcheck:
      # The slim image has no curl, so ask Python to fetch /health; any error means "unhealthy".
      test: ["CMD", "python", "-c", "import urllib.request; urllib.request.urlopen('http://127.0.0.1:8000/health', timeout=3)"]
      interval: 10s
      timeout: 5s
      retries: 3
      start_period: 10s
```

Reading it: under `services:`, `api` is the one service (indentation shows what belongs to it, as in the concepts). `build: .` means "build from the Dockerfile here"; `image:` names the result. `ports` and `environment` are the `-p` and `-e` from Lab 2. The `healthcheck` runs its `test` every `interval`; `["CMD", …]` is the exec form again (run this program directly, no shell); `retries: 3` failures in a row mean unhealthy; failures during the first `start_period` don't count, which gives the app time to start.

```bash
docker compose config -q && echo "compose.yaml is valid"
docker compose up --build -d --wait       # --wait: return only once the service is healthy (or fail if it never gets there)
docker compose ps
curl -s http://127.0.0.1:8000/version; echo
docker compose logs api | tail -3
docker compose down
```

`docker compose config` checks the file without starting anything. Compose names the container after the folder and the service: `aws-devops-platform-api-1`.

**Commit and merge** (the same pull-request flow as 1.1 Lab 5; GitHub UI as of 2026-11-18):

```bash
git add Dockerfile .dockerignore compose.yaml
git commit -m "Container image and Compose file for orders-api"
git push -u origin feature/container
```

On GitHub: **Compare & pull request** → **Create pull request** → read **Files changed** → **Merge pull request** → **Confirm merge** → **Delete branch**. Then:

```bash
git switch main && git pull
git branch -d feature/container && git fetch --prune
```

- **Expected result:** `compose.yaml is valid`. `up --wait` returns after a few seconds, and `docker compose ps` shows `aws-devops-platform-api-1` with STATUS `Up … (healthy)`. `/version` prints `{"version":"compose"}`. The logs end with uvicorn's `Application startup complete` / `Uvicorn running on http://0.0.0.0:8000` lines (and one `GET /version` line). `down` removes the container and the network `aws-devops-platform_default`.
- **Verification command:** while it's up (run `docker compose up -d --wait` again if you already ran `down`):

```bash
docker inspect --format '{{.State.Health.Status}}' aws-devops-platform-api-1     # expect: healthy
docker compose down
git ls-files Dockerfile .dockerignore compose.yaml                              # expect: all three names (on main, after the merge)
```

- **Teardown command:** `docker compose down`, then `docker ps -a --filter name=aws-devops-platform -q` (expect: no output). The branch is gone on both sides: `git branch -a --list '*feature/container'` (expect: no output).
- **Cost note:** USD 0.

### Lab 5 — Network drill: three broken containers

- **Region:** none.
- **Task:** create three common container faults on purpose, see the symptom each one gives, find its cause with the tools you have, and write one line per fault in your notes. Run `docker rm -f drill` between faults.

For each fault: start it, wait about 10 seconds (longer on a slow computer: until `docker logs drill` shows something), then run `curl -sS -m 5 http://127.0.0.1:8000/health` and investigate with `docker ps -a --filter name=drill` and `docker logs drill`.

| # | Fault | Create it |
|---|---|---|
| 1 | The app listens on `127.0.0.1` inside the container | `docker run -d --name drill -p 8000:8000 orders-api:local uvicorn app.main:app --host 127.0.0.1 --port 8000` |
| 2 | Wrong port published | `docker run -d --name drill -p 8000:80 orders-api:local` |
| 3 | The container crashes on start | `docker run -d --name drill -p 8000:8000 orders-api:local uvicorn app.wrong:app --host 0.0.0.0` |

(Anything after the image name replaces the image's `CMD`, as in Lab 2.)

- **Expected result:** your exact error text may differ slightly between Docker versions; the *kind* of error is what matters.

| # | `curl` says | What reveals the cause |
|---|---|---|
| 1 | `curl: (56) Recv failure: Connection reset by peer` (or `(52) Empty reply from server`) | `docker logs drill` shows `Uvicorn running on http://127.0.0.1:8000`: it only accepts connections from inside its own container |
| 2 | the same `(56)` / `(52)` | `docker ps` shows `8000/tcp, 0.0.0.0:8000->80/tcp`: your port 8000 is connected to the container's port **80**, but the app listens on 8000 (the lone `8000/tcp` is the `EXPOSE` hint, unpublished). The published port leads nowhere |
| 3 | `curl: (7) Failed to connect to … port 8000 …: Couldn't connect to server` | `docker ps -a` shows `Exited (3)`; `docker logs drill` shows `Error loading ASGI app. Could not import module "app.wrong".` |

  Faults 1 and 2 look the same from outside: Docker accepts the connection on your computer, but nothing answers behind it. Only looking *inside* (the logs, the port mapping) tells them apart. Fault 3 is a refusal (0.2): nothing is there at all, because the container is no longer running.
- **Verification command:** your notes have three lines, each naming the fault, the `curl` error code, and the command that showed the cause. Then:

```bash
docker rm -f drill
docker ps -a --filter name=drill -q          # expect: no output
```

- **Teardown command:** `docker rm -f drill` (as above).
- **Cost note:** USD 0.

## 7. Debugging lab

- **Region:** none.
- **Scenario:** a teammate wrote their own `compose.yaml`. "The app works, I can curl it," they say, "but Docker keeps calling it unhealthy." Find out why, and fix their file.
- **How to create the broken state:** first make sure nothing publishes port 8000 (`cd ~/aws-devops-platform && docker compose down`), then:

```bash
bash ~/aws-devops-course/phases/phase-1/02-containers/labs/debug-unhealthy/break.sh
```

This copies your repo (without `.venv` and `.git`) to `~/adp-debug-health`, puts the teammate's `compose.yaml` in it, and starts it. Your own repo isn't changed.

- **Symptom you will see:** after about a minute,

```bash
cd ~/adp-debug-health
docker compose ps                         # STATUS: Up … (unhealthy)
curl -s http://127.0.0.1:8000/health      # {"status":"ok"}
```

- **Your task:**
  1. Find out what the healthcheck is doing and what it gets back. `docker inspect --format '{{json .State.Health}}' adp-debug-health-api-1` shows the last few checks, each with its `ExitCode` and `Output`. (Pipe it through `python3 -m json.tool` to make it readable.)
  2. Explain why `curl` works from *your* terminal but not in the healthcheck. (Hint: *where* does a healthcheck run?)
  3. Fix the teammate's `compose.yaml`. Don't change the Dockerfile.
  4. Write one sentence: what was wrong, and which command proved it.

  Apply your fix with `docker compose up -d` (Compose recreates the container when the file changes).
- **Done when:**

```bash
cd ~/adp-debug-health
docker compose up -d --wait                                                   # returns once healthy (errors if it never gets there)
docker inspect --format '{{.State.Health.Status}}' adp-debug-health-api-1     # expect: healthy
```

- **Teardown:** the debug copy uses its own image name, `orders-api:debug`; remove it explicitly (`--rmi local` doesn't remove images with a custom name):

```bash
cd ~/adp-debug-health && docker compose down
docker rmi orders-api:debug
cd ~ && rm -rf ~/adp-debug-health
[ ! -e ~/adp-debug-health ] && echo removed                    # expect: removed
docker images orders-api:debug -q                              # expect: no output
docker ps -a --filter name=adp-debug-health -q                 # expect: no output
```

The diagnosis and model explanation are in `solutions/debugging-lab.md`.

## 8. Self-check

Answers: `solutions/self-check.md`.

1. What's the difference between an image and a container? Which command makes one from the other?
2. Why does the Dockerfile copy `app/requirements.txt` and run `pip install` *before* copying the rest of `app`? What would happen with the order swapped?
3. Why `python:3.12.16-slim` and not `python:3.12` or `python:latest`? What does the digest add?
4. Show with one command that the image doesn't run as root. Why does it matter?
5. Inside the container, why must uvicorn listen on `0.0.0.0` when `127.0.0.1` was the safe choice in 1.1?
6. In `-p 8080:8000`, which number is on your computer and which in the container? Which URL would you `curl`?
7. Your Dockerfile only does `COPY app ./app`. Why bother with `.dockerignore` at all?
8. A healthcheck fails with `curl: not found`, but `curl` works in your terminal. Why, and name two ways to fix it.

## 9. Teardown

Nothing in this module bills. Teardown removes containers and practice images:

```bash
cd ~/aws-devops-platform && docker compose down            # Lab 4's container, if it's still up
[ -d ~/adp-debug-health ] && (cd ~/adp-debug-health && docker compose down)   # the debugging lab's container, BEFORE deleting its folder
docker rm -f drill orders-try 2>/dev/null                  # Lab 5 and Lab 2, if left over
docker rmi ctx-peek orders-api:debug 2>/dev/null           # practice images (Lab 3, debugging lab); "No such image" just means already gone
cd ~ && rm -rf ~/adp-debug-health                          # the debugging lab's copy
grep -qx 'API_KEY=not-a-real-secret' ~/aws-devops-platform/.env 2>/dev/null && rm ~/aws-devops-platform/.env   # Lab 3's stand-in .env, only if it's that one
```

**Confirm nothing is left:**

```bash
docker ps -a --filter name=drill --filter name=orders-try --filter name=aws-devops-platform --filter name=adp-debug-health -q   # expect: no output
docker images ctx-peek -q; docker images orders-api:debug -q     # expect: no output from either
docker network ls -q --filter name=aws-devops-platform_default --filter name=adp-debug-health_default   # expect: no output
[ ! -e ~/adp-debug-health ] && echo removed                       # expect: removed
git -C ~/aws-devops-platform branch -a --list '*feature/container'   # expect: no output
ss -ltn 'sport = :8000' | tail -n +2                              # expect: no output (macOS: lsof -iTCP:8000 -sTCP:LISTEN)
```

**Kept on purpose:** the images `orders-api:local`, `python:3.12.16-slim` and `busybox:1.37.0` (about 200 MB of disk in total, since they share layers; no cost, and rebuilding is faster with them), the `docker-compose-v2` and `docker-buildx` packages, and the committed `Dockerfile`, `.dockerignore` and `compose.yaml`. Each rebuild with the same tag also leaves the previous build behind as an untagged `<none>` image; `docker image prune` removes those (it asks first, and it removes *every* untagged image on your computer, not only this module's). To free all the space later: `docker rmi orders-api:local python:3.12.16-slim busybox:1.37.0`.

## 10. Last verified

- **Date:** NOT YET VERIFIED BY A HUMAN. Drafted 2026-12-12. (`lastVerified: null`; only a human who runs every command may set it.)
- **Verified by:** —
- **Region:** none (no AWS).
- **Versions:** Docker Engine 29.1.3 (`docker.io` 29.1.3-0ubuntu3~24.04.2) · `docker-compose-v2` 2.40.3+ds1-0ubuntu1~24.04.1 · `docker-buildx` 0.30.1-0ubuntu1~24.04.1 (both the `apt` candidates on Ubuntu 24.04 on 2026-12-12) · Docker Desktop 4.99.0 (macOS) · base image `python:3.12.16-slim` (Debian 13.8; digest seen on the author's machine `sha256:5b5fe805d367f8f5a359ded6ab2652b7f9a206453ee6ee789c0045ba6ec15016`, record yours) · `busybox:1.37.0`.
- **Notes (author dry run, not a verification):** on Ubuntu 24.04 (WSL 2) with Docker Engine 29.1.3, using that machine's existing **Compose v5.8.1** and Docker's **legacy builder** (buildx not installed there; the pinned `apt` packages could not be installed during drafting): built the reference image (202 MB, uid 10001, Python 3.12.16, only `app/` in `/code`), ran every `curl` in Lab 2, saw the `pip install` layer reused after a code-only change, ran the Lab 3 context listing with and without `.dockerignore` (50.4 MB with `.env`, `.git`, `.venv` → 16 KB with only `app`), ran Compose to `(healthy)`, all three drill faults (`(56)`, `(56)`, `(7)` + `Exited (3)`), and the debugging lab's `break.sh`, symptom (`/bin/sh: 1: curl: not found`), fix and teardown. Review pass (2026-12-12): a QA and a labs agent re-ran the labs and found that `__pycache__` in `.dockerignore` only matched the top level, so `app/__pycache__` reached the image (fixed: `**/__pycache__`). **Not observed:** BuildKit's exact `--progress=plain` wording for cached steps with buildx 0.30.1 (the legacy builder rejects `--progress`), Compose 2.40.3's output wording and its `--wait` flag (present in Compose v5.8.1), macOS / Docker Desktop, the GitHub pull request, and a run by a human.
