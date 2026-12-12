---
phase: "phase-1"
moduleId: "1.1"
title: "The app: build and test locally"
goal: "Build orders-api with FastAPI, prove it with automated tests, and show that a fresh clone installs and passes from pinned dependencies."
timeEstimate: "5-8h"
costEstimate: "$0"
costAssumptions: "none"
lastVerified: null
prerequisites: ["0.6"]
hasDebuggingLab: true
hasTeardown: true
toolsPinned:
  "python3": "3.12.3"
  "fastapi": "0.168.0"
  "uvicorn": "0.56.0"
  "pytest": "9.2.0"
  "httpx2": "2.18.1"
  "git": "2.43.0"
  "openssh": "9.6p1"
---

# Phase 1 · Module 1.1 — The app: build and test locally

## 1. Goal

Build orders-api with FastAPI, prove it with automated tests, and show that a fresh clone installs and passes from pinned dependencies.

## 2. Prerequisites

- **Modules:** you passed the [Phase 0 exit gate (0.6)](../../phase-0/06-capstone/module.md). This module uses directly:
  - [0.3 Git & GitHub workflows](../../phase-0/03-git-github/module.md): branches, SSH keys for GitHub, pull requests.
  - [0.4 Python for ops](../../phase-0/04-python-ops/module.md): virtual environments, `pip`, pinned versions, reading a traceback.
  - [0.6 Capstone](../../phase-0/06-capstone/module.md): the first, standard-library version of `orders-api` (`/health`, `/version`, port 8000).
- **Tools installed:** Python 3.12.3 with `python3-venv` (0.4), `git` 2.43.0 and OpenSSH (0.3), `curl`.
- **Access:** your GitHub account. No AWS in this module.
- Update the course clone for the lab files: `git -C ~/aws-devops-course pull`.

## 3. Time estimate

**5–8 hours.**

| Lab | Time |
|---|---|
| 1 — The repo, a virtual environment and pinned dependencies | 1–1.5 h |
| 2 — `/health` and `/version`, served by uvicorn | 0.5–1 h |
| 3 — Tests with pytest | 1 h |
| 4 — Orders: `GET` and `POST /orders` with validation | 1–1.5 h |
| 5 — Prove it from a fresh clone, then a pull request | 0.5–1 h |
| Debugging lab | 0.5–1 h |
| Reading the concepts | 0.5 h |

## 4. Cost estimate

**USD 0.** Everything runs on your own computer. The GitHub repository is a private repo on GitHub's free personal plan (checked 2026-11-18 in 0.3; https://github.com/pricing); nothing in this module uses GitHub Actions or any paid feature.

| Resource | Billed while idle? | Unit price (assumption) | Expected use | Cost |
|---|---|---|---|---|
| Private GitHub repo `aws-devops-platform` | no | free on the personal plan | one repo | USD 0 |
| Python packages from PyPI | no | free | about 20 packages | USD 0 |

- **Pricing assumptions:** Region: none (no AWS resources are created); GitHub free personal plan, checked 2026-11-18.
- **Total if you follow the teardown steps:** USD 0.
- **If you skip teardown: USD 0/day.** (Teardown here only stops a local server and removes practice folders.)

## 5. Concepts

> Each concept is short and used straight away in a lab.

### Why a web framework, when 0.6's app already worked

- **Problem it solves:** the 0.6 version of `orders-api` used only Python's standard library. For two fixed endpoints that's fine. But every new endpoint means more hand-written code to match URLs, read the request body, check it, turn Python data into JSON and set status codes. That code is easy to get subtly wrong, and none of it is *your* app.
- **How it works:** a **web framework** does that plumbing. You write one function per endpoint and say which URL it answers. Here is the same `/health` both ways:

  ```python
  # 0.6, standard library: you route, encode and send by hand
  def do_GET(self):
      if self.path == "/health":
          data = json.dumps({"status": "ok"}).encode()
          self.send_response(200); self.send_header("Content-Type", "application/json")
          self.send_header("Content-Length", str(len(data))); self.end_headers(); self.wfile.write(data)

  # 1.1, FastAPI: you say what the endpoint returns; FastAPI does the rest
  @app.get("/health")
  def health() -> dict:
      return {"status": "ok"}
  ```

  **FastAPI** is a popular Python framework for JSON APIs. Two things you'll use today come free with it: it **checks request bodies** against a description you write (next concept), and it **generates interactive docs** for every endpoint at `/docs`.
- **Applied in:** Labs 2 and 4.
- **Source:** https://fastapi.tiangolo.com/

