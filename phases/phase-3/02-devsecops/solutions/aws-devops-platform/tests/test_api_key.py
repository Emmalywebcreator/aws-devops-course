"""The API key (3.2): off unless ORDERS_API_KEY is set; when set, POST /orders needs the exact key."""


def test_no_key_configured_means_no_check(client, monkeypatch):
    monkeypatch.delenv("ORDERS_API_KEY", raising=False)
    assert client.post("/orders", json={"item": "tea"}).status_code == 201


def test_key_configured_rejects_missing_and_wrong_keys(client, monkeypatch):
    monkeypatch.setenv("ORDERS_API_KEY", "s3cret")
    assert client.post("/orders", json={"item": "tea"}).status_code == 401
    assert client.post("/orders", json={"item": "tea"}, headers={"x-api-key": "wrong"}).status_code == 401


def test_key_configured_accepts_the_right_key(client, monkeypatch):
    monkeypatch.setenv("ORDERS_API_KEY", "s3cret")
    assert client.post("/orders", json={"item": "tea"}, headers={"x-api-key": "s3cret"}).status_code == 201


def test_reading_and_health_stay_open(client, monkeypatch):
    monkeypatch.setenv("ORDERS_API_KEY", "s3cret")
    assert client.get("/orders").status_code == 200
    assert client.get("/health").status_code == 200
