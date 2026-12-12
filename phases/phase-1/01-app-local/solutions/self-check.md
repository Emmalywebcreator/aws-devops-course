# Self-check answers · 1.1 The app: build and test locally

> Not linked from the module.

**1. `uvicorn app.main:app`.** `uvicorn` is the server; `app.main` is the module to import (the file `app/main.py`, inside the package `app`); `:app` is the variable in that module that holds the FastAPI object. `--host 0.0.0.0` makes uvicorn listen on **every** network interface instead of only `127.0.0.1`, so other machines could connect. It isn't the default because a development server shouldn't be reachable from the network unless you choose that (0.2: `127.0.0.1` is only reachable from the same machine).

**2. `"quantity": "lots"`.** `422` ("Unprocessable Content"; `curl -i` may show the older name "Unprocessable Entity"), with an error naming `quantity` ("Input should be a valid integer…"). `create_order` **never runs**: FastAPI checks the body against `OrderIn` before calling the function, and refuses it when it doesn't match.

**3. About 14 lines.** The others are **transitive dependencies**: packages FastAPI and uvicorn need (starlette, pydantic, pydantic_core, anyio, h11, click …). Pin them too because otherwise each fresh install picks whatever version is newest that day, so two installs of "the same" requirements can differ and break in different ways. `pip freeze` from a clean venv records all of them exactly.

**4. Two files.** `app/requirements.txt` is what the app needs to **run**; wherever the app is installed to run (not to be tested), only that file is needed, and test tools there would be extra size and extra things to keep patched. `requirements-dev.txt` includes it with `-r` and adds the test tools, so a developer gets both with one command.

**5. Shared state.** `ORDERS` is one list for the whole process, and pytest runs all tests in one process. If `test_created_orders_are_listed` runs first, it leaves two orders in the list, and `test_orders_start_empty` then gets `[{…}, {…}]` instead of `[]`. Run alone, nothing came before it, so it passes. The `autouse` fixture empties the list before (and after) every test, so the order no longer matters.

**6. Fresh clone, without touching your venv:**

```bash
rm -rf /tmp/adp-check
git clone -q -c core.sshCommand="ssh -i $HOME/.ssh/adp_github_ed25519 -o IdentitiesOnly=yes" \
  git@github.com:<you>/aws-devops-platform.git /tmp/adp-check
cd /tmp/adp-check && python3 -m venv .venv
.venv/bin/pip install -q -r requirements-dev.txt && .venv/bin/pip check && .venv/bin/python -m pytest -q
cd ~ && rm -rf /tmp/adp-check
```

Using `.venv/bin/pip` and `.venv/bin/python` directly (instead of `source .venv/bin/activate`) means your own project venv isn't involved at all.

**7. Orders gone after a restart.** They're stored in a Python list in the process's memory; when the process stops, the memory is gone. The same design means **two copies** of the app running at once would each have their own separate list, so a client could create an order on one and not see it on the other. (IDs are also only unique per process.) A real service keeps its data in a database outside the process.

**8. Reading `APP_VERSION` per request.** `os.environ.get` inside the function reads the environment each time `/version` is called. If it were read once at import time (`APP_VERSION = os.environ.get(…)` at the top of the file), `monkeypatch.setenv("APP_VERSION", "abc1234")` would change the environment *after* the module had already read it, so the test would still see `local` and fail, unless the test reloaded the module.
