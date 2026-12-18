#!/bin/bash
# Restore the campus MySQL database from a backup in S3. Run on the k3s server (kubectl + aws).
#
# usage:
#   restore.sh list                 show available backups
#   restore.sh latest               restore the newest backup
#   restore.sh <s3-uri | file.gz>   restore a specific backup
#
# WARNING: replaces the current contents of the campus database.
set -euo pipefail

BUCKET="${BACKUP_BUCKET:-dv-madiyar-tokbergen-0814-backups}"
NS="${NS:-campus}"
AWS="${AWS:-aws}"
command -v "$AWS" >/dev/null || AWS=/snap/bin/aws

usage() { sed -n '2,9p' "$0" | sed 's/^# \{0,1\}//'; exit 2; }
die() { echo "ERROR: $*" >&2; exit 1; }

arg="${1:-}"
[ -n "$arg" ] || usage
case "$arg" in -h|--help) usage ;; esac

if [ "$arg" = "list" ]; then
  "$AWS" s3 ls "s3://$BUCKET/mysql/" | sort
  exit 0
fi

if [ "$arg" = "latest" ]; then
  name=$("$AWS" s3 ls "s3://$BUCKET/mysql/" | sort | tail -n1 | awk '{print $4}')
  [ -n "$name" ] || die "no backups in s3://$BUCKET/mysql/"
  arg="s3://$BUCKET/mysql/$name"
fi

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
case "$arg" in
  s3://*) "$AWS" s3 cp "$arg" "$tmp/dump.sql.gz" --only-show-errors ;;
  *) [ -f "$arg" ] || die "file not found: $arg"; cp "$arg" "$tmp/dump.sql.gz" ;;
esac
gzip -t "$tmp/dump.sql.gz" || die "backup is corrupt"

echo "restoring $arg into $NS/mysql-0 ..."
gunzip -c "$tmp/dump.sql.gz" | kubectl -n "$NS" exec -i mysql-0 -c mysql -- \
  sh -c 'mysql --protocol=socket -uroot -p"$MYSQL_ROOT_PASSWORD"'
echo "restore done. rows in campus.items:"
kubectl -n "$NS" exec mysql-0 -c mysql -- \
  sh -c 'mysql --protocol=socket -uroot -p"$MYSQL_ROOT_PASSWORD" -N -e "SELECT COUNT(*) FROM campus.items"'
