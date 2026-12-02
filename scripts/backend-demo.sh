#!/usr/bin/env bash
# Runs the tiny backend (backend/app.py) with only the vault reference in its .env, calls it,
# and stops it. The backend's outbound call goes through the Passport daemon.
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
passport refresh >/dev/null 2>&1
REF="$(passport whoami 2>&1 | grep -A2 'GET api.getpostman.com/collections$' | grep -o 'vault:[0-9a-f-]*' | head -1)"
[ -n "$REF" ] || { echo "No grant for GET /collections. Request and approve access first."; exit 1; }
printf 'POSTMAN_KEY_REF={{%s}}\n' "$REF" > "$REPO/backend/.env"
echo "\$ cat backend/.env"; cat "$REPO/backend/.env"; echo
echo "\$ HTTPS_PROXY=http://localhost:10144 SSL_CERT_FILE=~/.passport/ca.pem python3 backend/app.py"
HTTPS_PROXY=http://localhost:10144 SSL_CERT_FILE="$HOME/.passport/ca.pem" python3 "$REPO/backend/app.py" 5055 &
PID=$!; trap 'kill $PID 2>/dev/null' EXIT; sleep 1
echo; echo "\$ curl localhost:5055/collections"
curl -s localhost:5055/collections | jq .
