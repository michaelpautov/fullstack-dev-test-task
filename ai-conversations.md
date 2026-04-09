# AI Conversations Log

## Project: Evios Fullstack Dev Test Task + Infrastructure Task
**Date started:** 2026-04-08
**Deadline:** 2026-04-10, 20:00 Kyiv time
**AI Tool:** Claude Code (Claude Opus 4.6)

---

## Step 1: Initial Setup & Planning

**Task:** Set up project workspace and create conversation log

**Prompt:**
> Received test assignment with 2 tasks:
> 1. Dev task: https://github.com/evios/Fullstack-Dev-Test-Task
> 2. Infrastructure task: Deploy Ghost blog on Hetzner VPS with no public SSH access, only through tunnels
> 
> Need to: study the task repo, understand CTO @johniosifov's coding style, and execute tasks matching their approach. Also log all AI conversations.

**Result:**
- Created project directory `/Projects/tz/`
- Created `ai-conversations.md` to log all AI interactions
- Decided to work step-by-step with pause after each step

---

## Step 2: Research — Study Test Task Repo & CTO's Coding Style

**Task:** Explore test task requirements and analyze CTO's GitHub repos to understand coding style

**Prompt:**
> Study the test task repo https://github.com/evios/Fullstack-Dev-Test-Task and CTO's other repos to understand his approach and coding patterns.

**Result:**

