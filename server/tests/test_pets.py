"""
宠物 CRUD API 测试
"""

import pytest
from datetime import datetime, timezone
from fastapi.testclient import TestClient
from src.main import app


@pytest.fixture
def client():
    return TestClient(app)


@pytest.fixture
def auth_headers(client):
    """获取认证 headers"""
    client.post("/api/v1/auth/register", json={
        "username": "petuser",
        "email": "pet@example.com",
        "password": "test123456",
    })
    response = client.post("/api/v1/auth/login", json={
        "username": "petuser",
        "password": "test123456",
    })
    token = response.json().get("access_token")
    return {"Authorization": f"Bearer {token}"}


def test_create_pet(client, auth_headers):
    """测试创建宠物"""
    response = client.post("/api/v1/pets", headers=auth_headers, json={
        "name": "小绿",
        "type": "parrot",
        "species": "budgerigar",
        "color": "green",
        "gender": "male",
    })
    assert response.status_code == 200
    data = response.json()
    assert data["name"] == "小绿"
    assert data["type"] == "parrot"
    assert data["species"] == "budgerigar"


def test_list_pets(client, auth_headers):
    """测试获取宠物列表"""
    # 创建宠物
    client.post("/api/v1/pets", headers=auth_headers, json={
        "name": "小绿",
        "type": "parrot",
    })

    # 获取列表
    response = client.get("/api/v1/pets", headers=auth_headers)
    assert response.status_code == 200
    assert len(response.json()) >= 1


def test_get_pet(client, auth_headers):
    """测试获取单个宠物"""
    # 创建宠物
    create_response = client.post("/api/v1/pets", headers=auth_headers, json={
        "name": "彩虹",
        "type": "parrot",
        "species": "sun_conure",
    })
    pet_id = create_response.json()["id"]

    # 获取宠物
    response = client.get(f"/api/v1/pets/{pet_id}", headers=auth_headers)
    assert response.status_code == 200
    assert response.json()["name"] == "彩虹"


def test_update_pet(client, auth_headers):
    """测试更新宠物"""
    # 创建宠物
    create_response = client.post("/api/v1/pets", headers=auth_headers, json={
        "name": "灰灰",
        "type": "parrot",
    })
    pet_id = create_response.json()["id"]

    # 更新宠物
    response = client.put(f"/api/v1/pets/{pet_id}", headers=auth_headers, json={
        "name": "大灰灰",
        "species": "african_grey",
    })
    assert response.status_code == 200
    assert response.json()["name"] == "大灰灰"
    assert response.json()["species"] == "african_grey"


def test_patch_pet_profile_tags(client, auth_headers):
    create_response = client.post(
        "/api/v1/pets",
        headers=auth_headers,
        json={"name": "标签同步", "type": "parrot"},
    )
    pet_id = create_response.json()["id"]

    response = client.patch(
        f"/api/v1/pets/{pet_id}",
        headers=auth_headers,
        json={
            "personality_tags": ["活泼", "亲人"],
            "habit_tags": ["爱唱歌"],
            "neutered": False,
            "allergies": "无",
            "medical_history": "无",
        },
    )

    assert response.status_code == 200
    assert response.json()["personality_tags"] == ["活泼", "亲人"]
    assert response.json()["habit_tags"] == ["爱唱歌"]
    assert response.json()["neutered"] is False


def test_sync_push_updates_pet_business_record(client, auth_headers):
    created = client.post(
        "/api/v1/pets",
        headers=auth_headers,
        json={"name": "同步前", "type": "parrot"},
    ).json()

    response = client.post(
        "/sync/push",
        headers=auth_headers,
        json={
            "changes": [
                {
                    "entity_type": "pet",
                    "entity_id": created["id"],
                    "action": "update",
                    "data": {
                        "name": "同步后",
                        "personality_tags": ["活泼"],
                        "habit_tags": ["爱唱歌"],
                    },
                    "updated_at": datetime.now(timezone.utc).isoformat(),
                }
            ]
        },
    )

    assert response.status_code == 200
    assert response.json()["results"][0]["status"] == "accepted"
    pet = client.get(
        f"/api/v1/pets/{created['id']}", headers=auth_headers
    ).json()
    assert pet["name"] == "同步后"
    assert pet["personality_tags"] == ["活泼"]


def test_delete_pet(client, auth_headers):
    """测试删除宠物"""
    # 创建宠物
    create_response = client.post("/api/v1/pets", headers=auth_headers, json={
        "name": "待删除",
        "type": "parrot",
    })
    pet_id = create_response.json()["id"]

    # 删除宠物
    response = client.delete(f"/api/v1/pets/{pet_id}", headers=auth_headers)
    assert response.status_code == 200

    # 确认已删除
    response = client.get(f"/api/v1/pets/{pet_id}", headers=auth_headers)
    assert response.status_code == 404


def test_create_pet_unauthorized(client):
    """测试未认证创建宠物"""
    response = client.post("/api/v1/pets", json={
        "name": "未认证",
        "type": "parrot",
    })
    assert response.status_code == 401
