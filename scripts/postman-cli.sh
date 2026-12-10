#!/usr/bin/env bash
# Shows that any HTTPS tool goes through Passport: the Postman CLI calls the API with no key,
# only the vault reference from the grant. Traffic goes through the Passport daemon (port 10144).
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
ensure_daemon
passport refresh >/dev/null 2>&1
REF="$(passport whoami 2>&1 | grep -A2 'GET api.getpostman.com/collections$' | grep -o 'vault:[0-9a-f-]*' | head -1)"
URL="https://api.getpostman.com/collections?workspace=$WORKSPACE_ID"
if [ -z "$REF" ]; then
  echo "No grant for GET /collections: calling without a key."
  H=()
else
  H=(-H "x-api-key:{{$REF}}")
fi
echo
echo "\$ postman request '$URL' \\"
[ -n "$REF" ] && echo "    -H 'x-api-key:{{$REF}}'"
echo
OUT="$(HTTPS_PROXY=http://localhost:10144 postman request "$URL" "${H[@]}" --ssl-extra-ca-certs "$HOME/.passport/ca.pem" --response-only 2>&1)"
# Readable output: the collections as a list, or the error message (e.g. 401 without a grant)
echo "$OUT" | jq -r 'if .collections then "\(.collections|length) collections:", (.collections[:8][] | "  \(.name)  (\(.id))") else (.error.message // .) end' 2>/dev/null || echo "$OUT"
