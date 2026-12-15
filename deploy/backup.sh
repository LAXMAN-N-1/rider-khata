#!/usr/bin/env bash
set -euo pipefail

# Daily encrypted PostgreSQL backup script for Rider Khata.
# Configure cron: 0 3 * * * /opt/rider-khata/deploy/backup.sh >> /var/log/rider-khata-backup.log 2>&1

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ENV_FILE="${SCRIPT_DIR}/.env"
if [[ -f "${ENV_FILE}" ]]; then
  set -a
  # shellcheck disable=SC1090
  source "${ENV_FILE}"
  set +a
fi

BACKUP_DIR="${BACKUP_DIR:-/var/backups/rider-khata}"
RETENTION_DAYS="${RETENTION_DAYS:-14}"
POSTGRES_USER="${POSTGRES_USER:-rider_khata}"
POSTGRES_DB="${POSTGRES_DB:-rider_khata}"
TIMESTAMP="$(date +%Y%m%d_%H%M%S)"
RAW_OUT="${BACKUP_DIR}/rider_khata_${TIMESTAMP}.sql.gz"
FINAL_OUT="${RAW_OUT}"

mkdir -p "${BACKUP_DIR}"

if [[ -n "${DATABASE_URL:-}" ]]; then
  # Dump external PostgreSQL (e.g., Neon) using standard postgresql:// URI
  PG_URI="${DATABASE_URL/postgresql+psycopg:\/\//postgresql://}"
  pg_dump "${PG_URI}" | gzip > "${RAW_OUT}"
else
  docker compose -f "${SCRIPT_DIR}/docker-compose.yml" exec -T db \
    pg_dump -U "${POSTGRES_USER}" "${POSTGRES_DB}" | gzip > "${RAW_OUT}"
fi

if [[ -n "${BACKUP_PASSPHRASE:-}" ]]; then
  FINAL_OUT="${RAW_OUT}.gpg"
  gpg --batch --yes --symmetric --cipher-algo AES256 \
    --passphrase "${BACKUP_PASSPHRASE}" \
    -o "${FINAL_OUT}" "${RAW_OUT}"
  rm -f "${RAW_OUT}"
fi

# Prune local backups older than RETENTION_DAYS
find "${BACKUP_DIR}" -name "rider_khata_*.sql.gz*" -type f -mtime +"${RETENTION_DAYS}" -delete

# Optional remote upload (configure either S3_BUCKET or RCLONE_REMOTE in deploy/.env)
if [[ -n "${S3_BUCKET:-}" ]] && command -v aws >/dev/null 2>&1; then
  aws s3 cp "${FINAL_OUT}" "s3://${S3_BUCKET}/rider-khata/"
elif [[ -n "${RCLONE_REMOTE:-}" ]] && command -v rclone >/dev/null 2>&1; then
  rclone copy "${FINAL_OUT}" "${RCLONE_REMOTE}:rider-khata-backups/"
  rclone delete --min-age "${RETENTION_DAYS}d" "${RCLONE_REMOTE}:rider-khata-backups/"
fi

echo "Backup completed: ${FINAL_OUT}"
