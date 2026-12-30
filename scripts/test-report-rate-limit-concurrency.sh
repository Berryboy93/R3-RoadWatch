#!/usr/bin/env bash
set -Eeuo pipefail

: "${ROADWATCH_TEST_DATABASE_URL:?Set ROADWATCH_TEST_DATABASE_URL to the disposable local CI database URL.}"
DB_URL="$ROADWATCH_TEST_DATABASE_URL"

if ! command -v psql >/dev/null 2>&1; then
  echo "ERROR: psql is required (install the PostgreSQL client)." >&2
  exit 2
fi
if ! command -v python3 >/dev/null 2>&1; then
  echo "ERROR: python3 is required for the loopback-target safety check." >&2
  exit 2
fi

# Fail closed unless this is the expected disposable local Supabase database.
# Never accept a hosted URL or an unexpected local port/database.
python3 - "$DB_URL" <<'PY'
import sys
from urllib.parse import urlsplit

raw = sys.argv[1]
try:
    parsed = urlsplit(raw)
    valid = (
        parsed.scheme in ("postgres", "postgresql")
        and parsed.hostname in ("127.0.0.1", "localhost", "::1")
        and parsed.port == 54322
        and parsed.path == "/postgres"
        and parsed.username == "postgres"
        and not parsed.query
        and not parsed.fragment
    )
except ValueError:
    valid = False

if not valid:
    print(
        "REFUSED: concurrency tests require the disposable local "
        "postgres@127.0.0.1:54322/postgres database.",
        file=sys.stderr,
    )
    raise SystemExit(64)
PY

# Never print DB_URL; it contains the database password.
export PGCONNECT_TIMEOUT=15
USER_ID="$(python3 -c 'import uuid; print(uuid.uuid4())')"
TMP_DIR="$(mktemp -d "${TMPDIR:-/tmp}/roadwatch-rate-test.XXXXXX")"
chmod 0700 "$TMP_DIR"
declare -a worker_pids=()
workers_active=0

cleanup() {
  local status=$?
  trap - EXIT INT TERM

  # If interrupted during contention, stop all child sessions and wait for
  # them to exit before deleting the temporary auth user they reference.
  if [[ "$workers_active" -eq 1 ]]; then
    for pid in "${worker_pids[@]}"; do
      kill "$pid" 2>/dev/null || true
    done
    for pid in "${worker_pids[@]}"; do
      wait "$pid" 2>/dev/null || true
    done
  fi

  # psql variable expansion is reliable when SQL is read from stdin, not with
  # psql -c. The URL is local-only and is never printed.
  if ! psql "$DB_URL" -X -q -v ON_ERROR_STOP=1 -v uid="$USER_ID" \
    >/dev/null 2>&1 <<'SQL'
DELETE FROM auth.users WHERE id = :'uid'::uuid;
SQL
  then
    echo "ERROR: could not confirm cleanup of the temporary auth user." >&2
    if [[ "$status" -eq 0 ]]; then status=1; fi
  fi

  if [[ "$status" -eq 0 ]]; then
    rm -rf -- "$TMP_DIR"
  else
    echo "Worker logs preserved at: $TMP_DIR" >&2
  fi
  exit "$status"
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

printf 'Creating isolated concurrency fixture user.\n'
psql "$DB_URL" -X -q -v ON_ERROR_STOP=1 -v uid="$USER_ID" \
  >/dev/null <<'SQL'
INSERT INTO auth.users (id, email)
VALUES (:'uid'::uuid, 'roadwatch-rate-' || :'uid' || '@example.test');
SQL

worker_count=16
workers_active=1
printf 'Launching %s independent authenticated PostgreSQL sessions.\n' "$worker_count"
for ((i = 1; i <= worker_count; i++)); do
  # Track the psql process itself (not a wrapper subshell), so interruption
  # cleanup can terminate every active database session deterministically.
  psql "$DB_URL" -X -q -v ON_ERROR_STOP=1 -v uid="$USER_ID" -v n="$i" \
    >"$TMP_DIR/worker-$i.log" 2>&1 <<'SQL' &
BEGIN;
SET LOCAL lock_timeout = '90s';
SET LOCAL statement_timeout = '120s';
SET LOCAL ROLE authenticated;
SELECT pg_catalog.set_config('request.jwt.claim.sub', :'uid', true);
-- Align independent sessions at the insert boundary to exercise contention.
SELECT pg_catalog.pg_sleep(3);
INSERT INTO public.reports (category, direction, note, location)
VALUES (
  'police',
  'Northbound',
  'concurrency-' || :'n',
  extensions.st_setsrid(
    extensions.st_makepoint(-122.084057, 37.421999),
    4326
  )::extensions.geography
);
COMMIT;
SQL
  worker_pids+=("$!")
done

accepted=0
limited=0
unexpected=0
worker_failure=0
for ((i = 1; i <= worker_count; i++)); do
  pid="${worker_pids[$((i - 1))]}"
  if wait "$pid"; then
    printf 'ACCEPTED\n' >"$TMP_DIR/worker-$i.status"
    accepted=$((accepted + 1))
  elif grep -Fq 'Too many reports. Try again later.' "$TMP_DIR/worker-$i.log"; then
    printf 'RATE_LIMITED\n' >"$TMP_DIR/worker-$i.status"
    limited=$((limited + 1))
  else
    printf 'UNEXPECTED_FAILURE\n' >"$TMP_DIR/worker-$i.status"
    unexpected=$((unexpected + 1))
    worker_failure=1
  fi
done
workers_active=0

if [[ "$worker_failure" -ne 0 ]]; then
  echo "ERROR: At least one worker failed for a reason other than the expected rate limit." >&2
  for log in "$TMP_DIR"/*.log; do
    echo "--- $log" >&2
    cat "$log" >&2
  done
  exit 1
fi
actual_count="$(psql "$DB_URL" -X -Atq -v ON_ERROR_STOP=1 -v uid="$USER_ID" <<'SQL'
SELECT pg_catalog.count(*)
FROM public.reports
WHERE reporter_id = :'uid'::uuid
  AND created_at > pg_catalog.clock_timestamp() - INTERVAL '1 hour';
SQL
)"

printf 'Accepted: %s | Rate-limited: %s | Unexpected: %s | Rows in DB: %s\n' \
  "$accepted" "$limited" "$unexpected" "$actual_count"

if [[ "$accepted" -ne 10 || "$limited" -ne 6 || "$unexpected" -ne 0 || "$actual_count" -ne 10 ]]; then
  echo "FAIL: concurrent inserts did not enforce the exact ten-per-hour cap." >&2
  for log in "$TMP_DIR"/*.log; do
    if [[ -s "$log" ]]; then
      echo "--- $log" >&2
      cat "$log" >&2
    fi
  done
  exit 1
fi

printf 'PASS: sixteen concurrent independent sessions produced exactly ten accepted reports.\n'
