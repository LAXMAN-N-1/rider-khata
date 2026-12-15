# Rider Khata

Android income, spend, and target tracker for Zomato delivery partners.

## Project Structure

- `backend/` — FastAPI + SQLAlchemy 2.0 + Alembic + PostgreSQL 17 API
- `deploy/` — Docker Compose (`api`, `db`, `caddy`), Caddyfile, and daily `pg_dump` backup script
- `mobile/` — Flutter Android app (Dart 3 + Riverpod + GoRouter + Dio + OpenAPI-generated models)

## Phase 1: Local Backend Setup (without Docker)

### Prerequisites
- Python 3.12+ (or `uv`)
- PostgreSQL 16+ running locally

### 1. Create the PostgreSQL database and user

```bash
psql postgres -c "CREATE USER rider_khata WITH PASSWORD 'rider_khata_dev';"
psql postgres -c "CREATE DATABASE rider_khata OWNER rider_khata;"
psql postgres -c "CREATE DATABASE rider_khata_test OWNER rider_khata;"
```

### 2. Configure environment variables

```bash
cd backend
cp .env.example .env
# Edit .env with your DATABASE_URL and a random JWT_SECRET:
# openssl rand -hex 32
```

### 3. Install dependencies and run migrations

```bash
cd backend
uv venv .venv
source .venv/bin/activate
uv pip install -r requirements.txt
alembic upgrade head
```

### 4. Start the API server

```bash
uvicorn app.main:app --reload --port 8000
```

Open Swagger UI at [http://localhost:8000/docs](http://localhost:8000/docs).

### 5. Run tests

```bash
pytest
```

### 6. Admin password reset CLI

```bash
python scripts/reset_password.py --phone 9876543210
```

### 7. Regenerate Dart OpenAPI models (after backend schema changes)

```bash
cd backend
.venv/bin/python scripts/generate_dart_client.py
```

## Flutter Android App (`mobile/`)

```bash
cd mobile
flutter pub get
flutter analyze
flutter test

# Run on Android emulator (defaults to http://10.0.2.2:8000):
flutter run

# Or run on a physical Android phone over USB:
adb reverse tcp:8000 tcp:8000
flutter run --dart-define=API_BASE_URL=http://127.0.0.1:8000
```

## Production Deployment (Docker Compose + Caddy)

```bash
cd deploy
cp .env.example .env
# Fill in DOMAIN, POSTGRES_PASSWORD, and JWT_SECRET in deploy/.env
docker compose up -d --build
```

Caddy automatically provisions HTTPS certificates for `DOMAIN` and forwards traffic to `api:8000`. PostgreSQL is kept internal to the Docker network.
