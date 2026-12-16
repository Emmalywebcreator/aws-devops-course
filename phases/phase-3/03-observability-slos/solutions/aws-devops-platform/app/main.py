"""orders-api: a small FastAPI service that stores orders in memory.

Endpoints
  GET  /health   -> 200 {"status": "ok"}                  (is this copy alive?)
  GET  /version  -> 200 {"version": "<APP_VERSION>"}      (which build is running?)
  GET  /orders   -> 200 [ {order}, ... ]                  (every order so far)
  POST /orders   -> 201 {order}                            (body: {"item": "...", "quantity": 1})

Settings come from environment variables:
  APP_VERSION   what /version reports (default "local")
  LOG_LEVEL     how much to log: DEBUG, INFO (default), WARNING, ERROR

Logs (2.7): one JSON object per line on stdout, one line per request:
  {"ts": "...", "level": "INFO", "msg": "request", "request_id": "...", "method": "GET",
   "path": "/orders", "status": 200, "latency_ms": 3.2}
  5xx answers log at ERROR; /health logs at DEBUG (the load balancer calls it every 30 s: noise).
  A request's ID comes from its X-Request-Id header, or is made up; it's sent back in X-Request-Id.

Failure flags (2.6): switches that make this copy misbehave ON PURPOSE, so you can rehearse a bad
release and watch the safety nets catch it. All are off unless set. Never set them by accident:
  FAIL_HEALTH   "1" -> /health answers 503, so the load balancer treats this copy as unhealthy
  SLOW_MS       a number of milliseconds to wait before answering /orders (e.g. "800")
  ERROR_RATE    a fraction from 0.0 to 1.0: that share of /orders requests answer 500

API key (3.2): if ORDERS_API_KEY is set, POST /orders needs the header x-api-key with that exact value,
or it answers 401. Unset (the default, and everywhere before 3.2): no check. Reading /orders stays open.
"""
import hmac
import json
import logging
import os
import random
import sys
import time
import uuid
from datetime import datetime, timezone

from fastapi import FastAPI, Header, HTTPException, Request
from fastapi.responses import JSONResponse
from pydantic import BaseModel, Field

from app.tracing import setup_tracing

app = FastAPI(title="orders-api")
setup_tracing(app)  # 3.3: off unless OTEL_ENABLED=1


# --- Structured logs (2.7) -----------------------------------------------------------------------------
class JsonFormatter(logging.Formatter):
    """Turn a log record into one line of JSON: machines can search it, people can still read it."""

    FIELDS = ("request_id", "method", "path", "status", "latency_ms")

    def format(self, record: logging.LogRecord) -> str:
        line = {
            "ts": datetime.fromtimestamp(record.created, timezone.utc).isoformat(timespec="milliseconds"),
            "level": record.levelname,
            "msg": record.getMessage(),
        }
        for field in self.FIELDS:
            if hasattr(record, field):
                line[field] = getattr(record, field)
        return json.dumps(line)


def _make_logger() -> logging.Logger:
    logger = logging.getLogger("orders-api")
    handler = logging.StreamHandler(sys.stdout)
    handler.setFormatter(JsonFormatter())
    logger.handlers = [handler]
    logger.propagate = False  # don't also print through uvicorn's (plain-text) logging
    level = os.environ.get("LOG_LEVEL", "INFO").upper()
    logger.setLevel(level if level in ("DEBUG", "INFO", "WARNING", "ERROR") else "INFO")
    return logger


log = _make_logger()


@app.middleware("http")
async def log_each_request(request: Request, call_next):
    """Time every request and write one JSON line about it, whatever happens inside."""
    request_id = request.headers.get("x-request-id") or uuid.uuid4().hex
    start = time.perf_counter()
    status = 500  # if the app crashes before answering, that's what the client gets
    try:
        response = await call_next(request)
        status = response.status_code
        response.headers["x-request-id"] = request_id
        return response
    finally:
        path = request.url.path
        level = logging.DEBUG if path == "/health" else logging.ERROR if status >= 500 else logging.INFO
        log.log(
            level,
            "request",
            extra={
                "request_id": request_id,
                "method": request.method,
                "path": path,
                "status": status,
                "latency_ms": round((time.perf_counter() - start) * 1000, 1),
            },
        )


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


def _float_env(name: str, default: float) -> float:
    """Read a number from the environment; a value that isn't a number counts as the default."""
    try:
        return float(os.environ.get(name, default))
    except ValueError:
        return default


def _misbehave_if_asked() -> None:
    """Apply SLOW_MS and ERROR_RATE to an /orders request (read on every request, like APP_VERSION)."""
    slow_ms = _float_env("SLOW_MS", 0)
    if slow_ms > 0:
        time.sleep(slow_ms / 1000)
    error_rate = min(max(_float_env("ERROR_RATE", 0), 0.0), 1.0)
    if error_rate > 0 and random.random() < error_rate:
        raise HTTPException(status_code=500, detail="injected failure (ERROR_RATE)")


def _require_api_key(given: str | None) -> None:
    """3.2: when ORDERS_API_KEY is set, only callers who send the same value may create orders."""
    expected = os.environ.get("ORDERS_API_KEY")
    if not expected:
        return  # no key configured: the check is off
    # compare_digest takes the same time however many characters match, so timing can't leak the key
    if given is None or not hmac.compare_digest(given.encode(), expected.encode()):
        raise HTTPException(status_code=401, detail="missing or wrong x-api-key")


@app.get("/health")
def health():
    if os.environ.get("FAIL_HEALTH") == "1":
        return JSONResponse(status_code=503, content={"status": "failing (FAIL_HEALTH=1)"})
    return {"status": "ok"}


@app.get("/version")
def version() -> dict:
    # read on every request, so a test (or a restart) can change it
    return {"version": os.environ.get("APP_VERSION", "local")}


@app.get("/orders")
def list_orders() -> list[Order]:
    _misbehave_if_asked()
    return ORDERS


@app.post("/orders", status_code=201)
def create_order(order: OrderIn, x_api_key: str | None = Header(default=None)) -> Order:
    _require_api_key(x_api_key)  # FastAPI reads the x_api_key parameter from the x-api-key header
    _misbehave_if_asked()
    new = Order(id=len(ORDERS) + 1, **order.model_dump())
    ORDERS.append(new)
    return new
