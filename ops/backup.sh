#!/bin/bash
# MySQL backup: dump -> gzip -> verify -> upload to S3 (expires after 7 days by S3 lifecycle).
# Runs inside the mysql-backup CronJob (k8s/database/backup-cronjob.yaml, "15 5 * * *" UTC),
# or by hand on the k3s server:  sudo ops/backup.sh now
#
# usage:
#   backup.sh dump   <dir>   dump DB_NAME from MYSQL_HOST as MYSQL_USER into <dir> (mysql image)
#   backup.sh upload <dir>   upload the dump in <dir> to s3://$BACKUP_BUCKET/mysql/ (aws-cli image)
#   backup.sh now            trigger the CronJob once right now and wait for it (on the server)
set -euo pipefail

usage() {
  sed -n '2,10p' "$0" | sed 's/^# \{0,1\}//'
  exit 2
}

die() { echo "ERROR: $*" >&2; exit 1; }
log() { echo "[backup $(date -u +%FT%TZ)] $*"; }

cmd="${1:-}"
case "$cmd" in
  dump)
    dir="${2:-}"; [ -n "$dir" ] || usage
    : "${MYSQL_HOST:?MYSQL_HOST is required}" "${MYSQL_USER:?MYSQL_USER is required}"
    : "${MYSQL_PASSWORD:?MYSQL_PASSWORD is required}" "${DB_NAME:=campus}"
    mkdir -p "$dir"
    file="$dir/${DB_NAME}-$(date -u +%Y%m%dT%H%M%SZ).sql.gz"
    log "dumping $DB_NAME from $MYSQL_HOST"
    MYSQL_PWD="$MYSQL_PASSWORD" mysqldump -h "$MYSQL_HOST" -u "$MYSQL_USER" \
      --single-transaction --no-tablespaces --set-gtid-purged=OFF --triggers \
      --databases "$DB_NAME" | gzip -9 > "$file"
    gzip -t "$file" || die "backup file is corrupt: $file"
    [ "$(stat -c %s "$file")" -gt 200 ] || die "backup file is suspiciously small: $file"
    log "ok: $file ($(stat -c %s "$file") bytes)"
    ;;
  upload)
    dir="${2:-}"; [ -n "$dir" ] || usage
    : "${BACKUP_BUCKET:?BACKUP_BUCKET is required}"
    file=$(ls -1t "$dir"/*.sql.gz 2>/dev/null | head -n1) || true
    [ -n "$file" ] || die "no dump found in $dir"
    log "uploading $(basename "$file") to s3://$BACKUP_BUCKET/mysql/"
    aws s3 cp "$file" "s3://$BACKUP_BUCKET/mysql/$(basename "$file")" --only-show-errors
    aws s3 ls "s3://$BACKUP_BUCKET/mysql/$(basename "$file")" >/dev/null || die "upload not found in S3"
    log "ok: s3://$BACKUP_BUCKET/mysql/$(basename "$file")"
    ;;
  now)
    job="mysql-backup-manual-$(date -u +%H%M%S)"
    kubectl -n campus create job "$job" --from=cronjob/mysql-backup
    kubectl -n campus wait --for=condition=complete "job/$job" --timeout=300s \
      || { kubectl -n campus logs "job/$job" --all-containers || true; die "backup job $job failed"; }
    kubectl -n campus logs "job/$job" --all-containers
    ;;
  -h|--help|"") usage ;;
  *) echo "unknown command: $cmd" >&2; usage ;;
esac
