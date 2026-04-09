# Spec 04: Routes — Apply RBAC + Add Metrics Endpoint

## File A: `backend/app/api/routes/users.py`

### Imports (line 8-12)

**Before:**
```python
from app.api.deps import (
    CurrentUser,
    SessionDep,
    get_current_active_superuser,
)
```

**After:**
```python
from app.api.deps import (
    CurrentUser,
    SessionDep,
    require_role,
)
from app.models import UserRole
```
Also add `UserRole` to the models import block (line 15-26).

### Endpoint changes

#### `GET /users/` — list users (line 32-35)
**Before:** `dependencies=[Depends(get_current_active_superuser)]`
**After:** `dependencies=[Depends(require_role(UserRole.ADMIN, UserRole.MANAGER))]`

#### `POST /users/` — create user (line 54-55)
**Before:** `dependencies=[Depends(get_current_active_superuser)]`
**After:** `dependencies=[Depends(require_role(UserRole.ADMIN))]`

#### `PATCH /me` (line 81) — no change
Stays `CurrentUser`. All roles can update own profile.

#### `PATCH /me/password` (line 103) — no change
Stays `CurrentUser`.

#### `GET /me` (line 124) — no change
Stays `CurrentUser`.

#### `DELETE /me` (line 132-140) — update admin check
**Before:**
```python
if current_user.is_superuser:
    raise HTTPException(
        status_code=403, detail="Super users are not allowed to delete themselves"
    )
```
**After:**
```python
if current_user.role == UserRole.ADMIN:
    raise HTTPException(
        status_code=403, detail="Admins are not allowed to delete themselves"
    )
```

#### `POST /signup` (line 146) — no change
Public endpoint. `UserCreate.model_validate(user_in)` will default `role=member`.

#### `GET /users/{user_id}` (line 162-179) — update superuser check
**Before:**
```python
if not current_user.is_superuser:
    raise HTTPException(status_code=403, ...)
```
**After:**
```python
if current_user.role not in (UserRole.ADMIN, UserRole.MANAGER):
    raise HTTPException(status_code=403, ...)
```

#### `PATCH /users/{user_id}` (line 182-184)
**Before:** `dependencies=[Depends(get_current_active_superuser)]`
**After:** `dependencies=[Depends(require_role(UserRole.ADMIN))]`

#### `DELETE /users/{user_id}` (line 214)
**Before:** `dependencies=[Depends(get_current_active_superuser)]`
**After:** `dependencies=[Depends(require_role(UserRole.ADMIN))]`

Also update error message (line 226):
**Before:** `"Super users are not allowed to delete themselves"`
**After:** `"Admins are not allowed to delete themselves"`

---

## File B: `backend/app/api/routes/items.py`

### Changes
Replace every `current_user.is_superuser` with `current_user.role == UserRole.ADMIN`.

Add import:
```python
from app.models import UserRole
```

#### Line 21: `read_items`
**Before:** `if current_user.is_superuser:`
**After:** `if current_user.role == UserRole.ADMIN:`

#### Line 56: `read_item`
**Before:** `if not current_user.is_superuser and (item.owner_id != current_user.id):`
**After:** `if current_user.role != UserRole.ADMIN and (item.owner_id != current_user.id):`

#### Line 89: `update_item`
**Before:** `if not current_user.is_superuser and (item.owner_id != current_user.id):`
**After:** `if current_user.role != UserRole.ADMIN and (item.owner_id != current_user.id):`

#### Line 109: `delete_item`
**Before:** `if not current_user.is_superuser and (item.owner_id != current_user.id):`
**After:** `if current_user.role != UserRole.ADMIN and (item.owner_id != current_user.id):`

---

## File C: `backend/app/api/routes/login.py`

### Import (line 9)
**Before:** `from app.api.deps import CurrentUser, SessionDep, get_current_active_superuser`
**After:** `from app.api.deps import CurrentUser, SessionDep, require_role`

Add: `from app.models import UserRole` (to existing models import)

