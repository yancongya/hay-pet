from fastapi.testclient import TestClient

from src.main import app


def _real_account(client: TestClient) -> tuple[dict[str, str], dict]:
    auth = client.post(
        "/api/v1/auth/register",
        json={
            "username": "ai_real_user",
            "email": "ai_real_user@example.com",
            "password": "test123456",
        },
    ).json()
    headers = {"Authorization": f"Bearer {auth['access_token']}"}
    pet = client.post(
        "/api/v1/pets",
        headers=headers,
        json={
            "name": "小绿",
            "type": "parrot",
            "species": "budgerigar",
            "gender": "male",
            "birth_date": "2024-04-12",
        },
    ).json()
    client.post(
        f"/api/v1/pets/{pet['id']}/weights",
        headers=headers,
        json={"weight": 43, "unit": "g", "date": "2026-07-13"},
    )
    client.post(
        f"/api/v1/pets/{pet['id']}/expenses",
        headers=headers,
        json={"amount": 98, "category": "food", "date": "2026-07-13"},
    )
    return headers, pet


def test_real_account_ai_uses_pet_profile_and_records(monkeypatch):
    monkeypatch.delenv("AI_API_KEY", raising=False)
    client = TestClient(app)
    headers, pet = _real_account(client)
    response = client.post(
        "/api/v1/ai-chat/chat",
        headers=headers,
        json={
            "pet_id": pet["id"],
            "messages": [{"role": "user", "content": "请做健康总结"}],
        },
    )
    assert response.status_code == 200, response.text
    body = response.json()
    assert body["mode"] == "real_local"
    assert "小绿" in body["content"]
    assert "budgerigar" in body["content"]
    assert "43g" in body["content"]
    assert body["tool_calls"][0]["result"]["counts"]["expenses"] == 1


def test_ai_stream_emits_meta_deltas_and_done(monkeypatch):
    monkeypatch.delenv("AI_API_KEY", raising=False)
    client = TestClient(app)
    headers, pet = _real_account(client)
    response = client.post(
        "/api/v1/ai-chat/chat/stream",
        headers=headers,
        json={
            "pet_id": pet["id"],
            "messages": [{"role": "user", "content": "分析体重"}],
        },
    )
    assert response.status_code == 200
    assert response.headers["content-type"].startswith("text/event-stream")
    assert "event: meta" in response.text
    assert "event: delta" in response.text
    assert "event: done" in response.text
    assert "小绿" in response.text
