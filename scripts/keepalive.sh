#!/usr/bin/env bash
# Keeps both Passport sessions (agent in ~/.passport, admin in ADMIN_DIR) alive by renewing them every 2 min.
# Logs every renewal to /tmp/pp-keepalive.log so a failure can be seen. Stop it: kill "$(cat /tmp/pp-keepalive.pid)"
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
PIDF=/tmp/pp-keepalive.pid; LOG=/tmp/pp-keepalive.log
[ -f "$PIDF" ] && kill "$(cat "$PIDF")" 2>/dev/null
echo $$ > "$PIDF"
st() { passport auth status 2>&1 | grep -E 'expires|Error' | head -1 | tr -s ' '; }
while true; do
  A="$(st)"; D="$(PASSPORT_DIR="$ADMIN_DIR" st)"
  echo "$(date -u +%H:%M:%S) agent: ${A:-?} | admin: ${D:-?}" >> "$LOG"
  sleep 120
done
