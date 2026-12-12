# Solution · 1.2 debugging lab: "the app works, but Compose says unhealthy"

> Not linked from the module. Try it first.

## The cause

The teammate's healthcheck runs `curl -fsS http://localhost:8000/health || exit 1`. A healthcheck runs **inside the container**, and the `python:3.12.16-slim` image has no `curl`. Every check fails with "command not found", so after three failures in a row Docker marks the container unhealthy, even though the app itself answers perfectly. `curl` works from your terminal because *your* computer has it.

## Diagnosis path

**1. What does the healthcheck get back?**

```bash
docker inspect --format '{{json .State.Health}}' adp-debug-health-api-1 | python3 -m json.tool
```

```text
"Status": "unhealthy",
"FailingStreak": 4,
"Log": [
    { …, "ExitCode": 1, "Output": "/bin/sh: 1: curl: not found\n" },
    …
```

The app was never even asked: the check's own command doesn't exist.

**2. Prove it: is `curl` in the image?**

```bash
docker compose exec api sh -c 'command -v curl || echo "no curl here"'     # no curl here
docker compose exec api python --version                                   # Python 3.12.16: Python IS here
```

`docker compose exec <service> <command>` runs a command inside the running container: the same place the healthcheck runs.

## The fix

Use a program the image does have. Python is there, so let Python fetch `/health` (this is what the reference `compose.yaml` does):

```yaml
    healthcheck:
      test: ["CMD", "python", "-c", "import urllib.request; urllib.request.urlopen('http://127.0.0.1:8000/health', timeout=3)"]
      interval: 10s
      timeout: 5s
      retries: 3
      start_period: 10s
```

`urlopen` raises an error (so Python exits with a non-zero code) if the connection fails, times out, or `/health` returns an error status; otherwise Python exits with 0. Then `docker compose up -d` recreates the container, and after the start period it shows `(healthy)`.

**The other fix, and why it's second best:** install curl in the image (`RUN apt-get update && apt-get install -y --no-install-recommends curl && rm -rf /var/lib/apt/lists/*` in the Dockerfile). It works, but it makes the image bigger and adds one more program to keep patched, just to run a check. The task said not to change the Dockerfile, so the Python check is the answer here.

**Not a fix:** removing the healthcheck. The container would stop being "unhealthy" only because nothing checks it any more.

## Model explanation

The healthcheck called `curl`, which isn't in the slim Python image, and healthchecks run inside the container, so every check failed with `curl: not found` (shown by `docker inspect … .State.Health`); replacing it with a Python `urllib` request to `/health` made the container healthy.
