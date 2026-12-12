# aws-devops-platform

`orders-api`: a small FastAPI service that stores orders in memory.

| Endpoint | Answer |
|---|---|
| `GET /health` | `200 {"status":"ok"}` |
| `GET /version` | `200 {"version":"<APP_VERSION>"}` (default `local`) |
| `GET /orders` | `200 [ ...orders... ]` |
| `POST /orders` | `201 {"item":"…","quantity":1,"id":1}`; body `{"item": "...", "quantity": 1}`; `422` if invalid |

## Run it locally

Needs Python 3.12.

```bash
python3 -m venv .venv
source .venv/bin/activate
pip install -r requirements-dev.txt
python -m pytest -q                        # all tests pass
uvicorn app.main:app --port 8000           # then: curl http://127.0.0.1:8000/health
```

## Dependencies

- `app/requirements.txt`: what the app needs to **run**. Every package pinned with `==`, including the ones FastAPI pulls in.
- `requirements-dev.txt`: `-r app/requirements.txt` plus what you need to **test** (pytest, httpx2).

To change a dependency: install the exact version into a fresh venv, regenerate the file with `pip freeze`, and prove it with a fresh clone (see the course, module 1.1, Lab 5).
