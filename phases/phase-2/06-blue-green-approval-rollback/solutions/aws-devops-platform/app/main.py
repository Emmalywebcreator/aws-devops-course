"""orders-api: a small FastAPI service that stores orders in memory.

Endpoints
  GET  /health   -> 200 {"status": "ok"}                  (is this copy alive?)
  GET  /version  -> 200 {"version": "<APP_VERSION>"}      (which build is running?)
  GET  /orders   -> 200 [ {order}, ... ]                  (every order so far)
  POST /orders   -> 201 {order}                            (body: {"item": "...", "quantity": 1})

Settings come from environment variables:
  APP_VERSION   what /version reports (default "local")

Failure flags (2.6): switches that make this copy misbehave ON PURPOSE, so you can rehearse a bad
release and watch the safety nets catch it. All are off unless set. Never set them by accident:
  FAIL_HEALTH   "1" -> /health answers 503, so the load balancer treats this copy as unhealthy
  SLOW_MS       a number of milliseconds to wait before answering /orders (e.g. "800")
  ERROR_RATE    a fraction from 0.0 to 1.0: that share of /orders requests answer 500
"""
import os
import random
import time

from fastapi import FastAPI, HTTPException
from fastapi.responses import JSONResponse
from pydantic import BaseModel, Field

app = FastAPI(title="orders-api")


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
def create_order(order: OrderIn) -> Order:
    _misbehave_if_asked()
    new = Order(id=len(ORDERS) + 1, **order.model_dump())
    ORDERS.append(new)
    return new