### The app server: uvicorn

- **Problem it solves:** your FastAPI code describes *what* to answer, but something still has to open port 8000, accept connections and speak HTTP.
- **How it works:** **uvicorn** is that server. You point it at your app as `module:variable`: `uvicorn app.main:app` means "import `app/main.py` and serve the object called `app` in it". Two flags matter: `--port 8000`, and `--host`. By default uvicorn listens on `127.0.0.1` only, so only your own computer can connect (0.2). `--host 0.0.0.0` would accept connections from other machines on your network too; your app has no login, so the safe default is your own computer only. `--reload` restarts the server whenever you save a file: handy while writing code, never for real use.
- **The command that shows it:** `uvicorn app.main:app --port 8000`, then `curl -i http://127.0.0.1:8000/health`.
- **Applied in:** Labs 2 and 4.
- **Source:** https://www.uvicorn.org/settings/

### Checking input: request models and `422`

- **Problem it solves:** clients send bad data: a missing field, a word where a number should be, a quantity of `-5`. If the app trusts it, the bad data ends up stored, or the app crashes with a 500 error.
- **How it works:** **pydantic** is the library FastAPI uses to check data; it was installed along with FastAPI. You describe the body you expect as a small class called a **model** (Lab 4 explains the class syntax). FastAPI checks every request against it *before* your function runs. If the body doesn't match, the client gets status **`422`** with a message naming the field, and your code never sees the bad data. (The HTTP standard now calls 422 "Unprocessable Content"; many servers, uvicorn included, still print the older name "Unprocessable Entity". Same code, same meaning. Source: https://www.rfc-editor.org/rfc/rfc9110#section-15.5.21) Worked example: with `quantity: int = Field(default=1, ge=1)`, the body `{"item": "tea", "quantity": 0}` is refused with `422` ("greater than or equal to 1"), and `{"item": "tea"}` is accepted with `quantity` set to `1`.
- **Applied in:** Lab 4.
- **Source:** https://fastapi.tiangolo.com/tutorial/body/ and https://fastapi.tiangolo.com/tutorial/body-fields/

### Automated tests: pytest and the test client

- **Problem it solves:** checking every endpoint by hand with `curl` after every change is slow, and people skip it. A change to `/orders` quietly breaks `/health`, and nobody notices until later.
- **How it works:** a **test** is a small function that calls your code and states what must be true (`assert`). **pytest** finds every function named `test_…` in files named `test_….py` and runs them all with one command. FastAPI's **`TestClient`** calls your app directly in memory, without starting uvicorn, so tests are fast and need no free port. Two pytest tools you'll use:
  - a **fixture** is a function pytest runs *for* a test, for setup and clean-up, so the same setup isn't repeated in every test. Here, one hands every test a ready-made client, and another empties the order list before every test, so no test depends on what another left behind.
  - **`monkeypatch`** changes something for one test only, then puts it back. Worked example: without it, `os.environ["APP_VERSION"] = "abc"` in one test stays set for every test after it, so results depend on the order tests run in. `monkeypatch.setenv("APP_VERSION", "abc")` sets it for that one test and undoes it afterwards.
- **The command that shows it:** `python -m pytest -v`
- **Applied in:** Labs 3 and 4, and the debugging lab.
- **Sources:** https://docs.pytest.org/en/stable/how-to/fixtures.html · https://docs.pytest.org/en/stable/how-to/monkeypatch.html · https://fastapi.tiangolo.com/tutorial/testing/

### Reproducible installs: a fresh clone must work

- **Problem it solves:** "it works on my machine". Your virtual environment slowly collects packages you installed for a quick experiment. The app can come to depend on one of them without anyone noticing. A colleague, a new laptop, or any automated build starts from a **fresh clone**, and that's where it breaks.
- **How it works:** you install **two** packages for the app (FastAPI and uvicorn), but they pull in about a dozen more (starlette, pydantic, anyio …). These are **transitive dependencies**. Pinning only the two you asked for leaves the rest to float, so next month's install can differ from today's (you saw this in 0.4). So:
  - `app/requirements.txt` lists **every** package the app needs to run, each pinned with `==`. `pip freeze` writes exactly that list from a clean venv.
  - `requirements-dev.txt` starts with `-r app/requirements.txt` (meaning "everything in that file too") and adds what you need only for testing.
  - The proof is a **fresh clone into a new folder, a new venv, install from the files, run the tests**. If that passes, the files are complete.
