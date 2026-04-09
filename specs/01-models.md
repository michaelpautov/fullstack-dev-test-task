# Spec 01: Models — Add UserRole Enum, Replace is_superuser

## File
`backend/app/models.py`

## What Changes

### 1. Add UserRole enum (new, line ~8)
```python
import enum

class UserRole(str, enum.Enum):
    """User roles for RBAC. Ordered by privilege level."""
    ADMIN = "admin"
    MANAGER = "manager"
    MEMBER = "member"
```
- `str, enum.Enum` — ensures JSON serialization works natively with FastAPI/Pydantic
- Values are plain strings stored in PostgreSQL as VARCHAR (no PG ENUM type — simpler migrations)

### 2. UserBase — replace is_superuser with role (line 14-18)

**Before:**
```python
class UserBase(SQLModel):
    email: EmailStr = Field(unique=True, index=True, max_length=255)
    is_active: bool = True
    is_superuser: bool = False
    full_name: str | None = Field(default=None, max_length=255)
```

**After:**
```python
class UserBase(SQLModel):
    email: EmailStr = Field(unique=True, index=True, max_length=255)
    is_active: bool = True
    role: UserRole = UserRole.MEMBER
    full_name: str | None = Field(default=None, max_length=255)
```

### 3. UserCreate — inherits from UserBase, no changes needed
Already gets `role` from `UserBase`. Admin can set any role when creating users.

### 4. UserRegister — NO role field (line 26-29)
Self-registration always creates `member`. No changes — it doesn't inherit from `UserBase`.

### 5. UserUpdate — inherits from UserBase, auto-gets role
`role` inherits from `UserBase` as `role: UserRole = UserRole.MEMBER` — same pattern as `is_active`.
**Do NOT override with `role: UserRole | None = None`** — that would allow `null` which violates DB NOT NULL constraint.
Partial updates work correctly via `model_dump(exclude_unset=True)` — unset fields are excluded.

**No changes needed** — just remove old `is_superuser` reference (inherited from UserBase).

### 6. UserPublic — inherits from UserBase, auto-gets role
Response now returns `role` instead of `is_superuser`. No extra changes.

### 7. User (table=True) — no extra changes
Inherits `role` from `UserBase`. SQLModel will create the column automatically.

## What Does NOT Change
- `UserRegister` — no role (always member)
- `UserUpdateMe` — users can't change their own role
- `UpdatePassword` — unrelated
- All Item models — unrelated
- `Token`, `TokenPayload`, `Message`, `NewPassword` — unrelated

## Inline Comments Required

```python
class UserRole(str, enum.Enum):
    """User roles for RBAC. Ordered by privilege level."""
    ADMIN = "admin"
    MANAGER = "manager"
    MEMBER = "member"  # Default role for self-registered users
```

## Dependencies
- None (this is the foundation, other specs depend on this)

## Risks
- All code referencing `is_superuser` will break after this change
- Frontend types will be out of sync until OpenAPI client is regenerated
