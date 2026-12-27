from fastapi.testclient import TestClient

from src.main import app


def test_capabilities_unknown_build_does_not_invent_release_recommendation(monkeypatch):
    monkeypatch.delenv("APP_VERSION", raising=False)
    client = TestClient(app)
    response = client.get("/api/v1/capabilities")
    assert response.status_code == 200
    value = response.json()
    assert value["schema_version"] == 1
    assert value["api_majors"] == [1]
    assert value["settings_protocol_versions"] == [1, 2]
    assert value["builtin_catalog_revision"] == 2
    assert value["server_build_version"] is None
    assert value["minimum_client_version"] is None
    assert value["recommended_client_version"] is None
    assert value["features"]["catalog_upgrade_preview"] is True
    assert value["features"]["account_avatar_override_version"] is True
    assert set(value) == {"schema_version", "server_build_version", "api_majors", "settings_protocol_versions", "builtin_catalog_revision", "minimum_client_version", "recommended_client_version", "features"}
    assert client.get("/healthz").json() == {"status": "ok"}


def test_capabilities_reads_deployment_tag_not_source_or_secret(monkeypatch):
    client = TestClient(app)
    for tag, expected in [("2.1.0-rc.1+24", "2.1.0-rc.1+24"), ("dev", None), ("untrusted/token", None)]:
        monkeypatch.setenv("APP_VERSION", tag)
        response = client.get("/api/v1/capabilities")
        assert response.status_code == 200
        assert response.json()["server_build_version"] == expected
