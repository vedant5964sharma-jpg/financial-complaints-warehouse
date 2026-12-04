#!/usr/bin/env bash
set -euo pipefail
if [[ $# -ne 1 ]]; then
    echo "Usage: ./load.sh path/to/normalized.csv" >&2
    exit 2
fi
: "${DATABASE_URL:?Set DATABASE_URL to your PostgreSQL connection string}"
project_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
psql "$DATABASE_URL" -X -v ON_ERROR_STOP=1 -v "source=$(basename -- "$1")" \
    -f "$project_dir/sql/load.sql" < "$1"
