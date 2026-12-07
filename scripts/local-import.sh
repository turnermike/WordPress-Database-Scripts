#!/bin/bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
WP_CONFIG="$PROJECT_ROOT/wp-config.php"
SQL_FILE="$PROJECT_ROOT/latest.sql"

if [ "$#" -ne 0 ]; then
  echo "This script imports only $SQL_FILE; do not pass an SQL file argument." >&2
  exit 1
fi

if [ ! -f "$SQL_FILE" ]; then
  echo "SQL file not found: $SQL_FILE" >&2
  exit 1
fi

if [ ! -f "$WP_CONFIG" ]; then
  echo "wp-config.php not found: $WP_CONFIG" >&2
  exit 1
fi

if ! command -v mysql >/dev/null 2>&1; then
  echo "mysql client is not installed or not on PATH." >&2
  exit 1
fi

GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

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
MYSQL_CNF="$TMP_CNF_DIR/import.cnf"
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

MYSQL_CONN=(--defaults-extra-file="$MYSQL_CNF" --default-character-set=utf8mb4)
if [ -n "$DB_SOCKET" ]; then
  MYSQL_CONN+=(--socket="$DB_SOCKET")
else
  MYSQL_CONN+=(-h "$DB_HOSTNAME")
  if [ -n "$DB_PORT" ]; then
    MYSQL_CONN+=(-P "$DB_PORT")
  fi
fi

echo -e "${YELLOW}-------------------------------------------------${NC}"
echo -e "${YELLOW}Importing SQL file:${NC} $SQL_FILE"
echo -e "${YELLOW}Target database:${NC} $DB_NAME @ $DB_HOST"

mysql "${MYSQL_CONN[@]}" "$DB_NAME" < "$SQL_FILE"

echo -e "${GREEN}Import complete${NC}"
echo -e "${YELLOW}-------------------------------------------------${NC}"
