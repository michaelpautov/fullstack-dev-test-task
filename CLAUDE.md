# Project Guidelines

## Task
Fullstack Dev Test Task for Evios — add RBAC to full-stack-fastapi-template.

## Tech Stack
- **Backend**: Python, FastAPI, SQLModel, PostgreSQL
- **Frontend**: React, TypeScript
- **Infra**: Docker, docker-compose

## Coding Style (match CTO evios/John Iosifov)

### Python
- Use **type hints** everywhere: `list[dict]`, `datetime | None`, `str | None`
- Use **TypedDict** for structured data definitions
- Use **pydantic BaseSettings** with `.env` for configuration
- **PascalCase** for classes, **snake_case** for functions and variables
- Keep functions **small and focused** (single responsibility)
- Separate **utils.py** for small helper functions

### Naming
- Clear, descriptive names that explain intent without needing comments
- File names: CamelCase for modules (e.g., `Extract.py`), snake_case for utilities
- Prefix private helpers with underscore

### Documentation
- **Docstrings** on public functions — describe Args, Returns, Raises
- **Inline comments** for non-obvious logic
- Use **TODO** markers for known improvements
- Keep README practical: setup instructions, permission matrix, approach explanation

### Logging
- Use `logger.debug/info/warning/error` extensively
- Log key operations: requests, DB writes, auth decisions
- Format: `f"Descriptive message: {variable}"`

### Error Handling
- Specific exception types, not bare `except`
- Log errors before re-raising
- Use retry patterns (tenacity) for external calls

### Patterns
- Context managers for DB sessions (auto commit/rollback/close)
- Dependency injection via FastAPI `Depends()`
- Keep coupling low — authorization logic should be easy to extend
- A new role should not require touching 10+ files

### Testing
- Quality over quantity — focused tests on critical paths
- Test both allowed and denied scenarios
- Clear, descriptive test names

## What NOT to Do
- Don't over-engineer — keep RBAC simple (role checks or small policy layer)
- Don't mock DB in integration tests
- Don't add features beyond what was asked
- Don't use clever abstractions where simple code works
