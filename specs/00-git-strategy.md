# Spec 00: Git Strategy — Commit History

## Why
Task says: *"PR or repo link with commit history"*
They want to see logical, incremental commits — not one giant blob.

## Commit Plan

Each commit after completing one spec/phase:

| Order | After Spec | Commit Message |
|-------|-----------|----------------|
| 1 | Spec 01 | `feat: add UserRole enum and replace is_superuser in models` |
| 2 | Spec 02 | `feat: add alembic migration for role column` |
| 3 | Spec 03 | `feat: add require_role dependency factory, update db seed` |
| 4 | Spec 04 | `feat: apply RBAC to routes, add metrics endpoint` |
| 5 | Spec 05 | `test: add RBAC tests for permission matrix` |
| 6 | Spec 06 | `feat: update frontend for role-based access control` |
| 7 | Spec 07 | `docs: add RBAC documentation, ADRs, and NOTES.md` |

## Rules
- Commit after each spec is fully done and verified
- Each commit should leave the codebase in a consistent state (no half-broken imports)
- Exception: Specs 01-04 touch interconnected code — may need to commit 01-04 together if intermediate states don't compile. In that case:
  - Commit 1: `feat: implement RBAC backend (models, migration, deps, routes)`
  - Commit 2: `test: add RBAC tests for permission matrix`
  - Commit 3: `feat: update frontend for role-based access control`
  - Commit 4: `docs: add RBAC documentation, ADRs, and NOTES.md`

## Git Init
Before first commit:
```bash
cd /Users/michaelpautov/Projects/tz
git init
git add .gitignore
git commit -m "chore: clone full-stack-fastapi-template"
git add .
git commit -m "chore: add project specs and CLAUDE.md"
```

This gives a clean base before RBAC changes begin.
