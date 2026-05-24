#!/usr/bin/env bash
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
source "$SCRIPT_DIR/../lib/config.sh"

mkdir -p "$(dirname "$REBALANCER_CHANGELOG")"
if [ ! -f "$REBALANCER_CHANGELOG" ]; then
  echo "# Model Rebalancer Changelog" > "$REBALANCER_CHANGELOG"
fi

{
  printf '\n## %s\n\n' "$(date '+%Y-%m-%d %H:%M')"
  cat
} >> "$REBALANCER_CHANGELOG"

echo "Changelog updated."
