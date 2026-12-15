"""The failure flags (2.6) are off by default, and do exactly what they say when switched on."""
import time


def test_flags_are_off_by_default(client, monkeypatch):
    for name in ("FAIL_HEALTH", "SLOW_MS", "ERROR_RATE"):
        monkeypatch.delenv(name, raising=False)
    assert client.get("/health").status_code == 200
    assert client.get("/orders").status_code == 200


def test_fail_health_makes_health_503(client, monkeypatch):
    monkeypatch.setenv("FAIL_HEALTH", "1")
    assert client.get("/health").status_code == 503
    assert client.get("/orders").status_code == 200  # only the health check fails


def test_error_rate_1_fails_every_orders_request(client, monkeypatch):
    monkeypatch.setenv("ERROR_RATE", "1.0")
    assert client.get("/orders").status_code == 500
    assert client.post("/orders", json={"item": "tea"}).status_code == 500
    assert client.get("/health").status_code == 200  # health stays green: only users notice


def test_error_rate_0_and_nonsense_fail_nothing(client, monkeypatch):
    for value in ("0", "not-a-number"):
        monkeypatch.setenv("ERROR_RATE", value)
        assert all(client.get("/orders").status_code == 200 for _ in range(20))


def test_slow_ms_delays_orders(client, monkeypatch):
    monkeypatch.setenv("SLOW_MS", "200")
    start = time.perf_counter()
    assert client.get("/orders").status_code == 200
    assert time.perf_counter() - start >= 0.2
