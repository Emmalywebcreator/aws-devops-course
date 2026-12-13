# Solution · 1.6 debugging lab: "the image says it's version local"

> Not linked from the module. Try it first.

## The cause

The teammate's Dockerfile has `ARG APP_VERSION=local` but no `ENV APP_VERSION=${APP_VERSION}`. An `ARG` exists only while the image is **being built**: `--build-arg APP_VERSION=sha-0123456789ab` set it, nothing used it, and it was gone by the time the build finished. At run time the app reads the environment variable `APP_VERSION`, finds nothing, and falls back to its default, `local`.

## Diagnosis path

```bash
docker image inspect orders-api:debug-version --format '{{json .Config.Env}}'
# ["PATH=…","LANG=C.UTF-8","GPG_KEY=…","PYTHON_VERSION=3.12.16",…,"PYTHONDONTWRITEBYTECODE=1","PYTHONUNBUFFERED=1"]
#  no APP_VERSION
docker run --rm orders-api:debug-version sh -c 'echo "[$APP_VERSION]"'      # []
grep -n APP_VERSION ~/adp-debug-version/Dockerfile                          # only the ARG line
```

`Config.Env` lists exactly the environment a container of this image starts with. `APP_VERSION` isn't there, so the build argument never made it into the image.

## The fix

Under the `ARG` line in `~/adp-debug-version/Dockerfile`, add:

```dockerfile
ENV APP_VERSION=${APP_VERSION}
```

`${APP_VERSION}` here is the build argument's value at build time; `ENV` saves it into the image. Rebuild the same way and check:

```bash
cd ~/adp-debug-version
docker build -q --build-arg APP_VERSION=sha-0123456789ab -t orders-api:debug-version . >/dev/null
docker run --rm orders-api:debug-version sh -c 'echo $APP_VERSION'      # sha-0123456789ab
```

A build without `--build-arg` still says `local` (the `ARG`'s default), which is what you want on your own computer.

**Not fixes:**
- `ENV APP_VERSION=sha-0123456789ab` (hard-coding the value): every image would claim the same commit.
- Passing `-e APP_VERSION=…` at `docker run`: it works for that one run, but the image no longer proves its own identity; whoever runs it would have to know (and type) the right value.

## Model explanation

The Dockerfile declared `ARG APP_VERSION` but never copied it into an `ENV`, so the build argument disappeared after the build and the app fell back to `local` (`docker image inspect … .Config.Env` showed no `APP_VERSION`); adding `ENV APP_VERSION=${APP_VERSION}` saved it in the image, and `/version` reported the tag.
