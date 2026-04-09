# Spec 05: Backend Tests — Update Existing + Add RBAC Tests

## File A: `backend/tests/utils/user.py` — Add role support

### `create_random_user` (line 22-27)

**Before:**
```python
def create_random_user(db: Session) -> User:
    email = random_email()
    password = random_lower_string()
    user_in = UserCreate(email=email, password=password)
    user = crud.create_user(session=db, user_create=user_in)
    return user
```

**After:**
```python
from app.models import User, UserCreate, UserUpdate, UserRole

def create_random_user(db: Session, role: UserRole = UserRole.MEMBER) -> User:
    email = random_email()
    password = random_lower_string()
    user_in = UserCreate(email=email, password=password, role=role)
    user = crud.create_user(session=db, user_create=user_in)
    return user
```

### `authentication_token_from_email` (line 30-49)

Add optional `role` parameter:

**After:**
```python
def authentication_token_from_email(
    *, client: TestClient, email: str, db: Session, role: UserRole = UserRole.MEMBER
) -> dict[str, str]:
    """
    Return a valid token for the user with given email.

    If the user doesn't exist it is created first.
    """
    password = random_lower_string()
    user = crud.get_user_by_email(session=db, email=email)
    if not user:
        user_in_create = UserCreate(email=email, password=password, role=role)
        user = crud.create_user(session=db, user_create=user_in_create)
    else:
        user_in_update = UserUpdate(password=password)
        if not user.id:
            raise Exception("User id not set")
        user = crud.update_user(session=db, db_user=user, user_in=user_in_update)

    return user_authentication_headers(client=client, email=email, password=password)
```

---

## File B: `backend/tests/conftest.py` — Add manager fixture

Add after `normal_user_token_headers` fixture (line 38-42):

```python
from app.models import UserRole

@pytest.fixture(scope="module")
def manager_token_headers(client: TestClient, db: Session) -> dict[str, str]:
    return authentication_token_from_email(
        client=client, email="manager@example.com", db=db, role=UserRole.MANAGER
    )
```

---

## File C: `backend/tests/api/routes/test_users.py` — Update existing tests

### Tests that assert `is_superuser` → change to `role`

#### `test_get_users_superuser_me` (line 15-23)
**Before:**
```python
assert current_user["is_superuser"]
```
**After:**
```python
assert current_user["role"] == "admin"
```

#### `test_get_users_normal_user_me` (line 26-34)
**Before:**
```python
assert current_user["is_superuser"] is False
```
**After:**
```python
assert current_user["role"] == "member"
```

#### `test_delete_user_me_as_superuser` (line 451-460)
Rename to `test_delete_user_me_as_admin`. Update assertion:
**Before:**
```python
assert response["detail"] == "Super users are not allowed to delete themselves"
```
**After:**
```python
assert response["detail"] == "Admins are not allowed to delete themselves"
```

#### `test_delete_user_current_super_user_error` (line 493-505)
Rename to `test_delete_user_current_admin_error`. Update assertion:
**Before:**
```python
assert r.json()["detail"] == "Super users are not allowed to delete themselves"
```
**After:**
```python
assert r.json()["detail"] == "Admins are not allowed to delete themselves"
```

---

## File D: `backend/tests/api/routes/test_rbac.py` (NEW)

Focused RBAC tests covering the permission matrix. Each test is small and self-contained.

```python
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
```

---

## File E: `backend/tests/crud/test_user.py` — Update CRUD tests

6 references to `is_superuser` that will break:

#### `test_check_if_user_is_superuser` (line 53-58)
Rename to `test_check_if_user_is_admin`:
```python
def test_check_if_user_is_admin(db: Session) -> None:
    email = random_email()
    password = random_lower_string()
    user_in = UserCreate(email=email, password=password, role=UserRole.ADMIN)
    user = crud.create_user(session=db, user_create=user_in)
    assert user.role == UserRole.ADMIN
```

#### `test_check_if_user_is_superuser_normal_user` (line 61-66)
Rename to `test_check_if_user_is_member_by_default`:
```python
def test_check_if_user_is_member_by_default(db: Session) -> None:
    username = random_email()
    password = random_lower_string()
    user_in = UserCreate(email=username, password=password)
    user = crud.create_user(session=db, user_create=user_in)
    assert user.role == UserRole.MEMBER
```

#### `test_get_user` (line 69-77)
Line 72: `is_superuser=True` → `role=UserRole.ADMIN`

#### `test_update_user` (line 80-93)
Line 83: `is_superuser=True` → `role=UserRole.ADMIN`
Line 86: `is_superuser=True` → `role=UserRole.ADMIN`

Add import: `from app.models import User, UserCreate, UserUpdate, UserRole`

---

## File F: `backend/tests/api/routes/test_login.py` — Fix UserCreate

#### `test_reset_password` (line 82-110)
Line 87-93 — remove `is_superuser=False` (member is default):
**Before:**
```python
user_create = UserCreate(
    email=email,
    full_name="Test User",
    password=password,
    is_active=True,
    is_superuser=False,
)
```
**After:**
```python
user_create = UserCreate(
    email=email,
    full_name="Test User",
    password=password,
    is_active=True,
)
```

---

## Summary

| File | Action | Changes |
|------|--------|---------|
| `tests/utils/user.py` | Modify | Add `role` param to `create_random_user` and `authentication_token_from_email` |
| `tests/conftest.py` | Modify | Add `manager_token_headers` fixture |
| `tests/api/routes/test_users.py` | Modify | Replace `is_superuser` assertions with `role`, rename superuser→admin in names |
| `tests/crud/test_user.py` | Modify | Replace 6x `is_superuser` with `role`, rename test functions |
| `tests/api/routes/test_login.py` | Modify | Remove `is_superuser=False` from UserCreate (line 92) |
| `tests/api/routes/test_rbac.py` | New | 15 focused tests covering full permission matrix |

## Dependencies
- Spec 01 (models.py) — `UserRole` enum
- Spec 04 (routes) — updated endpoints + metrics

## Test Count
- Existing tests updated: ~10 changes across 3 files
- New RBAC tests: 15 tests
- Covers: list users, create user, view metrics, update own, update any, signup default role
