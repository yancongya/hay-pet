from datetime import datetime

import pytest
from fastapi.testclient import TestClient
from sqlalchemy import event

from src.main import app
from src.models.weight import WeightRecord


TIED_DATE = "2026-11-03T09:30"
LOW_ID = "00000000-0000-4000-8000-000000000001"
HIGH_ID = "ffffffff-ffff-4fff-8fff-ffffffffffff"


def _register(client, username):
    response = client.post(
        "/api/v1/auth/register",
        json={
            "username": username,
            "email": f"{username}@example.com",
            "password": "test123456",
        },
    )
    assert response.status_code in (200, 201)
    return {"Authorization": f"Bearer {response.json()['access_token']}"}


@pytest.fixture
def weight_api():
    client = TestClient(app)
    headers = _register(client, "weight_ordering")
    response = client.post(
        "/api/v1/pets", headers=headers, json={"name": "Ordering", "type": "cat"}
    )
    assert response.status_code in (200, 201)
    url = f"/api/v1/pets/{response.json()['id']}/weights"

    def create(record_id, created_at, *, date=TIED_DATE, weight=42):
        # Control generated fields in the disposable DB, while using real API writes.
        def set_generated_fields(mapper, connection, record):
            record.id = record_id
            record.created_at = datetime.fromisoformat(created_at)

        event.listen(WeightRecord, "before_insert", set_generated_fields)
        try:
            response = client.post(
                url,
                headers=headers,
                json={"weight": weight, "unit": "g", "date": date},
            )
        finally:
            event.remove(WeightRecord, "before_insert", set_generated_fields)
        assert response.status_code == 200
        return response.json()

    return client, headers, url, create


@pytest.mark.parametrize(
    "older_id,newer_id,older_created,newer_created",
    [
        (
            HIGH_ID,
            LOW_ID,
            "2026-11-03T01:30:00.123456",
            "2026-11-03T01:30:00.123457",
        ),
        (
            LOW_ID,
            HIGH_ID,
            "2026-11-03T01:30:00.123456",
            "2026-11-03T01:30:00.123456",
        ),
    ],
    ids=["created-at-before-id", "id-breaks-exact-tie"],
)
def test_tied_date_latest_survives_reload_and_updates(
    weight_api, older_id, newer_id, older_created, newer_created
):
    client, headers, url, create = weight_api
    older = create(older_id, older_created, weight=42)
    newer = create(newer_id, newer_created, weight=44)

    def reload_latest():
        response = client.get(url, headers=headers)
        assert response.status_code == 200
        records = response.json()
        assert [record["id"] for record in records] == [newer_id, older_id]
        return records[0]

    assert reload_latest()["weight"] == 44
    assert reload_latest()["weight"] == 44

    updated = client.put(
        f"{url}/{older_id}", headers=headers, json={"weight": 99, "date": TIED_DATE}
    )
    assert updated.status_code == 200
    assert updated.json()["created_at"] == older["created_at"]
    assert reload_latest()["weight"] == 44

    updated = client.put(
        f"{url}/{newer_id}", headers=headers, json={"weight": 45}
    )
    assert updated.status_code == 200
    assert updated.json()["created_at"] == newer["created_at"]
    assert reload_latest()["weight"] == 45


def test_date_precedes_created_at_and_editing_into_a_tie_reorders(weight_api):
    client, headers, url, create = weight_api
    create(LOW_ID, "2026-11-03T01:30:00", weight=42)
    create(
        HIGH_ID,
        "2026-11-03T01:31:00",
        date="2026-11-03T09:29",
        weight=44,
    )
    assert client.get(url, headers=headers).json()[0]["id"] == LOW_ID

    updated = client.put(
        f"{url}/{HIGH_ID}", headers=headers, json={"date": TIED_DATE}
    )
    assert updated.status_code == 200
    for _ in range(2):
        records = client.get(url, headers=headers).json()
        assert [record["id"] for record in records] == [HIGH_ID, LOW_ID]
        assert records[0]["weight"] == 44


def test_ordered_weights_remain_pet_and_account_scoped(weight_api):
    client, headers, url, create = weight_api
    create(LOW_ID, "2026-11-03T01:30:00")
    other_pet = client.post(
        "/api/v1/pets", headers=headers, json={"name": "Other", "type": "cat"}
    ).json()
    other_url = f"/api/v1/pets/{other_pet['id']}/weights"
    assert client.get(other_url, headers=headers).json() == []

    other_headers = _register(client, "weight_other_account")
    assert client.get(url, headers=other_headers).status_code == 404
    assert client.get(url).status_code == 401
