"""
健康检查测试
"""

from unittest.mock import Mock

import pytest
from fastapi import FastAPI
from fastapi.testclient import TestClient

from src.api.health import router
from src.database import get_db
from src.main import app


@pytest.fixture
def client():
    # Preserve the request DB override without starting instance background jobs.
    test_client = TestClient(app)
    yield test_client
    test_client.close()


def test_healthz(client):
    """测试存活探针"""
    response = client.get("/healthz")
    assert response.status_code == 200
    assert response.json() == {"status": "ok"}


def test_ready(client):
    """测试就绪探针"""
    response = client.get("/ready")
    assert response.status_code == 200
    data = response.json()
    assert data["status"] == "ready"
    assert data["database"] == "ok"


@pytest.fixture
def health_client():
    app = FastAPI()
    app.include_router(router)
    database = Mock()
    app.dependency_overrides[get_db] = lambda: database
    with TestClient(app) as client:
        yield client, database


def test_liveness_does_not_require_database(health_client):
    client, database = health_client
    response = client.get('/healthz')
    assert response.status_code == 200
    assert response.json() == {'status': 'ok'}
    database.execute.assert_not_called()


def test_readiness_queries_database(health_client):
    client, database = health_client
    response = client.get('/ready')
    assert response.status_code == 200
    assert response.json() == {'status': 'ready', 'database': 'ok'}
    database.execute.assert_called_once()


def test_failed_readiness_returns_503_without_database_details(health_client):
    client, database = health_client
    database.execute.side_effect = RuntimeError('private-database-location')
    response = client.get('/ready')
    assert response.status_code == 503
    assert response.json() == {'status': 'not_ready', 'database': 'unavailable'}
    assert 'private-database-location' not in response.text
