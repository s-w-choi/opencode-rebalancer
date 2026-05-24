#!/usr/bin/env bash
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
source "$SCRIPT_DIR/../lib/config.sh"
source "$SCRIPT_DIR/../lib/dates.sh"

if [ -z "${THRESHOLD_30D:-}" ] || [ -z "${THRESHOLD_7D:-}" ]; then
  echo "ERROR: Failed to compute date thresholds (python3 required)" >&2
  exit 1
fi

if [ ! -f "$OPENCODE_DB" ]; then
  echo "ERROR: SQLite database not found at $OPENCODE_DB" >&2
  exit 1
fi

DB="$OPENCODE_DB"

echo "=== Provider Distribution (30d) ==="
sqlite3 "$DB" <<SQL
SELECT
  json_extract(data, '\$.providerID') as provider,
  COUNT(*) as calls,
  CASE WHEN (SELECT COUNT(*) FROM message
    WHERE json_extract(data, '\$.role')='assistant'
      AND json_extract(data, '\$.time.created') > $THRESHOLD_30D) = 0
    THEN 0.0
    ELSE ROUND(COUNT(*) * 100.0 / (
      SELECT COUNT(*) FROM message
      WHERE json_extract(data, '\$.role')='assistant'
        AND json_extract(data, '\$.time.created') > $THRESHOLD_30D
    ), 1)
  END as pct
FROM message
WHERE json_extract(data, '\$.role')='assistant'
  AND json_extract(data, '\$.time.created') > $THRESHOLD_30D
GROUP BY provider ORDER BY calls DESC;
SQL

echo ""
echo "=== Provider Distribution (7d) ==="
sqlite3 "$DB" <<SQL
SELECT
  json_extract(data, '\$.providerID') as provider,
  COUNT(*) as calls,
  CASE WHEN (SELECT COUNT(*) FROM message
    WHERE json_extract(data, '\$.role')='assistant'
      AND json_extract(data, '\$.time.created') > $THRESHOLD_7D) = 0
    THEN 0.0
    ELSE ROUND(COUNT(*) * 100.0 / (
      SELECT COUNT(*) FROM message
      WHERE json_extract(data, '\$.role')='assistant'
        AND json_extract(data, '\$.time.created') > $THRESHOLD_7D
    ), 1)
  END as pct
FROM message
WHERE json_extract(data, '\$.role')='assistant'
  AND json_extract(data, '\$.time.created') > $THRESHOLD_7D
GROUP BY provider ORDER BY calls DESC;
SQL

echo ""
echo "=== Per-Agent Per-Provider Matrix (30d) ==="
sqlite3 "$DB" <<SQL
SELECT
  json_extract(data, '\$.providerID') as provider,
  json_extract(data, '\$.agent') as agent,
  COUNT(*) as calls
FROM message
WHERE json_extract(data, '\$.role')='assistant'
  AND json_extract(data, '\$.time.created') > $THRESHOLD_30D
GROUP BY provider, agent ORDER BY provider, calls DESC;
SQL

echo ""
echo "=== Agent Usage Ratio (30d) ==="
sqlite3 "$DB" <<SQL
SELECT
  json_extract(data, '\$.agent') as agent,
  COUNT(*) as total,
  CASE WHEN (SELECT COUNT(*) FROM message
    WHERE json_extract(data, '\$.role')='assistant'
      AND json_extract(data, '\$.time.created') > $THRESHOLD_30D) = 0
    THEN 0.0
    ELSE ROUND(COUNT(*) * 100.0 / (
      SELECT COUNT(*) FROM message
      WHERE json_extract(data, '\$.role')='assistant'
        AND json_extract(data, '\$.time.created') > $THRESHOLD_30D
    ), 1)
  END as pct
FROM message
WHERE json_extract(data, '\$.role')='assistant'
  AND json_extract(data, '\$.time.created') > $THRESHOLD_30D
GROUP BY agent ORDER BY total DESC;
SQL

echo ""
echo "=== Available Models ==="
opencode models 2>/dev/null || echo "(opencode models unavailable — skip model ID validation)"
