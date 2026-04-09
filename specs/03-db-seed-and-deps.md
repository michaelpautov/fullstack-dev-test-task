# Spec 03: DB Seed + Authorization Dependencies

## Part A: DB Seed

### File
`backend/app/core/db.py`

### What Changes

Line 28-32 — replace `is_superuser=True` with `role=UserRole.ADMIN`:

**Before:**
```python
user_in = UserCreate(
    email=settings.FIRST_SUPERUSER,
    password=settings.FIRST_SUPERUSER_PASSWORD,
    is_superuser=True,
)
```

**After:**
```python
from app.models import User, UserCreate, UserRole

user_in = UserCreate(
    email=settings.FIRST_SUPERUSER,
    password=settings.FIRST_SUPERUSER_PASSWORD,
    role=UserRole.ADMIN,
)
```

That's it. One field change + import `UserRole`.

---

## Part B: Authorization Dependencies

### File
`backend/app/api/deps.py`

### What Changes

#### 1. Add imports (line 14)

**Before:**
```python
from app.models import TokenPayload, User
```

**After:**
```python
import logging

from app.models import TokenPayload, User, UserRole

logger = logging.getLogger(__name__)
```

#### 2. Replace `get_current_active_superuser` with `require_role` factory (line 52-57)

**Before:**
```python
def get_current_active_superuser(current_user: CurrentUser) -> User:
    if not current_user.is_superuser:
        raise HTTPException(
            status_code=403, detail="The user doesn't have enough privileges"
        )
    return current_user
```

**After:**
```python
def require_role(*allowed_roles: UserRole):
    """
    Dependency factory that checks the current user has one of the allowed roles.

    Args:
        *allowed_roles: One or more UserRole values that are permitted.

    Returns:
        A FastAPI dependency that returns the current user if authorized.

    Raises:
        HTTPException: 403 if the user's role is not in allowed_roles.
    """
    def _check_role(current_user: CurrentUser) -> User:
        if current_user.role not in allowed_roles:
            logger.warning(
                f"Access denied for user {current_user.email}: "
                f"role={current_user.role}, required={allowed_roles}"
            )
            raise HTTPException(
                status_code=403,
                detail="The user doesn't have enough privileges",
            )
        return current_user
    return _check_role


# Convenience type aliases for common role combinations
AdminUser = Annotated[User, Depends(require_role(UserRole.ADMIN))]
ManagerOrAdmin = Annotated[User, Depends(require_role(UserRole.ADMIN, UserRole.MANAGER))]
```

### How It's Used in Routes

```python
# Admin only — create user, delete user, update any user
@router.post("/", dependencies=[Depends(require_role(UserRole.ADMIN))])

# Admin or Manager — list users, view metrics
@router.get("/", dependencies=[Depends(require_role(UserRole.ADMIN, UserRole.MANAGER))])

# Any authenticated user — update own profile
@router.patch("/me")  # uses CurrentUser, no role check needed
```

Or with type aliases:
```python
@router.post("/")
def create_user(current_user: AdminUser, ...):
    ...

@router.get("/")
def list_users(current_user: ManagerOrAdmin, ...):
    ...
```

### What Does NOT Change
- `get_db()` — untouched
- `SessionDep`, `TokenDep` — untouched
- `get_current_user()` — untouched (still validates JWT + active status)
- `CurrentUser` — untouched (still used for "any logged-in user")
- `reusable_oauth2` — untouched

## Inline Comments Required

In `require_role` factory:
```python
def require_role(*allowed_roles: UserRole):
    """..."""
    def _check_role(current_user: CurrentUser) -> User:
        # Compare user's role against the set of allowed roles for this endpoint
        if current_user.role not in allowed_roles:
            ...
    # Return the inner dependency — FastAPI resolves it per-request via Depends()
    return _check_role
```

## Dependencies
- Spec 01 (models.py) — needs `UserRole` enum to exist

## Risks
- All routes that used `get_current_active_superuser` or `Depends(get_current_active_superuser)` must be updated simultaneously — they'll fail with ImportError otherwise
