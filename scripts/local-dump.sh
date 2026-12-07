#!/bin/bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
WP_CONFIG="$PROJECT_ROOT/wp-config.php"

if [ ! -f "$WP_CONFIG" ]; then
  echo "wp-config.php not found: $WP_CONFIG" >&2
  exit 1
fi

if ! command -v mysqldump >/dev/null 2>&1; then
  echo "mysqldump is not installed or not on PATH." >&2
  exit 1
fi

read_wp_define() {
  grep -m 1 -E "^[[:space:]]*define\([[:space:]]*'$1'" "$WP_CONFIG" | cut -d"'" -f4
}

DB_NAME="$(read_wp_define DB_NAME)"
DB_USER="$(read_wp_define DB_USER)"
DB_PASSWORD="$(read_wp_define DB_PASSWORD)"
DB_HOST="$(read_wp_define DB_HOST)"
DB_HOSTNAME="${DB_HOST%%:*}"
DB_PORT=""
if [[ "$DB_HOST" == *:* ]]; then
  DB_PORT="${DB_HOST#*:}"
fi

if [ -z "$DB_NAME" ] || [ -z "$DB_USER" ] || [ -z "$DB_HOSTNAME" ]; then
  echo "Could not read DB_NAME, DB_USER, or DB_HOST from $WP_CONFIG" >&2
  exit 1
fi

TMP_CNF_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_CNF_DIR"' EXIT
MYSQL_CNF="$TMP_CNF_DIR/dump.cnf"
{
  echo "[client]"
  echo "user=${DB_USER}"
  echo "password=\"${DB_PASSWORD}\""
} > "$MYSQL_CNF"
chmod 600 "$MYSQL_CNF"

# Local runs each site's MySQL on its own Unix socket, so find the one that serves DB_NAME
DB_SOCKET=""
if [ "$DB_HOSTNAME" = "localhost" ] && [ -z "$DB_PORT" ]; then
  for socket in "$HOME"/Library/Application\ Support/Local/run/*/mysql/mysqld.sock; do
    [ -S "$socket" ] || continue
    if mysql --defaults-extra-file="$MYSQL_CNF" --socket="$socket" -N -e "SHOW DATABASES LIKE '$DB_NAME';" 2>/dev/null | grep -qx "$DB_NAME"; then
      DB_SOCKET="$socket"
      break
    fi
  done
  if [ -z "$DB_SOCKET" ]; then
    echo "No Local MySQL socket serves database '$DB_NAME'" >&2
    exit 1
  fi
fi

MYSQLDUMP_CONN=(--defaults-extra-file="$MYSQL_CNF")
if [ -n "$DB_SOCKET" ]; then
  MYSQLDUMP_CONN+=(--socket="$DB_SOCKET")
else
  MYSQLDUMP_CONN+=(-h "$DB_HOSTNAME")
  if [ -n "$DB_PORT" ]; then
    MYSQLDUMP_CONN+=(-P "$DB_PORT")
  fi
fi

GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

echo -e "${YELLOW}-------------------------------------------------${NC}"
echo -e "${YELLOW}Begin Database Dump${NC}"

DUMP_FILE="$PROJECT_ROOT/latest.sql"
echo "Dumping to: $DUMP_FILE"

cd "$PROJECT_ROOT"
mysqldump "${MYSQLDUMP_CONN[@]}" --single-transaction --routines --triggers --no-tablespaces "$DB_NAME" > "$TMP_CNF_DIR/latest.sql"
mv "$TMP_CNF_DIR/latest.sql" "$DUMP_FILE"
echo -e "${GREEN}Dump complete${NC}"

echo -e "${YELLOW}-------------------------------------------------${NC}"

