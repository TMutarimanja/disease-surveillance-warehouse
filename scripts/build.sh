#!/usr/bin/env bash
# Build the warehouse end to end. Uses standard libpq env vars
# (PGHOST, PGPORT, PGUSER, PGDATABASE); defaults to database "surveillance".
set -euo pipefail
cd "$(dirname "$0")/.."
export PGDATABASE="${PGDATABASE:-surveillance}"

[ -f data/raw/nndss_weekly.csv ] || python3 scripts/01_extract.py

for f in sql/0*.sql; do
  echo "== $f"
  psql -v ON_ERROR_STOP=1 -q -f "$f"
done
