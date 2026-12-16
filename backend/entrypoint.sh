#!/bin/sh
set -e

# Run migrations once before starting the single API worker.
echo "Running database migrations..."
alembic upgrade head

echo "Starting Rider Khata API..."
exec gunicorn app.main:app \
    --worker-class uvicorn.workers.UvicornWorker \
    --workers "${WEB_CONCURRENCY:-1}" \
    --bind "0.0.0.0:${PORT:-8000}" \
    --forwarded-allow-ips "${FORWARDED_ALLOW_IPS:-127.0.0.1}" \
    --access-logfile - \
    --error-logfile -
