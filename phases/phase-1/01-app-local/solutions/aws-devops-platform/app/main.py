"""orders-api: a small FastAPI service that stores orders in memory.

Endpoints
  GET  /health   -> 200 {"status": "ok"}                  (is this copy alive?)
  GET  /version  -> 200 {"version": "<APP_VERSION>"}      (which build is running?)
  GET  /orders   -> 200 [ {order}, ... ]                  (every order so far)
  POST /orders   -> 201 {order}                            (body: {"item": "...", "quantity": 1})

Settings come from environment variables:
  APP_VERSION   what /version reports (default "local")
"""
import os

from fastapi import FastAPI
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


@app.get("/health")
def health() -> dict:
    return {"status": "ok"}


@app.get("/version")
def version() -> dict:
    # read on every request, so a test (or a restart) can change it
    return {"version": os.environ.get("APP_VERSION", "local")}


@app.get("/orders")
def list_orders() -> list[Order]:
    return ORDERS


@app.post("/orders", status_code=201)
def create_order(order: OrderIn) -> Order:
    new = Order(id=len(ORDERS) + 1, **order.model_dump())
    ORDERS.append(new)
    return new
