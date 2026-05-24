#!/usr/bin/env bash
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
source "$SCRIPT_DIR/../lib/config.sh"

if [ ! -f "$OPENAGENT_CONFIG" ]; then
  echo "ERROR: Config not found at $OPENAGENT_CONFIG" >&2
  exit 1
fi

mkdir -p "$REBALANCER_ARCHIVE"
BACKUP="$REBALANCER_ARCHIVE/oh-my-openagent.$(date +%Y%m%d-%H%M%S).$$.json"
cp "$OPENAGENT_CONFIG" "$BACKUP"
echo "Archived: $BACKUP"

ARCHIVE_COUNT=$(find "$REBALANCER_ARCHIVE" -name 'oh-my-openagent.*.json' -type f | wc -l | tr -d ' ')
if [ "$ARCHIVE_COUNT" -gt 10 ]; then
  echo "Cleaning up old archives (keeping 10 most recent)..."
  cd "$REBALANCER_ARCHIVE"
  DELETE_COUNT=$((ARCHIVE_COUNT - 10))
  if [[ "$OSTYPE" == "linux-gnu"* ]]; then
    find . -name 'oh-my-openagent.*.json' -type f -exec stat -c '%Y %n' {} \; | sort -n | head -n "$DELETE_COUNT" | cut -d' ' -f2- | xargs rm -f
  else
    find . -name 'oh-my-openagent.*.json' -type f -exec stat -f '%m %N' {} \; | sort -n | head -n "$DELETE_COUNT" | cut -d' ' -f2- | xargs rm -f
  fi
  echo "Cleanup done."
fi
