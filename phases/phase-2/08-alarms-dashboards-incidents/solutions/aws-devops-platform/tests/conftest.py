import pytest
from fastapi.testclient import TestClient

from app import main


@pytest.fixture(autouse=True)
def empty_orders():
    """Start every test with no orders, so tests can't affect each other."""
    main.ORDERS.clear()
    yield
    main.ORDERS.clear()


@pytest.fixture
def client():
    return TestClient(main.app)
