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
