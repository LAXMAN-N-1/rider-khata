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
cd backend
.venv/bin/ruff check app tests scripts
.venv/bin/pytest -v
```

### 6. Fuel & Mileage Tracker (v1.1.0)

- **Schema migration:** `backend/alembic/versions/0006_fuel_and_vehicles.py` adds `vehicles`, `fuel_logs`, and `odometer_readings` (with `'My bike'` seeded per user).
- **Endpoints:** `GET/PUT /api/v1/vehicle`, `GET/POST/PUT/DELETE /api/v1/fuel-logs`, `POST /api/v1/fuel-logs/{id}/confirm`, `POST /api/v1/fuel-logs/{id}/restore`, `GET /api/v1/fuel/summary`, `GET /api/v1/fuel/mileage`, `GET /api/v1/fuel/estimate`, `GET/POST /api/v1/odometer-readings`.
- **Sync:** Creating, editing, soft-deleting, or restoring a fuel fill updates its linked `Petrol` spend row in the same DB transaction (`spend_entry_id` <-> `fuel_log_id`), works offline via the Drift queue, and feeds PDF exports + smart insights.

### 7. Orders, Daily Tally & One-Source-of-Truth Metrics (v1.2.0)

- **Schema migration:** `backend/alembic/versions/0007_orders_duty_and_categories.py` adds `orders`, duty/odometer columns (`odometer_start_km`, `odometer_end_km`, `duty_started_at`, `duty_ended_at`) on `income_entries`, `source` & `income_entry_id` on `odometer_readings`, deduplicates `quick_adds`, and upgrades category colors to the 20-color palette.
- **New endpoints:** `GET/POST/PUT/DELETE /api/v1/orders`, `POST /api/v1/orders/{id}/restore`, `POST /api/v1/duty/start`, `POST /api/v1/duty/end`, `GET /api/v1/days`, `GET /api/v1/days/{date}`, `POST /api/v1/days/{date}/resolve-missing`, `GET /api/v1/home`, and `GET /api/v1/fuel/unlinked`.
- **Unified accuracy:** Server-side `day_metrics` & `period_metrics` power Home (`Today|Week|Month` + `Profit|Earned`), Earnings (`Day|Week|Month` with live orders vs Zomato tally & dead km), Fuel (`petrol_bought` reconciled with spends, 2-full-fill calibration gate, odometer-interval allocation), and PDF/CSV exports.
- **Categories & Quick Adds:** 20-color unique palette, 42 icons, 24 suggested categories (`GET /api/v1/app/config`), keyword auto-suggestion, frequency-sorted chips, and Petrol quick-add optional odometer prompt.

### 8. Admin password reset CLI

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

## Free Cloud Hosting + Free OTA Updates (Render + Neon + GitHub Releases)

You can run the full backend, Postgres DB, and OTA app updates for **$0/month**:

1. **Deploy the backend on Render Free (Docker Blueprint):**
   - Connect `LAXMAN-N-1/rider-khata` in Render (`render.yaml` is at the repo root).
   - Fill `DATABASE_URL` (Neon `-pooler` URL) and `DIRECT_DATABASE_URL` (Neon direct URL).
   - Render builds `backend/Dockerfile`, binds dynamically to `${PORT:-8000}`, and serves HTTPS at `https://<your-service>.onrender.com`.
   - Point free UptimeRobot at `https://<your-service>.onrender.com/health` every 14 minutes (keeps Render awake without waking Neon compute).
2. **One-time signing keystore + GitHub Actions secrets:**
   - Generate your keystore (`keytool ...`) and add 4 repository **Secrets** (`ANDROID_KEYSTORE_BASE64`, `ANDROID_STORE_PASSWORD`, `ANDROID_KEY_PASSWORD`, `ANDROID_KEY_ALIAS`) plus 1 repository **Variable** (`API_BASE_URL=https://<your-service>.onrender.com`).
3. **Publish APKs directly from GitHub (`v*` tag):**
   - Run `git tag v1.0.0 && git push origin v1.0.0` (or trigger **Release Signed APK** in GitHub Actions).
   - GitHub builds and publishes `app-arm64-v8a-release.apk` at `https://github.com/LAXMAN-N-1/rider-khata/releases/latest/download/app-arm64-v8a-release.apk`.
4. **Push future updates without a USB cable:**
   - Tag `v1.0.1` -> GitHub publishes the new signed APK -> bump `APP_LATEST_VERSION=1.0.1` on Render.
   - Friends see **"Update available: v1.0.1"** inside Rider Khata and tap **Download Update**.

## iPhone / Safari Web App (PWA — \$0, No Cable)

