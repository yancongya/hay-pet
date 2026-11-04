"""Audit API-created accounts using owned backups, never developer databases."""

from contextlib import closing
import hashlib
import json
import os
from pathlib import Path
import secrets
import sqlite3
from uuid import uuid4

from fastapi.testclient import TestClient
import pytest

from src.database import get_db
from src.main import app
from src.services.record_history_audit import audit_database


CASES = [
    ("weight", "weights", {"weight": 42.125, "unit": "g"}),
    ("expense", "expenses", {"amount": 19.25, "category": "food"}),
    ("event", "events", {"record_type": "normal", "description": "Private lesson record"}),
]
PRIVATE = "Private audit fixture note, must not appear in reports"


def _account(client):
    name = "audit_" + uuid4().hex
    password = secrets.token_urlsafe(24)
    registered = client.post("/api/v1/auth/register", json={
        "username": name, "email": name + "@haypet.invalid", "password": password,
    })
    assert registered.status_code in (200, 201)
    body = registered.json()
    headers = {"Authorization": "Bearer " + body["access_token"]}
    identity = client.get("/api/v1/auth/me", headers=headers)
    assert identity.status_code == 200
    assert identity.json()["id"] == body["user"]["id"]
    pet = client.post("/api/v1/pets", headers=headers,
                      json={"name": "Audit account pet", "type": "parrot"})
    assert pet.status_code == 200
    return headers, body["user"]["id"], pet.json()["id"]


def _backup(tmp_path, name):
    dependency = app.dependency_overrides[get_db]()
    try:
        session = next(dependency)
        source = Path(session.get_bind().url.database).resolve()
        assert source == (tmp_path / "haypet_test.db").resolve()
    finally:
        dependency.close()
    destination = tmp_path / name
    with closing(sqlite3.connect(source.as_uri() + "?mode=ro", uri=True)) as origin:
        with closing(sqlite3.connect(destination)) as target:
            origin.backup(target)
            target.execute("PRAGMA journal_mode=DELETE")
    return destination


def _snapshot(path):
    return path.read_bytes(), path.stat().st_mtime_ns


@pytest.mark.parametrize("kind,route,fields", CASES)
@pytest.mark.parametrize("scenario", [
    "present", "rest-deleted", "legacy-log-only", "receipt-without-row", "linked-media",
])
def test_authenticated_account_copy_classification(tmp_path, kind, route, fields, scenario):
    with TestClient(app) as client:
        headers, user_id, pet_id = _account(client)
        other_headers, other_user, other_pet = _account(client)
        payload = {**fields, "date": "2026-11-05T08:00:00.123456+08:00",
                   "notes": PRIVATE, "images": []}
        url = f"/api/v1/pets/{pet_id}/{route}"
        if scenario == "linked-media":
            # The real attachment index, not a fabricated Photo ORM row.
            payload["images"] = ["/uploads/synthetic-audit-image.png"]
        if scenario == "receipt-without-row":
            record_id = str(uuid4())
            response = client.post("/api/v1/sync/push", headers=headers, json={"changes": [{
                "entity_type": kind, "entity_id": record_id, "action": "create",
                "data": {**payload, "pet_id": pet_id}, "device_id": "audit-test-device",
                "updated_at": "2026-11-01T00:00:00.123456Z",
            }]})
            assert response.status_code == 200
            assert response.json()["results"][0]["status"] == "accepted"
        else:
            response = client.post(url, headers=headers, json=payload)
            assert response.status_code == 200
            record_id = response.json()["id"]
        other_url = f"/api/v1/pets/{other_pet}/{route}"
        other = client.post(other_url, headers=other_headers, json={**payload, "images": []})
        assert other.status_code == 200
        other_id = other.json()["id"]
        assert client.get(f"{url}/{record_id}", headers=other_headers).status_code == 404
        if scenario == "rest-deleted":
            assert client.delete(f"{url}/{record_id}", headers=headers).status_code == 200
        else:
            assert client.get(f"{url}/{record_id}", headers=headers).status_code == 200

        copy = _backup(tmp_path, "owned-copy.sqlite")
        baseline = _snapshot(copy)
        current = audit_database(copy, user_ids=[user_id])
        assert _snapshot(copy) == baseline
        assert len(current["items"]) == 1
        assert current["items"][0]["status"] == ("deleted" if scenario == "rest-deleted" else "existing")

        # Simulate historical loss only in the disposable backup. A missing row
        # with NULL fingerprint is indistinguishable from a legacy unlogged delete.
        if scenario in ("legacy-log-only", "receipt-without-row", "linked-media"):
            with closing(sqlite3.connect(copy)) as db:
                db.execute(f"DELETE FROM {kind}_records WHERE id = ?", (record_id,))
                db.commit()
        before = _snapshot(copy)
        report = audit_database(copy, user_ids=[user_id])
        assert _snapshot(copy) == before
        assert report["source_sha256"] == hashlib.sha256(before[0]).hexdigest()
        assert report["coverage"]["entire_scope"] is True
        assert report["automatic_recovery_allowed"] is False
        assert len(report["items"]) == 1
        item = report["items"][0]
        assert (item["user_id"], item["entity_type"], item["entity_id"]) == (user_id, kind, record_id)
        expected = {
            "present": ("existing", "business_row_present"),
            "rest-deleted": ("deleted", "latest_tombstone"),
            "legacy-log-only": ("needs_confirmation", "legacy_delete_intent_unknown"),
            "receipt-without-row": ("quarantined", "receipt_without_projection"),
            "linked-media": ("quarantined", "media_review_required"),
        }[scenario]
        assert (item["status"], item["reasons"]) == (expected[0], [expected[1]])
        encoded = json.dumps(report)
        for forbidden in (PRIVATE, other_user, other_id, "synthetic-audit-image", "Private lesson"):
            assert forbidden not in encoded
        for suffix in ("-wal", "-shm", "-journal"):
            assert not Path(str(copy) + suffix).exists()
        assert audit_database(copy, user_ids=[user_id]) == report

        control = audit_database(copy, user_ids=[other_user])
        assert control["counts"] == {"existing": 1}
        assert control["items"][0]["entity_id"] == other_id
        # No repair of either copy or live API state occurred during auditing.
        live = client.get(f"{url}/{record_id}", headers=headers)
        assert live.status_code == (404 if scenario == "rest-deleted" else 200)
        assert client.get(f"{other_url}/{other_id}", headers=other_headers).json() == other.json()
        second = _backup(tmp_path, "after-audit.sqlite")
        assert _snapshot(second)[0] == baseline[0]

        if output := os.environ.get("HAYPET_HISTORY_AUDIT_EVIDENCE_DIR"):
            target = Path(output)
            target.mkdir(parents=True, exist_ok=True)
            evidence = {
                "backend_origin": "http://testserver (in-process FastAPI ASGI)",
                "account_class": "ephemeral authenticated API accounts",
                "scenario": scenario, "record_type": kind,
                "source_api_unchanged": True, "copy_bytes_and_mtime_unchanged": True,
                "control_account_isolated": True, "audit": report,
                "not_verified": ["actual_legacy_user_database", "media_file_bytes",
                                 "web_ui", "flutter_ui", "native_devices"],
            }
            (target / f"{kind}-{scenario}.json").write_text(
                json.dumps(evidence, indent=2) + "\n", encoding="utf-8",
            )
