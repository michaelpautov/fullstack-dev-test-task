# Spec 07: Documentation — README, ADRs, NOTES.md

## File A: `README.md` — Add RBAC section

Keep existing template README content. Add new section **after** the "How To Use It" block (or replace the top-level description to reflect our fork).

### Add to top (replace title area):

```markdown
# Full Stack FastAPI Template — RBAC Implementation

> Fork of [full-stack-fastapi-template](https://github.com/fastapi/full-stack-fastapi-template) with Role-Based Access Control (RBAC).
```

### Add new section "RBAC Implementation":

```markdown
## RBAC Implementation

### Permission Matrix

| Action              | admin | manager | member |
|---------------------|-------|---------|--------|
| List all users      | ✓     | ✓       | ✗      |
| Create user         | ✓     | ✗       | ✗      |
| View metrics        | ✓     | ✓       | ✗      |
| Update own profile  | ✓     | ✓       | ✓      |
| Update any profile  | ✓     | ✗       | ✗      |
| Delete user         | ✓     | ✗       | ✗      |

### Authorization Approach

Authorization checks live in **FastAPI dependencies**. A `require_role()` factory function in `backend/app/api/deps.py` accepts one or more allowed roles and returns a dependency that validates the current user's role. This approach:

- Keeps authorization logic co-located with route definitions
- Is composable — combine roles freely: `require_role(UserRole.ADMIN, UserRole.MANAGER)`
- Is testable — inject mock users in tests to verify access control
- Requires no external libraries — built on FastAPI's native `Depends()` system

Roles are stored as a **string field** on the `User` model (`role: UserRole`), where `UserRole` is a Python `str` enum with values `admin`, `manager`, `member`. We removed the original `is_superuser` boolean to maintain a single source of truth.

The **frontend** learns about user capabilities through the `role` field returned by `GET /api/v1/users/me`. A `usePermissions()` hook derives boolean capabilities (`canListUsers`, `canCreateUser`, `canViewMetrics`, etc.) from the role string. Navigation items and route guards use these booleans to show/hide UI elements and block unauthorized access.

### Test Data / Seeding

The first superuser (configured via `FIRST_SUPERUSER` env var) is created with `role=admin` on startup. To test with different roles:

1. Login as admin
2. Create users via Admin panel, selecting the desired role
3. Or use the API: `POST /api/v1/users/` with `{"email": "...", "password": "...", "role": "manager"}`

Pre-configured test accounts (created by test fixtures):
- **Admin**: `FIRST_SUPERUSER` from `.env` (default: `admin@example.com`)
- **Manager**: created in tests as `manager@example.com`
- **Member**: `EMAIL_TEST_USER` from `.env`

### How to Run Locally

```bash
# Clone and setup
git clone <repo-url>
cd <repo>

# Start all services
docker compose up -d

# Run backend tests
docker compose exec backend pytest

# Access
# Frontend: http://localhost:5173
# Backend API docs: http://localhost:8000/docs
# Mailcatcher: http://localhost:1080
```

### How to Run Tests

```bash
# All tests
docker compose exec backend pytest

# RBAC tests only
docker compose exec backend pytest tests/api/routes/test_rbac.py -v

# With coverage
docker compose exec backend pytest --cov=app
```

### Database Migrations

```bash
# Apply migrations (including RBAC role migration)
docker compose exec backend alembic upgrade head

# Create new migration after model changes
docker compose exec backend alembic revision --autogenerate -m "description"
```
```

### Add Mermaid diagram to README (in RBAC section)

```markdown
### Authorization Flow

```mermaid
flowchart TD
    A[Client Request] --> B[FastAPI Router]
    B --> C{OAuth2 Bearer Token?}
    C -->|No| D[401 Unauthorized]
    C -->|Yes| E[get_current_user]
    E --> F{JWT Valid?}
    F -->|No| D
    F -->|Yes| G{User Active?}
    G -->|No| H[400 Inactive User]
    G -->|Yes| I[require_role check]
    I --> J{User role in allowed_roles?}
    J -->|No| K[403 Forbidden]
    J -->|Yes| L[Route Handler executes]

    style K fill:#ff6b6b
    style D fill:#ff6b6b
    style H fill:#ff6b6b
    style L fill:#51cf66
`` `
```

(Note: remove space in closing backticks when implementing)

---

## File B: `docs/adr/001-role-enum-on-user-model.md` (NEW)

