# Fullstack Dev Test Task

> This repository contains two tasks:
> 1. **Dev Task**: RBAC implementation on [full-stack-fastapi-template](https://github.com/fastapi/full-stack-fastapi-template)
> 2. **Infrastructure Task**: One-click Ghost blog deploy script for Hetzner VPS — see [`infrastructure/`](./infrastructure/)

## Task 1: RBAC Implementation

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

Authorization checks live in **FastAPI dependencies**. A `require_role()` factory function in `backend/app/api/deps.py` accepts one or more allowed roles and returns a dependency that validates the current user's role. This approach keeps authorization logic co-located with route definitions, is composable (`require_role(UserRole.ADMIN, UserRole.MANAGER)`), testable via standard dependency injection, and requires no external libraries — built entirely on FastAPI's native `Depends()` system.

Roles are stored as a **string field** on the `User` model (`role: UserRole`), where `UserRole` is a Python `str` enum with values `admin`, `manager`, `member`. We removed the original `is_superuser` boolean to maintain a single source of truth. An Alembic migration handles the data transition: existing superusers become `admin`, all others default to `member`.

The **frontend** learns about user capabilities through the `role` field returned by `GET /api/v1/users/me`. A `usePermissions()` hook in `frontend/src/hooks/usePermissions.ts` derives boolean capabilities (`canListUsers`, `canCreateUser`, `canViewMetrics`, etc.) from the role string. Navigation items and route guards use these booleans to show/hide UI elements. Unauthorized direct URL access redirects to a dedicated **Access Denied** page rather than failing silently.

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
```

### Test Data / Seeding

The first superuser (configured via `FIRST_SUPERUSER` env var) is created with `role=admin` on startup. To test with different roles:

1. Login as admin
2. Create users via Admin panel, selecting the desired role
3. Or use the API: `POST /api/v1/users/` with `{"email": "...", "password": "...", "role": "manager"}`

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
# All backend tests (76 tests)
docker compose exec backend pytest

# RBAC tests only
docker compose exec backend pytest tests/api/routes/test_rbac.py -v

# Playwright e2e tests (13 tests)
docker compose run --rm playwright npx playwright test tests/admin.spec.ts
```

### Database Migrations

```bash
# Apply migrations (including RBAC role migration)
docker compose exec backend alembic upgrade head

# Create new migration after model changes
docker compose exec backend alembic revision --autogenerate -m "description"
```

---

## Task 2: Infrastructure — Ghost Blog on Hetzner

One-click script to deploy Ghost blog on Hetzner VPS with **no public SSH access**, only through Tailscale tunnel.

See full documentation: [`infrastructure/README.md`](./infrastructure/README.md)

```bash
export HETZNER_API_TOKEN="your-token"
export TAILSCALE_AUTH_KEY="tskey-auth-xxx"
./infrastructure/deploy-ghost.sh --domain myblog.com
```

**Security**: SSH port 22 blocked at Hetzner Firewall level + sshd bound to Tailscale interface only.

---

## AI Conversations Log

All AI interactions during development are documented in [`ai-conversations.md`](./ai-conversations.md).

---

<a href="https://github.com/fastapi/full-stack-fastapi-template/actions?query=workflow%3A%22Test+Docker+Compose%22" target="_blank"><img src="https://github.com/fastapi/full-stack-fastapi-template/workflows/Test%20Docker%20Compose/badge.svg" alt="Test Docker Compose"></a>
<a href="https://github.com/fastapi/full-stack-fastapi-template/actions?query=workflow%3A%22Test+Backend%22" target="_blank"><img src="https://github.com/fastapi/full-stack-fastapi-template/workflows/Test%20Backend/badge.svg" alt="Test Backend"></a>
<a href="https://coverage-badge.samuelcolvin.workers.dev/redirect/fastapi/full-stack-fastapi-template" target="_blank"><img src="https://coverage-badge.samuelcolvin.workers.dev/fastapi/full-stack-fastapi-template.svg" alt="Coverage"></a>

## Technology Stack and Features

- ⚡ [**FastAPI**](https://fastapi.tiangolo.com) for the Python backend API.
  - 🧰 [SQLModel](https://sqlmodel.tiangolo.com) for the Python SQL database interactions (ORM).
  - 🔍 [Pydantic](https://docs.pydantic.dev), used by FastAPI, for the data validation and settings management.
  - 💾 [PostgreSQL](https://www.postgresql.org) as the SQL database.
- 🚀 [React](https://react.dev) for the frontend.
  - 💃 Using TypeScript, hooks, [Vite](https://vitejs.dev), and other parts of a modern frontend stack.
  - 🎨 [Tailwind CSS](https://tailwindcss.com) and [shadcn/ui](https://ui.shadcn.com) for the frontend components.
  - 🤖 An automatically generated frontend client.
  - 🧪 [Playwright](https://playwright.dev) for End-to-End testing.
  - 🦇 Dark mode support.
- 🐋 [Docker Compose](https://www.docker.com) for development and production.
- 🔒 Secure password hashing by default.
- 🔑 JWT (JSON Web Token) authentication.
- 📫 Email based password recovery.
- 📬 [Mailcatcher](https://mailcatcher.me) for local email testing during development.
- ✅ Tests with [Pytest](https://pytest.org).
- 📞 [Traefik](https://traefik.io) as a reverse proxy / load balancer.
- 🚢 Deployment instructions using Docker Compose, including how to set up a frontend Traefik proxy to handle automatic HTTPS certificates.
- 🏭 CI (continuous integration) and CD (continuous deployment) based on GitHub Actions.

### Dashboard Login

[![API docs](img/login.png)](https://github.com/fastapi/full-stack-fastapi-template)

### Dashboard - Admin

[![API docs](img/dashboard.png)](https://github.com/fastapi/full-stack-fastapi-template)

### Dashboard - Items

[![API docs](img/dashboard-items.png)](https://github.com/fastapi/full-stack-fastapi-template)

### Dashboard - Dark Mode

[![API docs](img/dashboard-dark.png)](https://github.com/fastapi/full-stack-fastapi-template)

### Interactive API Documentation

[![API docs](img/docs.png)](https://github.com/fastapi/full-stack-fastapi-template)

## How To Use It

You can **just fork or clone** this repository and use it as is.

✨ It just works. ✨

### How to Use a Private Repository

If you want to have a private repository, GitHub won't allow you to simply fork it as it doesn't allow changing the visibility of forks.

But you can do the following:

- Create a new GitHub repo, for example `my-full-stack`.
- Clone this repository manually, set the name with the name of the project you want to use, for example `my-full-stack`:

```bash
git clone git@github.com:fastapi/full-stack-fastapi-template.git my-full-stack
```

- Enter into the new directory:

```bash
cd my-full-stack
```

- Set the new origin to your new repository, copy it from the GitHub interface, for example:

```bash
git remote set-url origin git@github.com:octocat/my-full-stack.git
```

- Add this repo as another "remote" to allow you to get updates later:

```bash
git remote add upstream git@github.com:fastapi/full-stack-fastapi-template.git
```

- Push the code to your new repository:

```bash
git push -u origin master
```

### Update From the Original Template

After cloning the repository, and after doing changes, you might want to get the latest changes from this original template.

- Make sure you added the original repository as a remote, you can check it with:

```bash
git remote -v

origin    git@github.com:octocat/my-full-stack.git (fetch)
origin    git@github.com:octocat/my-full-stack.git (push)
upstream    git@github.com:fastapi/full-stack-fastapi-template.git (fetch)
upstream    git@github.com:fastapi/full-stack-fastapi-template.git (push)
```

- Pull the latest changes without merging:

```bash
git pull --no-commit upstream master
```

This will download the latest changes from this template without committing them, that way you can check everything is right before committing.

- If there are conflicts, solve them in your editor.

- Once you are done, commit the changes:

```bash
git merge --continue
```

### Configure

You can then update configs in the `.env` files to customize your configurations.

Before deploying it, make sure you change at least the values for:

- `SECRET_KEY`
- `FIRST_SUPERUSER_PASSWORD`
- `POSTGRES_PASSWORD`

You can (and should) pass these as environment variables from secrets.

Read the [deployment.md](./deployment.md) docs for more details.

### Generate Secret Keys

Some environment variables in the `.env` file have a default value of `changethis`.

You have to change them with a secret key, to generate secret keys you can run the following command:

```bash
python -c "import secrets; print(secrets.token_urlsafe(32))"
```

Copy the content and use that as password / secret key. And run that again to generate another secure key.

## How To Use It - Alternative With Copier

This repository also supports generating a new project using [Copier](https://copier.readthedocs.io).

It will copy all the files, ask you configuration questions, and update the `.env` files with your answers.

### Install Copier

You can install Copier with:

```bash
pip install copier
```

Or better, if you have [`pipx`](https://pipx.pypa.io/), you can run it with:

```bash
pipx install copier
```

**Note**: If you have `pipx`, installing copier is optional, you could run it directly.

### Generate a Project With Copier

Decide a name for your new project's directory, you will use it below. For example, `my-awesome-project`.

Go to the directory that will be the parent of your project, and run the command with your project's name:

```bash
copier copy https://github.com/fastapi/full-stack-fastapi-template my-awesome-project --trust
```

If you have `pipx` and you didn't install `copier`, you can run it directly:

```bash
pipx run copier copy https://github.com/fastapi/full-stack-fastapi-template my-awesome-project --trust
```

**Note** the `--trust` option is necessary to be able to execute a [post-creation script](https://github.com/fastapi/full-stack-fastapi-template/blob/master/.copier/update_dotenv.py) that updates your `.env` files.

### Input Variables

Copier will ask you for some data, you might want to have at hand before generating the project.

But don't worry, you can just update any of that in the `.env` files afterwards.

The input variables, with their default values (some auto generated) are:

- `project_name`: (default: `"FastAPI Project"`) The name of the project, shown to API users (in .env).
- `stack_name`: (default: `"fastapi-project"`) The name of the stack used for Docker Compose labels and project name (no spaces, no periods) (in .env).
- `secret_key`: (default: `"changethis"`) The secret key for the project, used for security, stored in .env, you can generate one with the method above.
- `first_superuser`: (default: `"admin@example.com"`) The email of the first superuser (in .env).
- `first_superuser_password`: (default: `"changethis"`) The password of the first superuser (in .env).
- `smtp_host`: (default: "") The SMTP server host to send emails, you can set it later in .env.
- `smtp_user`: (default: "") The SMTP server user to send emails, you can set it later in .env.
- `smtp_password`: (default: "") The SMTP server password to send emails, you can set it later in .env.
- `emails_from_email`: (default: `"info@example.com"`) The email account to send emails from, you can set it later in .env.
- `postgres_password`: (default: `"changethis"`) The password for the PostgreSQL database, stored in .env, you can generate one with the method above.
- `sentry_dsn`: (default: "") The DSN for Sentry, if you are using it, you can set it later in .env.

## Backend Development

Backend docs: [backend/README.md](./backend/README.md).

## Frontend Development

Frontend docs: [frontend/README.md](./frontend/README.md).

## Deployment

Deployment docs: [deployment.md](./deployment.md).

## Development

General development docs: [development.md](./development.md).

This includes using Docker Compose, custom local domains, `.env` configurations, etc.

## Release Notes

Check the file [release-notes.md](./release-notes.md).

## License

The Full Stack FastAPI Template is licensed under the terms of the MIT license.
