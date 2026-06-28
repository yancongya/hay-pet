"""
认证 API 测试
"""

import pytest
from fastapi.testclient import TestClient
from src.main import app


@pytest.fixture
def client():
    return TestClient(app)


@pytest.fixture
def auth_headers(client):
    """获取认证 headers"""
    # 注册用户
    client.post("/api/v1/auth/register", json={
        "username": "testuser",
        "email": "test@example.com",
        "password": "test123456",
    })

    # 登录获取 token
    response = client.post("/api/v1/auth/login", json={
        "username": "testuser",
        "password": "test123456",
    })
    token = response.json().get("access_token")
    return {"Authorization": f"Bearer {token}"}


def test_register(client):
    """测试用户注册"""
    response = client.post("/api/v1/auth/register", json={
        "username": "newuser",
        "email": "new@example.com",
        "password": "password123",
    })
    assert response.status_code == 200
    data = response.json()
    assert "access_token" in data
    assert data["user"]["username"] == "newuser"


def test_register_duplicate(client):
    """测试重复注册"""
    client.post("/api/v1/auth/register", json={
        "username": "dupuser",
        "email": "dup@example.com",
        "password": "password123",
    })
    response = client.post("/api/v1/auth/register", json={
        "username": "dupuser",
        "email": "dup@example.com",
        "password": "password123",
    })
    assert response.status_code == 400


def test_login(client):
    """测试用户登录"""
    # 先注册
    client.post("/api/v1/auth/register", json={
        "username": "loginuser",
        "email": "login@example.com",
        "password": "password123",
    })

    # 登录
    response = client.post("/api/v1/auth/login", json={
        "username": "loginuser",
        "password": "password123",
    })
    assert response.status_code == 200
    assert "access_token" in response.json()


def test_login_wrong_password(client):
    """测试错误密码登录"""
    client.post("/api/v1/auth/register", json={
        "username": "wrongpw",
        "email": "wrongpw@example.com",
        "password": "password123",
    })
    response = client.post("/api/v1/auth/login", json={
        "username": "wrongpw",
        "password": "wrongpassword",
    })
    assert response.status_code == 401


def test_me(client, auth_headers):
    """测试获取当前用户"""
    response = client.get("/api/v1/auth/me", headers=auth_headers)
    assert response.status_code == 200
    assert response.json()["username"] == "testuser"


def test_me_unauthorized(client):
    """测试未认证访问"""
    response = client.get("/api/v1/auth/me")
    assert response.status_code == 401
