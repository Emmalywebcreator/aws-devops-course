"""Structured logs (2.7): one JSON line per request, with the fields the SLO queries need."""
import json
import logging

import pytest

from app import main


@pytest.fixture
def lines():
    """Collect what the app logs, formatted exactly as it would be printed."""
    captured: list[dict] = []

    class Capture(logging.Handler):
        def emit(self, record):
            captured.append(json.loads(main.JsonFormatter().format(record)))

    handler = Capture()
    main.log.addHandler(handler)
    yield captured
    main.log.removeHandler(handler)


def test_one_json_line_per_request_with_the_contract_fields(client, lines):
    client.get("/orders")
    assert len(lines) == 1
    line = lines[0]
    assert set(line) == {"ts", "level", "msg", "request_id", "method", "path", "status", "latency_ms"}
    assert (line["level"], line["msg"], line["method"], line["path"], line["status"]) == ("INFO", "request", "GET", "/orders", 200)
    assert line["latency_ms"] >= 0


def test_request_id_is_kept_and_returned(client, lines):
    response = client.get("/orders", headers={"X-Request-Id": "abc-123"})
    assert response.headers["x-request-id"] == "abc-123"
    assert lines[0]["request_id"] == "abc-123"


def test_request_id_is_made_up_when_missing(client, lines):
    response = client.get("/version")
    assert len(response.headers["x-request-id"]) == 32
    assert lines[0]["request_id"] == response.headers["x-request-id"]


def test_5xx_logs_at_error(client, lines, monkeypatch):
    monkeypatch.setenv("ERROR_RATE", "1.0")
    client.get("/orders")
    assert (lines[0]["level"], lines[0]["status"]) == ("ERROR", 500)


def test_health_is_quiet_at_info(client, lines):
    client.get("/health")
    assert lines == []  # logged at DEBUG, below the default INFO
