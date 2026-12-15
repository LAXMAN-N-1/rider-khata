#!/usr/bin/env bash
set -euo pipefail

# Daily PostgreSQL backup script for Rider Khata.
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
OUT_FILE="${BACKUP_DIR}/rider_khata_${TIMESTAMP}.sql.gz"

mkdir -p "${BACKUP_DIR}"

docker compose -f "${SCRIPT_DIR}/docker-compose.yml" exec -T db \
  pg_dump -U "${POSTGRES_USER}" "${POSTGRES_DB}" | gzip > "${OUT_FILE}"

# Prune local backups older than RETENTION_DAYS
find "${BACKUP_DIR}" -name "rider_khata_*.sql.gz" -type f -mtime +"${RETENTION_DAYS}" -delete

# Optional remote upload (configure either S3_BUCKET or RCLONE_REMOTE in deploy/.env)
if [[ -n "${S3_BUCKET:-}" ]] && command -v aws >/dev/null 2>&1; then
  aws s3 cp "${OUT_FILE}" "s3://${S3_BUCKET}/rider-khata/"
elif [[ -n "${RCLONE_REMOTE:-}" ]] && command -v rclone >/dev/null 2>&1; then
  rclone copy "${OUT_FILE}" "${RCLONE_REMOTE}:rider-khata-backups/"
  rclone delete --min-age "${RETENTION_DAYS}d" "${RCLONE_REMOTE}:rider-khata-backups/"
fi

echo "Backup completed: ${OUT_FILE}"
