#!/usr/bin/env bash
# Same call with plain curl: no Passport tooling in the command, only the daemon as proxy
# and the vault reference where the key would go.
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
ensure_daemon
passport refresh >/dev/null 2>&1
REF="$(passport whoami 2>&1 | grep -A2 'GET api.getpostman.com/collections$' | grep -o 'vault:[0-9a-f-]*' | head -1)"
URL="https://api.getpostman.com/collections?workspace=$WORKSPACE_ID"
PX=(-x http://localhost:10144 --cacert "$HOME/.passport/ca.pem")
if [ -z "$REF" ]; then
  echo "No grant for GET /collections: calling without a key."
  H=()
  echo; echo "\$ curl -x http://localhost:10144 --cacert ~/.passport/ca.pem '$URL'"
else
  H=(-H "x-api-key: {{$REF}}")
  echo; echo "\$ curl -x http://localhost:10144 --cacert ~/.passport/ca.pem \\"
  echo "    -H 'x-api-key: {{$REF}}' \\"; echo "    '$URL'"
fi
echo
OUT="$(curl -s -w '\n%{http_code}' "${PX[@]}" "${H[@]}" "$URL")"
CODE="${OUT##*$'\n'}"; BODY="${OUT%$'\n'*}"
echo "HTTP $CODE"
echo "$BODY" | jq -r 'if .collections then .collections[] | "  \(.name)  \(.uid)" else . end' 2>/dev/null || echo "$BODY"