- **The command that shows it:** `pip freeze`, and `pip check` ("are the installed packages consistent with each other?").
- **Applied in:** Labs 1 and 5, and the debugging lab.
- **Source:** https://pip.pypa.io/en/stable/cli/pip_freeze/ · https://pip.pypa.io/en/stable/user_guide/#requirements-files

### Settings from environment variables

- **Problem it solves:** the same code runs on your laptop and, later, elsewhere. Some values should differ (which version is this?) without editing code.
- **How it works:** the app reads `APP_VERSION` from the environment, with a safe default (`local`). This one is read **on every request** (`os.environ.get` inside the function), so a test can change it with `monkeypatch` and see the result immediately. You used the same idea in 0.6, where `build.sh` set `APP_VERSION` to your Git commit.
- **Applied in:** Labs 2 and 3.

## 6. Labs

> **Region:** none. Nothing in this module touches AWS.
>
> **The repo:** this module creates **`aws-devops-platform`**, the repo later modules build on. Work in `~/aws-devops-platform`.
>
> **Every new terminal:** `cd ~/aws-devops-platform && source .venv/bin/activate`. Your prompt then starts with `(.venv)`. If it doesn't, `python` and `pip` are your system's, not the project's (0.4).
>
> **Reference solution:** `~/aws-devops-course/phases/phase-1/01-app-local/solutions/aws-devops-platform/` holds the finished files. Compare after you've tried.

### Lab 1 — The repo, a virtual environment and pinned dependencies

- **Region:** none.
- **Task:** create the GitHub repo, a project venv, and the two requirements files, pinned from a clean install.

**1. An SSH key for this repo.** This repo stays with you for the whole course, so it gets its own key, set up as in 0.3 Lab 3 steps 1–3:

```bash
ssh-keygen -t ed25519 -C "aws-devops-platform" -N "" -f ~/.ssh/adp_github_ed25519
cat ~/.ssh/adp_github_ed25519.pub
```

Add the printed line on GitHub (UI as of 2026-11-18): profile picture → **Settings** → **SSH and GPG keys** → **New SSH key**, title `aws-devops-platform`, type **Authentication Key**. Then test it:

```bash
ssh -i ~/.ssh/adp_github_ed25519 -o IdentitiesOnly=yes -T git@github.com
# expect: Hi <you>! You've successfully authenticated, but GitHub does not provide shell access.
```

