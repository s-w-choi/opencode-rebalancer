#!/usr/bin/env bash
# Usage: source "$(dirname "$0")/lib/dates.sh"
set -euo pipefail

THRESHOLD_30D=$(python3 -c "import time; print(int((time.time() - 30*86400) * 1000))")
THRESHOLD_7D=$(python3 -c "import time; print(int((time.time() - 7*86400) * 1000))")
