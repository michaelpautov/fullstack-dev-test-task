"""
Tests for Role-Based Access Control (RBAC).

Covers the permission matrix:
- admin: full access
- manager: list users + view metrics
- member: own profile only
"""
from fastapi.testclient import TestClient
from sqlmodel import Session

from app.core.config import settings
from tests.utils.user import create_random_user
from tests.utils.utils import random_email, random_lower_string


# --- List Users ---

def test_admin_can_list_users(
    client: TestClient, superuser_token_headers: dict[str, str]
) -> None:
    r = client.get(f"{settings.API_V1_STR}/users/", headers=superuser_token_headers)
    assert r.status_code == 200
    assert "data" in r.json()


def test_manager_can_list_users(
    client: TestClient, manager_token_headers: dict[str, str]
) -> None:
    r = client.get(f"{settings.API_V1_STR}/users/", headers=manager_token_headers)
    assert r.status_code == 200
    assert "data" in r.json()


def test_member_cannot_list_users(
    client: TestClient, normal_user_token_headers: dict[str, str]
) -> None:
    r = client.get(f"{settings.API_V1_STR}/users/", headers=normal_user_token_headers)
    assert r.status_code == 403


# --- Create User ---

def test_admin_can_create_user(
    client: TestClient, superuser_token_headers: dict[str, str]
) -> None:
    data = {"email": random_email(), "password": random_lower_string()}
    r = client.post(
        f"{settings.API_V1_STR}/users/", headers=superuser_token_headers, json=data
    )
    assert r.status_code == 200


def test_manager_cannot_create_user(
    client: TestClient, manager_token_headers: dict[str, str]
) -> None:
    data = {"email": random_email(), "password": random_lower_string()}
    r = client.post(
        f"{settings.API_V1_STR}/users/", headers=manager_token_headers, json=data
    )
    assert r.status_code == 403


def test_member_cannot_create_user(
    client: TestClient, normal_user_token_headers: dict[str, str]
) -> None:
    data = {"email": random_email(), "password": random_lower_string()}
    r = client.post(
        f"{settings.API_V1_STR}/users/", headers=normal_user_token_headers, json=data
    )
    assert r.status_code == 403


# --- View Metrics ---

def test_admin_can_view_metrics(
    client: TestClient, superuser_token_headers: dict[str, str]
) -> None:
    r = client.get(f"{settings.API_V1_STR}/metrics/", headers=superuser_token_headers)
    assert r.status_code == 200
    data = r.json()
    assert "total_users" in data
    assert "total_items" in data
    assert "users_by_role" in data


def test_manager_can_view_metrics(
    client: TestClient, manager_token_headers: dict[str, str]
) -> None:
    r = client.get(f"{settings.API_V1_STR}/metrics/", headers=manager_token_headers)
    assert r.status_code == 200


def test_member_cannot_view_metrics(
    client: TestClient, normal_user_token_headers: dict[str, str]
) -> None:
    r = client.get(f"{settings.API_V1_STR}/metrics/", headers=normal_user_token_headers)
    assert r.status_code == 403


# --- Update Own Profile ---

def test_admin_can_update_own_profile(
    client: TestClient, superuser_token_headers: dict[str, str]
) -> None:
    data = {"full_name": "Admin User"}
    r = client.patch(
        f"{settings.API_V1_STR}/users/me", headers=superuser_token_headers, json=data
    )
    assert r.status_code == 200


def test_manager_can_update_own_profile(
    client: TestClient, manager_token_headers: dict[str, str]
) -> None:
    data = {"full_name": "Manager User"}
    r = client.patch(
        f"{settings.API_V1_STR}/users/me", headers=manager_token_headers, json=data
    )
    assert r.status_code == 200


def test_member_can_update_own_profile(
    client: TestClient, normal_user_token_headers: dict[str, str]
) -> None:
    data = {"full_name": "Member User"}
    r = client.patch(
        f"{settings.API_V1_STR}/users/me", headers=normal_user_token_headers, json=data
    )
    assert r.status_code == 200


# --- Update Any Profile ---

def test_admin_can_update_any_profile(
    client: TestClient, superuser_token_headers: dict[str, str], db: Session
) -> None:
    user = create_random_user(db)
    data = {"full_name": "Updated By Admin"}
    r = client.patch(
        f"{settings.API_V1_STR}/users/{user.id}",
        headers=superuser_token_headers,
        json=data,
    )
    assert r.status_code == 200


def test_manager_cannot_update_any_profile(
    client: TestClient, manager_token_headers: dict[str, str], db: Session
) -> None:
    user = create_random_user(db)
    data = {"full_name": "Updated By Manager"}
    r = client.patch(
        f"{settings.API_V1_STR}/users/{user.id}",
        headers=manager_token_headers,
        json=data,
    )
    assert r.status_code == 403


def test_member_cannot_update_any_profile(
    client: TestClient, normal_user_token_headers: dict[str, str], db: Session
) -> None:
    user = create_random_user(db)
    data = {"full_name": "Updated By Member"}
    r = client.patch(
        f"{settings.API_V1_STR}/users/{user.id}",
        headers=normal_user_token_headers,
        json=data,
    )
    assert r.status_code == 403


# --- Self-Registration Defaults to Member ---

def test_signup_creates_member(client: TestClient) -> None:
    data = {
        "email": random_email(),
        "password": random_lower_string(),
        "full_name": "New Member",
    }
    r = client.post(f"{settings.API_V1_STR}/users/signup", json=data)
    assert r.status_code == 200
    assert r.json()["role"] == "member"
