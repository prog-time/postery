# CI/CD Rules

> **Context:** Read this file before shipping any change to a production or staging server, or before modifying the deployment process.
> **Version:** 1.0

---

## 1. Core Principle

GitHub Actions CI is configured and runs automatically on every `push` and `pull_request`. The workflow is defined in `.github/workflows/ci.yml`. **Deployment remains fully manual** — CI covers code quality checks only, with no deploy stages.

All CI jobs run independently and in parallel (no `needs:` chains). Three jobs are blocking (a failure prevents merge); five jobs are non-blocking (`continue-on-error: true`) while the codebase catches up to stricter standards.

---

## 2. CI Pipeline

Workflow file: `.github/workflows/ci.yml`
Triggers: `push`, `pull_request`

### 2.1 Blocking jobs (must pass before merge)

| Job | Tool | What it checks |
|-----|------|----------------|
| `smoke` | `python -c "import main"` | App starts without import errors (Python 3.11, fake SECRET_KEY) |
| `pytest` | pytest 3.11 | Full test suite in `tests/` with `requirements.txt` installed |
| `gitleaks` | gitleaks 8.18.4 | No secrets committed (`fetch-depth: 0`, `--redact`) |

### 2.2 Non-blocking jobs (`continue-on-error: true`)

| Job | Tool | TODO to make blocking |
|-----|------|----------------------|
| `ruff` | ruff (`line-length=100`, E/F/W) | After lint cleanup (47 existing violations) |
| `mypy` | mypy (`ignore_missing_imports`) | After type annotations added, use `--strict` |
| `pip-audit` | pip-audit 2.7.3 | After CVE triage in `requirements.txt` |
| `shellcheck` | shellcheck `--severity=warning` | `start.sh`, `create_superadmin.sh` |
| `hadolint` | hadolint | `Dockerfile` (DL3008, DL3015 ignored) |

### 2.3 Linter configuration

`pyproject.toml` at project root contains minimal config:
- `[tool.ruff]`: `line-length = 100`, `select = ["E", "F", "W"]`
- `[tool.mypy]`: `ignore_missing_imports = true`

---

## 3. Deployment Processes

### 3.1 Docker (recommended for self-host, production)

Three-command deployment on any machine with Docker and Docker Compose:

```bash
git clone https://github.com/prog-time/postery.git
cp .env.example .env
# Set SECRET_KEY and optionally INITIAL_ADMIN_* in .env
docker compose up -d
```

Update to a new version:

```bash
git pull
docker compose up -d --build
```

**Rules for Docker deployment:**
- `./data/` is bind-mounted into the container — all persistent data lives there on the host
- The worker runs in the same process as FastAPI (via `lifespan asyncio.create_task`) — do not split into a separate `worker` service (SQLite single-writer constraint; on PostgreSQL the constraint relaxes but the deployment shape stays the same)
- Both SQLite and PostgreSQL drivers (`aiosqlite`, `psycopg2-binary`) ship in the default image; switch via `DATABASE_URL` in `.env`. Postgres server itself is not bundled — point at an external instance.
- Heroku-style `postgres://` URLs are auto-normalized to `postgresql://` in `app/database.py` (SQLAlchemy 2.x rejects the legacy scheme).
- `restart: unless-stopped` handles process crashes and server reboots automatically
- Healthcheck: `curl -fsS http://localhost:8000/health` — container reaches `healthy` status ~30 s after start
- `SECRET_KEY` must be set before first start; changing it later makes all DB-encrypted tokens unreadable
- `INITIAL_ADMIN_USERNAME` / `INITIAL_ADMIN_PASSWORD` set the first admin's credentials on first start with empty DB; if unset, `admin/admin` is created (change immediately via `/admin` or `python create_superadmin.py`)

### 3.2 Local development (start.sh)

`start.sh` is for local development only and is not included in the Docker image (excluded via `.dockerignore`).

```bash
pip install -r requirements.txt
./start.sh
```

**Rules for local deployment:**
- Always run `pip install -r requirements.txt` after pulling new changes
- Never restart the app without verifying the new code starts without import errors
- The background worker starts automatically via the `lifespan` context in `main.py` — no separate process needed

---

## 4. Pre-Deployment Checklist

Before deploying to any non-development environment, verify:

**Docker:**
- [ ] `SECRET_KEY` in `.env` is set to a strong random value (never the default placeholder)
- [ ] `INITIAL_ADMIN_USERNAME` and `INITIAL_ADMIN_PASSWORD` are set, or admin password changed after first start
- [ ] `./data/` volume is bind-mounted correctly in `docker-compose.yml`
- [ ] Healthcheck passes (`docker compose ps` shows `healthy` status)
- [ ] `docker compose logs` shows no startup errors

**Local (start.sh):**
- [ ] `SECRET_KEY` in `.env` is changed from the default
- [ ] Default `admin` / `admin` credentials have been changed via `create_superadmin.py`
- [ ] `data/` directory exists and is writable (for `admin.db` and uploaded images)
- [ ] `requirements.txt` is up to date with all new dependencies
- [ ] No debug code or print statements are present in application code
- [ ] Migrations in `_migrate()` are compatible with the production database schema

---

## 5. Database Migration Safety

Because there is no Alembic and no rollback mechanism, migrations are irreversible once applied:

- Only additive `ADD COLUMN` migrations are safe to apply in production
- Never `DROP COLUMN`, `RENAME COLUMN`, or `RENAME TABLE` via `_migrate()`
- If a destructive change is needed, it must be done manually with a backup first
- Back up `data/admin.db` before any deployment that includes schema changes

---

## 6. AI-Specific CI/CD Rules

When an AI agent proposes pipeline changes:
- Never commit pipeline changes that skip tests
- Never hardcode secrets in pipeline YAML — use environment variables or secrets management
- Never push directly to `main` or `master` branches
- Always validate YAML syntax before committing

---

## Checklist

- [ ] `SECRET_KEY` changed from default before deployment
- [ ] Default admin credentials changed
- [ ] `data/` directory exists and is writable
- [ ] `pip install -r requirements.txt` run after pull
- [ ] Database backed up before schema-changing deployment
- [ ] No debug code committed
- [ ] Future CI/CD pipeline must pass tests before deploying
