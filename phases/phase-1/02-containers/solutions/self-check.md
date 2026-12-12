# Self-check answers · 1.2 Containers: Dockerfile and Compose

> Not linked from the module.

**1. Image vs container.** An **image** is the packaged app: the files (base OS, Python, packages, your code) plus settings like the user and the start command. It doesn't run. A **container** is a running instance of an image, with its own isolated filesystem and network; many containers can run from one image. `docker build` makes an image from a Dockerfile; `docker run` (or `docker compose up`) makes and starts a container from an image.

**2. Copy order.** Docker reuses cached layers until the first instruction whose inputs changed. `app/requirements.txt` changes rarely, so copying it alone and installing first means the slow `pip install` layer is reused for every code-only change; only the final `COPY app ./app` reruns, in a second. Swapped (copy all of `app`, then install), any change to any file in `app` invalidates the copy layer and therefore the `pip install` after it: every build reinstalls every package.

**3. The exact tag.** `python:3.12` moves to each new 3.12 patch release and `python:latest` to each new Python version, so the same Dockerfile would build a different image next month (and `:latest` is banned in this course). `3.12.16-slim` fixes the Python version and variant. The publisher can still rebuild that same tag with operating-system security fixes; the **digest** (`python@sha256:…`) identifies one exact build, so recording it (or writing `FROM python:3.12.16-slim@sha256:…`) tells you precisely which bytes you built on.

**4. Not root.** `docker run --rm orders-api:local id -u` prints `10001` (root would be `0`). It matters because the app's process has only an ordinary user's rights inside the container: if someone exploits a bug in the app, they can't install software, change system files or read other users' files there, which limits the damage.

**5. `0.0.0.0` inside.** `127.0.0.1` means "only connections from this same machine"; inside a container the "machine" is the container itself. Requests you send to the published port arrive at the container's own network interface, not its loopback, so an app on `127.0.0.1` never sees them (drill fault 1: connection reset). `0.0.0.0` means "every interface of the container". It's still safe, because nothing reaches the container except through the ports you publish with `-p`.

**6. `-p 8080:8000`.** Left is your computer (8080), right is the container (8000). You'd `curl http://127.0.0.1:8080/health`.

**7. `.dockerignore` with a narrow `COPY`.** Three reasons: the whole build context (including `.venv`, `.git`, `.env`) is still *sent* to the builder on every build, which is slow; a later change to the Dockerfile (a `COPY . .`) would silently bake secrets and history into the image; and the build cache considers what's copied, so junk like `__pycache__` can cause needless rebuilds. Ignoring them means they can't get in by accident.

**8. `curl: not found` in a healthcheck.** The healthcheck runs inside the container, which only has what's in the image, and the slim Python image has no `curl`; your terminal runs on your computer, which has it. Fixes: (a) use a program the image has, such as Python's `urllib` (the reference `compose.yaml`); (b) install `curl` in the image in the Dockerfile (works, but a bigger image and one more thing to patch).
