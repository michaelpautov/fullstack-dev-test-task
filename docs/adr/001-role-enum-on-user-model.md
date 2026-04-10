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
