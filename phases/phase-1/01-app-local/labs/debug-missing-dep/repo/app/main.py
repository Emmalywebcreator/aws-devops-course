"""orders-api (teammate's branch): /health and /version, with settings loadable from a .env file."""
import os

from dotenv import load_dotenv
from fastapi import FastAPI

# Read KEY=VALUE lines from a .env file (if there is one) into the environment,
# so local settings don't have to be exported in every terminal.
load_dotenv()

app = FastAPI(title="orders-api")


@app.get("/health")
def health() -> dict:
    return {"status": "ok"}


@app.get("/version")
def version() -> dict:
    return {"version": os.environ.get("APP_VERSION", "local")}