(We skip a passphrase here, as in 0.3. If you'd rather protect the key with one, 0.3 explains how `ssh-agent` remembers it for you.)

**2. The empty repo on GitHub** (UI as of 2026-11-18): **+** → **New repository**, name **`aws-devops-platform`**, **Private**, no README, no `.gitignore`, no license. Then locally:

```bash
mkdir -p ~/aws-devops-platform && cd ~/aws-devops-platform
git init -b main
git config core.sshCommand "ssh -i $HOME/.ssh/adp_github_ed25519 -o IdentitiesOnly=yes"
git remote add origin git@github.com:<you>/aws-devops-platform.git
printf '%s\n' '.venv/' '__pycache__/' '.pytest_cache/' '.env' > .gitignore
git add .gitignore && git commit -m "Ignore the venv, caches and .env"
git push -u origin main
git switch -c feature/app            # all of this module's work happens on this branch
```

**3. A venv, and the app's dependencies, pinned from a clean install.** Install exactly the two packages the app needs, at the versions this module was written with, then let `pip freeze` write down **everything** that came with them:

```bash
python3 -m venv .venv
source .venv/bin/activate
pip install fastapi==0.168.0 uvicorn==0.56.0
mkdir -p app tests
pip freeze > app/requirements.txt
cat app/requirements.txt
```

You asked for 2 packages and got about 14 lines: the rest are transitive dependencies. Each one is pinned with `==`.

**4. The test dependencies, kept separate.** `pip freeze` now would mix app and test packages, so the dev file gets a first line pointing at the app file, then only the *new* lines. `grep -v -x -F -f FILE` means "print the lines that are **not** exactly a line of FILE", and `>>` adds to the end of a file instead of replacing it:

```bash
pip install pytest==9.2.0 httpx2==2.18.1
echo "-r app/requirements.txt" > requirements-dev.txt
pip freeze | grep -v -x -F -f app/requirements.txt >> requirements-dev.txt
cat requirements-dev.txt
pip check
```

Why `httpx2`: FastAPI's `TestClient` needs an HTTP client library. The current one is `httpx2`. The older `httpx` still works, but with these versions every test run prints `StarletteDeprecationWarning: Using httpx with starlette.testclient is deprecated; install httpx2 instead` (seen when this module was written), so we start with the current one.

**5. Commit the two files.** They are the recipe for every future install of this project, so they belong in Git:

```bash
git add app/requirements.txt requirements-dev.txt
git commit -m "Pinned dependencies: app and dev"
```

- **Expected result:** `app/requirements.txt` has about 14 `name==version` lines, including `fastapi==0.168.0`, `uvicorn==0.56.0`, `starlette==…` and `pydantic==…`. `requirements-dev.txt` starts with `-r app/requirements.txt` and adds about 8 lines, including `pytest==9.2.0` and `httpx2==2.18.1`. `pip check` prints `No broken requirements found.`
- **Verification command:**

```bash
grep -c '==' app/requirements.txt                       # expect: about 14
grep -cv '==' app/requirements.txt                      # expect: 0 (every line is pinned)
head -1 requirements-dev.txt                            # expect: -r app/requirements.txt
git -C ~/aws-devops-platform remote get-url origin      # expect: git@github.com:<you>/aws-devops-platform.git
git ls-files app/requirements.txt requirements-dev.txt  # expect: both names (they're committed)
```

- **Teardown command:** none. **Kept on purpose:** the repo (locally and on GitHub), the venv, the SSH key `~/.ssh/adp_github_ed25519` and its GitHub entry. Every lab here uses them and later modules build on them (section 9). If you ever need to start the venv again: `deactivate; rm -rf .venv`, then `python3 -m venv .venv && source .venv/bin/activate && pip install -r requirements-dev.txt`.
- **Cost note:** USD 0.

### Lab 2 — `/health` and `/version`, served by uvicorn

- **Region:** none.
- **Task:** write the first two endpoints in FastAPI, serve them with uvicorn and call them with `curl`.

Create `app/__init__.py` (an empty file: it makes `app` a Python **package**, so `app.main` can be imported) and `app/main.py`:

```bash
touch app/__init__.py tests/__init__.py
```

```python
# app/main.py
"""orders-api: a small FastAPI service."""
import os

from fastapi import FastAPI

app = FastAPI(title="orders-api")


@app.get("/health")
def health() -> dict:
    return {"status": "ok"}


@app.get("/version")
def version() -> dict:
    # read on every request, so a test (or a restart) can change it
    return {"version": os.environ.get("APP_VERSION", "local")}
```

Reading it, three new pieces of Python:
- `FastAPI(...)` creates the app object.
- A line starting with `@` just above a function is a **decorator**: it adds behaviour to that function. `@app.get("/health")` registers `health` as the function that answers `GET /health`.
- `-> dict` is a **type hint**: it says what the function returns. Python itself doesn't enforce it, but FastAPI reads it (for example, to build the `/docs` page).

Returning a Python `dict` makes FastAPI send it as JSON with status `200`.

Run it. uvicorn keeps the terminal busy, so use **two terminals** (both in `~/aws-devops-platform` with the venv active):

```bash
# terminal 1
uvicorn app.main:app --reload --port 8000

# terminal 2
curl -i http://127.0.0.1:8000/health
curl -s http://127.0.0.1:8000/version; echo
curl -s -o /dev/null -w '%{http_code}\n' http://127.0.0.1:8000/nope
```

Then open http://127.0.0.1:8000/docs in a browser: FastAPI generated a page listing both endpoints, with a **Try it out** button for each. Stop uvicorn with **Ctrl+C** in terminal 1, then start it again with a version set: `APP_VERSION=demo uvicorn app.main:app --port 8000`, and call `/version` again.

If uvicorn stops at start-up, the last line says why:
- `ModuleNotFoundError: No module named 'app'`: you're not in `~/aws-devops-platform`. `cd` there and try again.
- `Error loading ASGI app. Could not import module "app.main"`: you are in the right folder, but the file isn't called `app/main.py` (check the spelling).
- `… error while attempting to bind on address ('127.0.0.1', 8000): address already in use`: something else is on port 8000 (perhaps 0.6's local app). Stop it, or use `--port 8001` (and `:8001` in the `curl` lines).

- **Expected result:** terminal 1 shows `Uvicorn running on http://127.0.0.1:8000`. `curl -i` shows `HTTP/1.1 200 OK`, a `content-type: application/json` header and `{"status":"ok"}`. `/version` prints `{"version":"local"}`, then `{"version":"demo"}` after the restart. `/nope` prints `404`.
- **Verification command:** with uvicorn running:

```bash
curl -s http://127.0.0.1:8000/health                                  # expect: {"status":"ok"}
curl -s -o /dev/null -w '%{http_code}\n' http://127.0.0.1:8000/docs   # expect: 200
```

- **Teardown command:** **Ctrl+C** in terminal 1, then check nothing is left listening: `ss -ltn 'sport = :8000' | tail -n +2` (expect: no output; on macOS `lsof -iTCP:8000 -sTCP:LISTEN`, expect no output). Then commit: `git add app tests && git commit -m "orders-api: /health and /version"`.
- **Cost note:** USD 0.

### Lab 3 — Tests with pytest

- **Region:** none.
- **Task:** write tests for both endpoints, run them, then break the app on purpose and read the failure.

Create `tests/conftest.py`. pytest loads a file with this exact name automatically, and every test can use the fixtures in it:

```python
# tests/conftest.py
import pytest
from fastapi.testclient import TestClient

from app import main


@pytest.fixture
def client():
    return TestClient(main.app)
```

`client` is a fixture so that every test gets a ready-made test client without repeating this line.

And `tests/test_health_version.py`. A test asks for a fixture by naming it as a parameter (`client`, `monkeypatch`):

```python
# tests/test_health_version.py
def test_health_returns_ok(client):
    response = client.get("/health")
    assert response.status_code == 200
    assert response.json() == {"status": "ok"}


def test_version_defaults_to_local(client, monkeypatch):
    monkeypatch.delenv("APP_VERSION", raising=False)
    assert client.get("/version").json() == {"version": "local"}


def test_version_comes_from_app_version(client, monkeypatch):
    monkeypatch.setenv("APP_VERSION", "abc1234")
    assert client.get("/version").json() == {"version": "abc1234"}
```

```bash
python -m pytest -v
```

Use `python -m pytest` rather than plain `pytest`: it runs pytest with the venv's own Python, so you're sure the tests use the packages from `requirements-dev.txt` (with the venv active, both usually work; this form removes any doubt). It also lets Python find your `app` folder. Source: https://docs.pytest.org/en/stable/how-to/usage.html

**Break it on purpose.** In `app/main.py`, change `"ok"` to `"OK"` and run `python -m pytest -q` again. Read the failure from the bottom up: the last lines name the test and the `assert` that failed, and show both values. Change it back and confirm everything passes.

- **Expected result:** `3 passed`. With the deliberate break: `1 failed, 2 passed`, and the failure shows `AssertionError` with `{'status': 'OK'} == {'status': 'ok'}`.
- **Verification command:**

```bash
python -m pytest -q          # expect: 3 passed (and no warnings line)
```

- **Teardown command:** none (no server running). Commit: `git add tests && git commit -m "Tests for /health and /version"`.
- **Cost note:** USD 0.

### Lab 4 — Orders: `GET` and `POST /orders` with validation

- **Region:** none.
- **Task:** add the endpoints that give `orders-api` its name, with a request model that refuses bad input, and tests that prove it.

Add to `app/main.py`. Put this import with the other imports at the top of the file:

```python
from pydantic import BaseModel, Field
```

and these at the end of the file. (The full file is in the reference solution if you lose track.)

```python
class OrderIn(BaseModel):
    """What a client sends to create an order."""

    item: str = Field(min_length=1, max_length=100)
    quantity: int = Field(default=1, ge=1, le=1000)


class Order(OrderIn):
    """What the API stores and returns: the client's fields plus an ID."""

    id: int


# In-memory storage: a plain list. Every order is lost when the process stops,
# and two copies of the app would each have their own list.
ORDERS: list[Order] = []


@app.get("/orders")
def list_orders() -> list[Order]:
    return ORDERS


@app.post("/orders", status_code=201)
def create_order(order: OrderIn) -> Order:
    new = Order(id=len(ORDERS) + 1, **order.model_dump())
    ORDERS.append(new)
    return new
```

Reading it, a piece at a time.

**The models.** A **class** is a template for a kind of object. `class OrderIn(BaseModel)` means `OrderIn` starts with everything pydantic's `BaseModel` gives it (the checking). Each line like `item: str = …` names a field and its type. So `OrderIn` says a body must have an `item` (text, 1–100 characters) and may have a `quantity` (a whole number from 1 to 1000, default 1); `ge` and `le` mean "greater than or equal" and "less than or equal". `class Order(OrderIn)` means `Order` **inherits** all of `OrderIn`'s fields and adds `id`. `list[Order]` is a type hint meaning "a list whose items are `Order`s".

**The endpoint.** Because `create_order` takes an `OrderIn` parameter, FastAPI reads the JSON body, checks it against `OrderIn`, and only then calls the function. `status_code=201` means "created".

**The `**` line.** `order.model_dump()` turns the model into a dict, for example `{"item": "tea", "quantity": 2}`. Putting `**` in front of a dict in a function call unpacks it into named arguments, so `Order(id=1, **{"item": "tea", "quantity": 2})` is the same as `Order(id=1, item="tea", quantity=2)`.

**The list is shared by every request, and by every test.** A test that creates an order leaves it there for the next test. Add a fixture to `tests/conftest.py` that empties it before and after every test. `autouse=True` means every test gets it without asking. `yield` splits the fixture in two: pytest runs the lines above it, then the test, then the lines below it (even if the test failed). That's how one function does both setup and clean-up:

```python
@pytest.fixture(autouse=True)
def empty_orders():
    """Start every test with no orders, so tests can't affect each other."""
    main.ORDERS.clear()
    yield                     # the test runs here
    main.ORDERS.clear()
```

Now `tests/test_orders.py`:

```python
# tests/test_orders.py
def test_orders_start_empty(client):
    response = client.get("/orders")
    assert response.status_code == 200
    assert response.json() == []


def test_create_order_returns_201_and_the_order(client):
    response = client.post("/orders", json={"item": "coffee", "quantity": 2})
    assert response.status_code == 201
    assert response.json() == {"id": 1, "item": "coffee", "quantity": 2}


def test_quantity_defaults_to_1(client):
    assert client.post("/orders", json={"item": "tea"}).json()["quantity"] == 1


def test_created_orders_are_listed(client):
    client.post("/orders", json={"item": "coffee"})
    client.post("/orders", json={"item": "tea"})
    assert [o["item"] for o in client.get("/orders").json()] == ["coffee", "tea"]


def test_missing_item_is_rejected_with_422(client):
    response = client.post("/orders", json={"quantity": 2})
    assert response.status_code == 422


def test_zero_quantity_is_rejected_with_422(client):
    assert client.post("/orders", json={"item": "tea", "quantity": 0}).status_code == 422
```

`[o["item"] for o in …]` is a list comprehension (0.4): "the `item` of every order, as a list".

Run the tests, then try it for real with uvicorn and `curl`:

```bash
python -m pytest -v

uvicorn app.main:app --port 8000          # terminal 1

# terminal 2
curl -s -X POST http://127.0.0.1:8000/orders -H 'content-type: application/json' -d '{"item":"coffee","quantity":2}' -w '  %{http_code}\n'
curl -s http://127.0.0.1:8000/orders; echo
curl -s -X POST http://127.0.0.1:8000/orders -H 'content-type: application/json' -d '{"quantity":2}' -w '  %{http_code}\n'
```

**See the in-memory limit for yourself:** stop uvicorn (Ctrl+C), start it again, and `curl` `/orders` once more.

- **Expected result:** `9 passed`. The first `curl` prints `{"item":"coffee","quantity":2,"id":1}  201`. The list prints `[{"item":"coffee","quantity":2,"id":1}]`. The bad body prints a JSON error containing `"Field required"` and `"item"`, then `422`. After the restart, `/orders` prints `[]`: the orders are gone.
- **Verification command:**

```bash
python -m pytest -q                         # expect: 9 passed
# run "create two orders" FIRST, then "starts empty" (pytest runs tests in the order you name them):
python -m pytest -q tests/test_orders.py::test_created_orders_are_listed tests/test_orders.py::test_orders_start_empty
# expect: 2 passed  (the "empty" test still passes after another test created orders: the fixture works)
```

  **See why the fixture matters:** in `tests/conftest.py`, change `@pytest.fixture(autouse=True)` to `@pytest.fixture` (the fixture still exists, but no test uses it now) and run that same two-test command again. Expect `1 failed, 1 passed`: `test_orders_start_empty` finds the two orders the other test left behind. Run `test_orders_start_empty` alone and it passes, which is what makes this kind of bug confusing. (The full `python -m pytest -q` also fails during this experiment, `1 failed, 8 passed`, but there it's `test_created_orders_are_listed` that trips over orders an earlier test left behind: same cause, different victim.) Put `autouse=True` back and confirm `2 passed`.

- **Teardown command:** Ctrl+C in terminal 1, then `ss -ltn 'sport = :8000' | tail -n +2` (expect: no output; macOS: `lsof -iTCP:8000 -sTCP:LISTEN`). Commit: `git add app tests && git commit -m "GET and POST /orders with validation"`.
- **Cost note:** USD 0.

### Lab 5 — Prove it from a fresh clone, then a pull request

- **Region:** none.
- **Task:** push your branch, prove that a **fresh clone** installs from your two files and passes every test, add a README, and merge through a pull request.

```bash
cd ~/aws-devops-platform
git push -u origin feature/app

# a fresh clone of your branch, in a throwaway folder, with a brand-new venv
rm -rf /tmp/adp-fresh
git clone -q -b feature/app -c core.sshCommand="ssh -i $HOME/.ssh/adp_github_ed25519 -o IdentitiesOnly=yes" \
  git@github.com:<you>/aws-devops-platform.git /tmp/adp-fresh
cd /tmp/adp-fresh
python3 -m venv .venv
.venv/bin/pip install -q -r requirements-dev.txt
.venv/bin/pip check
.venv/bin/python -m pytest -q
diff <(.venv/bin/pip freeze) <(~/aws-devops-platform/.venv/bin/pip freeze) && echo "same packages as my venv"
cd ~/aws-devops-platform
```

If the last line prints differences instead, your own venv has packages the files don't list (or the other way round). Find out which, and whether the app uses them, before going on: that's exactly the debugging lab's problem.

**A README**, so the next person (or you, in a month) knows how to run it. Write `README.md` with: what the service is, a table of the four endpoints, and the four commands to run the tests and the server. Compare with the reference solution's `README.md`. Then:

```bash
git add README.md && git commit -m "README: what it is and how to run it"
git push
```

**The pull request** (UI as of 2026-11-18, as in 0.3 Lab 3 step 5): on GitHub, **Compare & pull request** for `feature/app` → **Create pull request**. Read your own **Files changed** tab once, top to bottom, as a reviewer would. Then **Merge pull request** → **Confirm merge** → **Delete branch**. Bring it home:

```bash
git switch main
git pull
git branch -d feature/app
git fetch --prune
```

- **Expected result:** the fresh clone prints `No broken requirements found.`, `9 passed` and `same packages as my venv`. After the merge, `main` has every file, and `git log --oneline` shows a `Merge pull request #1 …` commit.
- **Verification command:**

```bash
cd ~/aws-devops-platform
git ls-files                    # expect: .gitignore, README.md, app/__init__.py, app/main.py, app/requirements.txt, requirements-dev.txt, tests/__init__.py, tests/conftest.py, tests/test_health_version.py, tests/test_orders.py
[ "$(git rev-parse main)" = "$(git ls-remote origin refs/heads/main | cut -f1)" ] && echo "main matches GitHub"   # expect: main matches GitHub
git ls-remote --heads origin feature/app      # expect: no output (the branch was deleted on GitHub)
python -m pytest -q             # expect: 9 passed
```

- **Teardown command:** `rm -rf /tmp/adp-fresh`, then `[ ! -e /tmp/adp-fresh ] && echo removed` (expect: `removed`).
- **Cost note:** USD 0.

## 7. Debugging lab

- **Region:** none.
- **Scenario:** a teammate added a feature that loads settings from a `.env` file. "All tests pass for me," they say. A fresh clone of the same commit, set up exactly as the README says, can't even start the tests.
- **How to create the broken state:**

```bash
bash ~/aws-devops-course/phases/phase-1/01-app-local/labs/debug-missing-dep/break.sh
```

This makes `~/adp-debug/teammate` (the teammate's working copy and the venv they've used for weeks) and `~/adp-debug/fresh` (a fresh clone of the same commit, with a new venv installed from the requirements files). No cost.

- **Symptom you will see:**

```bash
cd ~/adp-debug/fresh && source .venv/bin/activate && python -m pytest -q
# ImportError while importing test module '…/adp-debug/fresh/tests/test_health.py'.
# E   ModuleNotFoundError: No module named '…'
# … 1 error in …s
```

  while in `~/adp-debug/teammate`, `.venv/bin/python -m pytest -q` prints `2 passed`.
- **Your task:**
  1. Read the traceback (0.4): which module is missing, and which line of *which file* imports it?
  2. Compare the two environments. What does the teammate's venv have that the fresh one doesn't? (`pip freeze` in each, and `diff` the two lists: `diff <(cmd1) <(cmd2)` compares two commands' output.)
  3. Decide which requirements file the missing package belongs in, and why. (Hint: does the **app** import it, or only the tests?)
  4. Fix the files in `~/adp-debug/fresh`, pinned to the exact version the teammate has. Don't `pip install` it by hand into the fresh venv: that would just make a second "works on my machine".
  5. Write one sentence: what was wrong, and which command proved it.
- **Done when:** a **brand-new** venv, installed only from the files, passes:

```bash
cd ~/adp-debug/fresh
deactivate 2>/dev/null; rm -rf .venv && python3 -m venv .venv
.venv/bin/pip install -q -r requirements-dev.txt && .venv/bin/python -m pytest -q
# expect: 2 passed
git diff --stat
# expect: one requirements file changed, one line added
```

- **Teardown:** `cd ~; deactivate 2>/dev/null; rm -rf ~/adp-debug`, then `[ ! -e ~/adp-debug ] && echo removed` (expect: `removed`).

The diagnosis and model explanation are in `solutions/debugging-lab.md`.

## 8. Self-check

Answers: `solutions/self-check.md`.

1. What does `uvicorn app.main:app` mean, piece by piece? What would `--host 0.0.0.0` change, and why isn't it the default?
2. A client sends `POST /orders` with `{"item": "tea", "quantity": "lots"}`. What status code comes back, and does `create_order` run at all? Why?
3. You installed two packages, but `app/requirements.txt` has about 14 lines. What are the others, and why pin them too?
4. Why are test packages in `requirements-dev.txt` and not in `app/requirements.txt`?
5. Without the `empty_orders` fixture, `test_orders_start_empty` passes when run alone but can fail in the full test run. Explain how.
6. Show with commands that a fresh clone of `main` installs and passes, without touching your own venv.
7. You restart uvicorn and every order is gone. Why, and name one other problem the same design causes.
8. Why read `APP_VERSION` inside the `/version` function instead of once at the top of the file? What would the test with `monkeypatch.setenv` do otherwise?

## 9. Teardown

Nothing in this module bills. Teardown stops local servers and removes practice folders:

```bash
# 1. Stop any uvicorn still running (Ctrl+C in its terminal), then check nothing listens on port 8000 or 8001
ss -ltn '( sport = :8000 or sport = :8001 )' | tail -n +2     # expect: no output (macOS: lsof -iTCP:8000 -iTCP:8001 -sTCP:LISTEN, expect no output)

# 2. Practice folders (cd out first, in case this terminal is still inside one)
cd ~
deactivate 2>/dev/null
rm -rf /tmp/adp-fresh ~/adp-debug
```

**Confirm nothing is left:**

```bash
[ ! -e /tmp/adp-fresh ] && [ ! -e ~/adp-debug ] && echo "practice folders removed"   # expect: practice folders removed
cd ~/aws-devops-platform && git status --short | wc -l                              # expect: 0 (everything committed)
```

**Kept on purpose:** the `aws-devops-platform` repo (locally and on GitHub), its venv `.venv`, and the SSH key `~/.ssh/adp_github_ed25519` with its GitHub entry. Later modules build on them; the course's final teardown removes the key. Check they're there: `ls ~/.ssh/adp_github_ed25519 ~/.ssh/adp_github_ed25519.pub` (expect both names).

## 10. Last verified

- **Date:** NOT YET VERIFIED BY A HUMAN. Drafted 2026-12-12. (`lastVerified: null`; only a human who runs every command may set it.)
- **Verified by:** —
- **Region:** none (no AWS).
- **Versions:** Python 3.12.3 (Ubuntu 24.04 `python3`; venv pip 24.0; this is your local Python, for development) · fastapi 0.168.0 · uvicorn 0.56.0 · pytest 9.2.0 · httpx2 2.18.1 (the full pinned sets are the reference `app/requirements.txt` and `requirements-dev.txt`) · git 2.43.0 · OpenSSH 9.6p1.
- **Notes (author dry run, not a verification):** on Ubuntu 24.04 (WSL 2): installed the pinned packages, generated both requirements files with the Lab 1 commands, ran the reference app under uvicorn (all `curl` checks in Labs 2 and 4, `/docs` → 200), ran the 9 tests (no warnings with `httpx2`; with `httpx` 0.29.0, Starlette 1.10.0 prints a `StarletteDeprecationWarning` asking for `httpx2`), installed a second fresh venv from the files with pip 24.0 (`pip check` clean, identical `pip freeze`), and ran the debugging lab's `break.sh`, diagnosis and fix end to end. Review pass (labs agent) ran every lab end to end with a local bare repo in place of GitHub, which found that `requirements-dev.txt` was never committed (fixed: Lab 1 step 5). **Not done:** the GitHub steps (key, repo, push, pull request), macOS, a non-English locale, and a run by a human.
