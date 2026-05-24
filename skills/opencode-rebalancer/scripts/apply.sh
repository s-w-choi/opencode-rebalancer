#!/usr/bin/env bash
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
source "$SCRIPT_DIR/../lib/config.sh"

if [ $# -lt 1 ]; then
  echo "Usage: apply.sh <new-config.json>" >&2
  exit 1
fi

NEW_CONFIG="$1"
TMP="${OPENAGENT_CONFIG}.tmp"

if [ ! -f "$NEW_CONFIG" ]; then
  echo "ERROR: File not found: $NEW_CONFIG" >&2
  exit 1
fi

export APPLY_TMP="$TMP"
export APPLY_FINAL="$OPENAGENT_CONFIG"
export APPLY_NEW="$NEW_CONFIG"

python3 <<'PYEOF'
import json, shutil, sys, os

tmp = os.path.expandvars(os.environ["APPLY_TMP"])
final = os.path.expandvars(os.environ["APPLY_FINAL"])
new_config = os.path.expandvars(os.environ["APPLY_NEW"])

try:
    with open(new_config) as f:
        data = json.load(f)

    missing = [k for k in ['agents', 'categories'] if k not in data]
    if missing:
        print('ERROR: Config missing required keys:', ', '.join(missing))
        sys.exit(1)

    with open(tmp, 'w') as f:
        json.dump(data, f, indent=2, ensure_ascii=False)
        f.write('\n')

    shutil.move(tmp, final)
    print('Config updated successfully')

except json.JSONDecodeError as e:
    if os.path.exists(tmp):
        os.remove(tmp)
    print('ERROR: Invalid JSON — original config preserved:', e)
    sys.exit(1)
except SystemExit:
    if os.path.exists(tmp):
        os.remove(tmp)
    raise
except Exception as e:
    if os.path.exists(tmp):
        os.remove(tmp)
    print('ERROR:', e)
    sys.exit(1)
PYEOF