```markdown
# ADR 001: Store Roles as Enum Field on User Model

## Status
Accepted

## Context
The base template uses a boolean `is_superuser` flag for authorization. The task requires three distinct roles (admin, manager, member) with different permission levels. We need to decide how to store role information.

**Options considered:**
1. **String enum field on User model** — single `role` column with constrained values
2. **Separate roles table with join** — many-to-many relationship allowing multiple roles per user
3. **Keep `is_superuser` + add role field** — dual fields for backward compatibility

## Decision
We chose **Option 1: string enum field on User model**.

## Trade-offs

**Pros:**
- Simplest implementation — one column, one source of truth
- No join queries needed for authorization checks
- Clean migration path from `is_superuser`
- FastAPI/Pydantic serialize enums natively — no custom logic
- Adding a new role = add one enum value, update permission matrix

**Cons:**
- Single role per user — no multi-role support
- Changing role names requires a data migration
- No audit trail of role changes (would need separate logging)

**Why not Option 2 (separate table)?** Over-engineering for three roles. The task explicitly says "keep scope tight" and "favor clarity over cleverness." A roles table adds joins, pivot tables, and migration complexity for no current benefit.

**Why not Option 3 (keep both)?** Two sources of truth create ambiguity. What if `is_superuser=true` but `role=member`? Every check must decide which field to trust.
```

---

## File C: `docs/adr/002-dependency-factory-for-authorization.md` (NEW)

```markdown
# ADR 002: Use Dependency Factory for Authorization Checks

## Status
Accepted

## Context
We need a mechanism to enforce role-based access on API endpoints. The base template uses a dedicated `get_current_active_superuser` dependency for admin-only routes. With three roles and varying permission requirements, we need a more flexible approach.

**Options considered:**
1. **Dependency factory** — `require_role(*roles)` returns a FastAPI dependency
2. **Middleware** — check roles at the middleware level before route execution
3. **Decorators** — Python decorators on route functions
4. **Policy engine** — external library like Casbin or OPA

## Decision
We chose **Option 1: dependency factory**.

## Trade-offs

**Pros:**
- Native FastAPI pattern — uses `Depends()`, no new concepts
- Composable — `require_role(ADMIN)` or `require_role(ADMIN, MANAGER)` as needed
- Visible in OpenAPI docs — dependencies appear in the generated spec
- Testable — standard dependency override in tests
- Zero external dependencies

**Cons:**
- Role checks are per-endpoint, not centralized in one policy file
- No support for attribute-based access control (ABAC) without refactoring
- Each endpoint must explicitly declare its required roles

**Why not middleware?** Middleware runs before dependency injection, so it can't easily access the parsed JWT user. Would require duplicating token validation logic.

**Why not decorators?** FastAPI's idiomatic pattern is dependencies, not decorators. Decorators don't integrate with the OpenAPI schema or dependency injection system.

**Why not a policy engine?** Adds external complexity for three roles and six actions. Appropriate for enterprise RBAC with hundreds of permissions, not a focused test task.
```

---

## File D: `NOTES.md` (NEW, optional)

```markdown
# Notes

## Scope Decisions
- **Replaced `is_superuser` entirely** rather than keeping both fields. One source of truth avoids ambiguity.
- **Items keep owner-based access** — not part of the RBAC permission matrix per task requirements.
- **Metrics page is a functional stub** — shows real data (user/item counts, role distribution) but not production-grade analytics.
- **Self-registration defaults to `member`** — no ability to self-assign elevated roles.

## Trade-offs
- **Single role per user**: Sufficient for admin/manager/member but wouldn't support "user is both manager AND auditor" scenarios. A roles table would be needed for multi-role support.
- **String enum vs PostgreSQL ENUM type**: We use `VARCHAR` with Python enum validation rather than a PostgreSQL `ENUM` type. This simplifies migrations (no `ALTER TYPE` needed to add roles) at the cost of no DB-level constraint.
- **Direct fetch in metrics page**: The metrics endpoint is called via `fetch()` rather than the auto-generated client, since the client may not include the new endpoint until regenerated. Production code should use the generated client.

## What I'd Do With More Time
- Add **logging for denied access attempts** (observability requirement)
- Add **Playwright E2E tests** for frontend RBAC flows
- Add **rate limiting** on sensitive endpoints
- Implement **role change audit log** (who changed whose role, when)
- Add **granular permissions** beyond role-based (e.g., per-resource policies)
- Build a more comprehensive **metrics dashboard** with time-series charts
```

---

## Summary

| File | Action | Content |
|------|--------|---------|
| `README.md` | Modify | RBAC section: permission matrix, approach, setup, test, migration instructions |
| `docs/adr/001-role-enum-on-user-model.md` | New | ADR: why enum field vs separate table vs dual fields |
| `docs/adr/002-dependency-factory-for-authorization.md` | New | ADR: why require_role() vs middleware vs decorators |
| `NOTES.md` | New | Scope cuts, trade-offs, future improvements |

## Dependencies
- All specs 01-06 must be done (documents the final state)
