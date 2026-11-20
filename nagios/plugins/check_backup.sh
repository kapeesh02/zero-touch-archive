#!/bin/bash
# Nagios plugin: is there a recent, verified backup that is still unchanged?
# Usage: check_backup.sh <backup_dir> <max_age_minutes>
# Nagios reads the exit code: 0 = OK, 1 = WARNING, 2 = CRITICAL

DIR=${1:-/backups}
MAX_AGE_MIN=${2:-15}

# Find the newest result file
LATEST=$(ls -t "$DIR"/backup_*.json 2>/dev/null | head -1)
if [ -z "$LATEST" ]; then
  echo "CRITICAL - no backups found"
  exit 2
fi

# Read one value from the result file (every key is on its own line)
get() {
  grep "\"$1\"" "$LATEST" | cut -d'"' -f4
}

STATUS=$(get status)
FILE=$(get file)
SAVED_HASH=$(get sha256)
CREATED=$(get created)
AGE_MIN=$(( ($(date +%s) - CREATED) / 60 ))

# 1. The restore test failed
if [ "$STATUS" = "FAILED" ]; then
  # (the sed turns the \n and \t escapes stored in the JSON back into spaces)
  echo "CRITICAL - latest backup failed: $(get message | sed 's/\\[nt]/ /g')"
  exit 2
fi

# 2. The file was fine when we verified it, but is it still the same file?
if [ "$STATUS" = "VERIFIED" ]; then
  CURRENT_HASH=$(sha256sum "$DIR/$FILE" 2>/dev/null | cut -d' ' -f1)
  if [ "$CURRENT_HASH" != "$SAVED_HASH" ]; then
    echo "CRITICAL - $FILE changed after it was verified"
    exit 2
  fi
fi

# 3. Too old, so backups have stopped running
if [ "$AGE_MIN" -gt "$MAX_AGE_MIN" ]; then
  echo "CRITICAL - latest backup is $AGE_MIN minutes old (limit is $MAX_AGE_MIN)"
  exit 2
fi

# 4. The dump exists but the restore test hasn't finished
if [ "$STATUS" = "UNVERIFIED" ]; then
  echo "WARNING - $FILE has not been verified yet"
  exit 1
fi

echo "OK - $FILE is verified and unchanged ($AGE_MIN min old)"
exit 0
