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