### Test Task Summary
- Add **RBAC (Role-Based Access Control)** to the [full-stack-fastapi-template](https://github.com/fastapi/full-stack-fastapi-template)
- Tech stack: **FastAPI + SQLModel + PostgreSQL** (backend), **React + TypeScript** (frontend)
- 3 roles: admin, manager, member with different permissions
- Requires: working RBAC, tests, documentation, permission matrix, setup instructions
- Timebox: ~1 hour, prioritize clean maintainable code

### CTO Profile (John Iosifov / GitHub: evios)
- Found that `evios` IS the CTO's personal GitHub account (LinkedIn: john-iosifov)
- 49 public repos, primarily Python + telecom/NLP domain
- Has a fork of `full-stack-fastapi-postgresql` — directly related to the test task

### CTO's Coding Style (from ETL-Ender-Turing repo, updated 2026-04-08):
1. **Python** as primary language
2. **pydantic BaseSettings** with `.env` files for configuration
3. **TypedDict** for data structure definitions
4. **Type hints** everywhere (`list[dict]`, `datetime | None`)
5. **PascalCase** classes, **snake_case** functions, **CamelCase** file names (Extract.py, Load.py)
6. **Detailed docstrings** with Args/Returns/Raises
7. **Extensive logging** via `logger.debug/info/warning/error`
8. **tenacity** for retry patterns
9. **Separate utils.py** with small helper functions
10. **Inline comments** and TODO markers actively used
11. **SQLAlchemy** for DB operations with context managers

---

## Step 3: Create CLAUDE.md with CTO's Style Guidelines

**Task:** Create CLAUDE.md to enforce CTO's coding style throughout development

**Prompt:**
> Create CLAUDE.md with the CTO's coding style so we follow his patterns consistently.

**Result:**
- Created `CLAUDE.md` with coding style guidelines matching CTO's patterns
- Covers: type hints, pydantic, naming, logging, error handling, testing approach

---

## Step 4: Clone Base Template

**Task:** Clone full-stack-fastapi-template as the base for RBAC implementation

**Prompt:**
> Clone https://github.com/fastapi/full-stack-fastapi-template into /Projects/tz/

**Result:**
- Cloned template successfully (backend/, frontend/, compose.yml, etc.)
- Our files (CLAUDE.md, ai-conversations.md) preserved alongside template files

---

## Step 5: Explore Codebase & Plan RBAC Implementation

**Task:** Deep exploration of backend and frontend, design RBAC approach

**Prompt:**
> Explore backend (models, routes, auth, deps) and frontend (routing, components, auth state) to understand current architecture. Design RBAC implementation plan.

**Result:**

### Backend Key Findings:
- User model has only `is_superuser: bool` — no role field
- Auth: JWT + OAuth2, deps: `CurrentUser`, `get_current_active_superuser`
- Routes: users CRUD (superuser-gated), items CRUD (owner-based), login
- DB: PostgreSQL, Alembic, SQLModel, UUIDs
- 5 existing migrations

### Frontend Key Findings:
- TanStack Router (file-based) + React Query + shadcn/ui + Tailwind
- Auto-generated OpenAPI client (@hey-api/openapi-ts)
- Permission checks: `is_superuser` in sidebar + route beforeLoad

### Proposed RBAC Approach:
1. **Role enum** (`admin`, `manager`, `member`) on User model, replacing `is_superuser`
2. **`require_role(*roles)`** dependency factory in deps.py
3. **Alembic migration**: add role column, migrate is_superuser→admin, drop is_superuser
4. **Metrics stub** endpoint (GET /metrics/) for admin+manager
5. **Frontend**: `usePermissions` hook, role-based sidebar, metrics page, role Select in forms
6. **Tests**: focused RBAC tests (admin/manager/member for each protected endpoint)
7. **Docs**: README with permission matrix + 2 ADRs

---

## Step 6: Design Decisions

**Task:** Discuss key architectural decisions before implementation

**Prompt:**
> How to store roles? Replace is_superuser or keep both? Permission matrix from task or extend? Metrics page detail level?

**Result — decisions made:**
1. **Roles**: fully replace `is_superuser` → `role` enum (one source of truth, industry best practice)
2. **Permission matrix**: follow the task's matrix exactly (keep scope tight as requested)
3. **Metrics page**: beautiful dashboard with cards + charts (user chose this over minimal stub)

---

## Step 7: Write Detailed Specs

**Task:** Create step-by-step specs for each part of implementation before coding

**Prompt:**
> Create detailed specs for each implementation step, one at a time.

**Result — 7 specs created in `/specs/`:**

### Spec 01: Models (`backend/app/models.py`)
- Add `UserRole(str, enum.Enum)` with `ADMIN`, `MANAGER`, `MEMBER`
- Replace `is_superuser: bool` → `role: UserRole = UserRole.MEMBER` in `UserBase`
- `UserRegister` unchanged (self-reg always = member)
- `UserUpdateMe` unchanged (users can't change own role)

### Spec 02: Alembic Migration
- Add `role` VARCHAR NOT NULL DEFAULT 'member'
- `UPDATE "user" SET role = 'admin' WHERE is_superuser = true`
- Drop `is_superuser` column
- Downgrade path included

### Spec 03: DB Seed + Authorization Dependencies
- `db.py`: `is_superuser=True` → `role=UserRole.ADMIN` in seed
- `deps.py`: replace `get_current_active_superuser` with `require_role(*allowed_roles)` factory
- Add type aliases `AdminUser`, `ManagerOrAdmin`
- Logging on access denied

### Spec 04: Routes (5 files)
- `users.py`: 7 endpoints updated (superuser deps → require_role)
- `items.py`: 4x `is_superuser` → `role == ADMIN`
- `login.py`: 1x superuser dep → `require_role(ADMIN)`
- `metrics.py` (NEW): `GET /metrics/` stub for admin+manager
- `main.py`: register metrics router

### Spec 05: Backend Tests
- `tests/utils/user.py`: add `role` param to helpers
- `tests/conftest.py`: add `manager_token_headers` fixture
- `test_users.py`: 4 assertion updates (is_superuser → role)
- `test_rbac.py` (NEW): 15 focused tests covering full permission matrix

### Spec 06: Frontend (9 files)
- `usePermissions.ts` (NEW): central permissions hook
- `AppSidebar.tsx`: role-based nav + Metrics link
- `admin.tsx`: role guard + conditional AddUser
- `metrics.tsx` (NEW): dashboard with stat cards + role distribution bars
- `AddUser.tsx` / `EditUser.tsx`: Checkbox → Select for role
- `columns.tsx`: role Badge with color variants
- `UserActionsMenu.tsx`: admin-only edit/delete
- `settings.tsx`: `is_superuser` → `role === "admin"`

### Spec 07: Documentation (4 files)
- `README.md`: permission matrix, RBAC approach, setup/test instructions
- `docs/adr/001-role-enum-on-user-model.md`: why enum vs separate table
- `docs/adr/002-dependency-factory-for-authorization.md`: why require_role() vs alternatives
- `NOTES.md`: scope cuts, trade-offs, future improvements

---

## Step 8: Implementation

**Task:** _(pending — starting with Spec 01)_

---