### Line 100-102: `recover_password_html_content`
**Before:** `dependencies=[Depends(get_current_active_superuser)]`
**After:** `dependencies=[Depends(require_role(UserRole.ADMIN))]`

---

## File C2: `backend/app/api/routes/utils.py`

### Import (line 4)
**Before:** `from app.api.deps import get_current_active_superuser`
**After:**
```python
from app.api.deps import require_role
from app.models import UserRole
```

### Line 12-13: `test_email`
**Before:** `dependencies=[Depends(get_current_active_superuser)]`
**After:** `dependencies=[Depends(require_role(UserRole.ADMIN))]`

Also add `Depends` to fastapi import (line 1): already imported.

---

## File D: `backend/app/api/routes/metrics.py` (NEW)

```python
import logging
from typing import Any

from fastapi import APIRouter, Depends
from sqlmodel import func, select

from app.api.deps import SessionDep, require_role
from app.models import Item, User, UserRole

logger = logging.getLogger(__name__)

router = APIRouter(prefix="/metrics", tags=["metrics"])


@router.get(
    "/",
    dependencies=[Depends(require_role(UserRole.ADMIN, UserRole.MANAGER))],
)
def read_metrics(session: SessionDep) -> dict[str, Any]:
    """
    Retrieve basic platform metrics.

    Returns:
        dict with total_users, total_items, users_by_role counts.
    """
    total_users = session.exec(select(func.count()).select_from(User)).one()
    total_items = session.exec(select(func.count()).select_from(Item)).one()

    # Count users by role
    users_by_role = {}
    for role in UserRole:
        count = session.exec(
            select(func.count()).select_from(User).where(User.role == role)
        ).one()
        users_by_role[role.value] = count

    logger.info(f"Metrics retrieved: {total_users} users, {total_items} items")
    return {
        "total_users": total_users,
        "total_items": total_items,
        "users_by_role": users_by_role,
    }
```

---

## File E: `backend/app/api/main.py`

### Register metrics router

**Before:**
```python
from app.api.routes import items, login, private, users, utils
```

**After:**
```python
from app.api.routes import items, login, metrics, private, users, utils
```

Add after line 10:
```python
api_router.include_router(metrics.router)
```

---

## Summary Table

| Route | Before | After |
|-------|--------|-------|
| `GET /users/` | superuser only | admin + manager |
| `POST /users/` | superuser only | admin only |
| `GET /users/{id}` | self or superuser | self or admin + manager |
| `PATCH /users/{id}` | superuser only | admin only |
| `DELETE /users/{id}` | superuser only | admin only |
| `DELETE /users/me` | blocks superuser | blocks admin |
| `GET /metrics/` | _(new)_ | admin + manager |
| Items `is_superuser` checks | `is_superuser` | `role == ADMIN` |
| Password recovery HTML | superuser only | admin only |

## Inline Comments Required

Key places where non-obvious auth logic needs comments:

**users.py — signup:**
```python
# Self-registered users always get 'member' role — role field is not exposed in UserRegister
user_create = UserCreate.model_validate(user_in)
```

**users.py — delete_user_me:**
```python
# Prevent admins from deleting themselves to avoid lockout (at least one admin must exist)
if current_user.role == UserRole.ADMIN:
```

**users.py — read_user_by_id:**
```python
# Managers can view user details (for team oversight), but only admins can modify
if current_user.role not in (UserRole.ADMIN, UserRole.MANAGER):
```

**items.py — read_items:**
```python
# Admins see all items for platform oversight; other roles see only their own
if current_user.role == UserRole.ADMIN:
```

**metrics.py:**
```python
# Aggregate counts only — no sensitive user data exposed in metrics
```

## Dependencies
- Spec 01 (models.py) — `UserRole` enum
- Spec 03 (deps.py) — `require_role` factory

## Risks
- `get_current_active_superuser` must be fully removed from all imports — any leftover = ImportError
- `signup` creates users via `UserCreate.model_validate(user_in)` where `user_in` is `UserRegister` (no role) — will default to `member` via `UserBase` default. Must verify this works correctly.