- **Web target configured:** `mobile/web/` (`manifest.json`, iOS Home Screen meta tags, coral-peach PWA icons), web-safe `appDatabaseProvider` (`null` on `kIsWeb`), and web-safe `NotificationService`.
- **Auto-deploy workflow:** [deploy-web.yml](.github/workflows/deploy-web.yml) builds `flutter build web --release --base-href="/rider-khata/"` and publishes to GitHub Pages (`https://laxman-n-1.github.io/rider-khata/`).
- **One-time GitHub repo setting:** In **Settings -> Pages -> Build and deployment -> Source**, select **GitHub Actions**.
- **Install on iPhone:** Open `https://laxman-n-1.github.io/rider-khata/` in Safari -> tap **Share -> Add to Home Screen**.

## iOS Support (`mobile/ios/`)

- **Project configured:** Bundle ID `com.riderkhata.app`, opaque AppIcon set, `ITSAppUsesNonExemptEncryption=false`, `UNUserNotificationCenter` delegate in `AppDelegate.swift`, custom soft chime `mobile/ios/Runner/duty_chime.caf`, and Darwin notification support in `NotificationService`.
- **Update URL:** Set `IOS_URL` in Render env vars to your Apple **TestFlight** invite URL once enrolled in the Apple Developer Program (\$99/yr); iOS never prompts users to download `.apk` files.
- **Local macOS test (USB cable, free Apple ID, 7-day expiry):** Install Xcode from the Mac App Store (`sudo xcode-select --switch /Applications/Xcode.app/Contents/Developer`), run `cd mobile/ios && pod install`, then `flutter run --release --dart-define=API_BASE_URL=https://rider-khata-api.onrender.com`.

## Production Deployment (Docker Compose + Caddy)

```bash
cd deploy
cp .env.example .env
# Fill in DOMAIN, POSTGRES_PASSWORD, and JWT_SECRET in deploy/.env
docker compose up -d --build
```

Caddy automatically provisions HTTPS certificates for `DOMAIN` and forwards traffic to `api:8000`. PostgreSQL is kept internal to the Docker network.

### Neon Managed Postgres Deployment (Recommended)

When hosting Postgres on Neon instead of a container:

```bash
cd deploy
cp .env.example .env
# Set DOMAIN, DATABASE_URL (Neon -pooler URL), DIRECT_DATABASE_URL (Neon direct URL for Alembic/pg_dump),
# JWT_SECRET, APP_LATEST_VERSION, and APK_URL
# Optionally set SENTRY_DSN and BACKUP_PASSPHRASE
docker compose -f docker-compose.neon.yml up -d --build
```

Both Compose files run `alembic upgrade head` once (using `DIRECT_DATABASE_URL` when set) before starting the single Uvicorn worker (`--proxy-headers --forwarded-allow-ips='*'`). Note that `/health` returns `{"status":"ok"}` without querying Postgres (so UptimeRobot won't keep Neon compute awake); use `/health/db` when testing DB connectivity, and run `python scripts/purge_deleted.py --days 30` monthly via cron to clean old soft-deleted rows.

### Encrypted Backups & Restore Drill

```bash
# Daily GPG-encrypted backup (14-day retention):
cd deploy
BACKUP_PASSPHRASE='your-strong-passphrase' DATABASE_URL='postgresql://...' ./backup.sh

# Restore drill into a local scratch database to verify integrity:
gpg --batch --decrypt backups/rider_khata_YYYYMMDD_HHMMSS.sql.gz.gpg \
  | gunzip \
  | psql postgresql://postgres:postgres@localhost:5432/rider_khata_restore_check
```

## Android Release Signing & Distribution

1. Generate a release keystore (store a backup in **two** separate safe places):

```bash
keytool -genkey -v -keystore ~/rider-khata-release.jks -keyalg RSA -keysize 2048 -validity 10000 -alias riderkhata
```

2. Create `mobile/android/key.properties` (gitignored):

```properties
storePassword=YOUR_STORE_PASSWORD
keyPassword=YOUR_KEY_PASSWORD
keyAlias=riderkhata
storeFile=/Users/you/rider-khata-release.jks
```

3. Build split release APKs pointing at your HTTPS domain:

```bash
cd mobile
flutter build apk --release --split-per-abi \
  --dart-define=API_BASE_URL=https://api.yourdomain.com
```

> Tip: For &lt;50 friends, **Google Play Internal Testing** avoids Android Play Protect warnings and delivers seamless updates compared to manual APK sideloading.

## VPS Hardening & Monitoring Checklist

- Firewall (`ufw`): allow only ports `22`, `80`, `443`.
- Disable SSH password auth (SSH keys only) and enable `unattended-upgrades`.
- Configure UptimeRobot monitoring on `https://api.yourdomain.com/health` (does not wake Neon compute).
- Expect a ~15s cold-start on the first API call after 5 minutes of Neon idle (mobile `ApiClient` uses 15s timeouts).
- Configure `SENTRY_DSN` in `.env` for backend error tracking.
