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
- Add **logging for denied access attempts** (observability requirement) — partially done via `logger.warning` in `require_role`
- Add **Playwright E2E tests** for metrics page and access-denied flows
- Add **rate limiting** on sensitive endpoints
- Implement **role change audit log** (who changed whose role, when)
- Add **granular permissions** beyond role-based (e.g., per-resource policies)
- Build a more comprehensive **metrics dashboard** with time-series charts
- Add **email notifications** when a user's role is changed
