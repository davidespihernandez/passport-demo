#!/usr/bin/env bash
# Returns the demo to the clean state: revokes every active grant in the namespace
# and gets a new certificate with no endpoints. Does not touch the vault or the proxy.
# The revocation needs the admin session; without it, revoke by hand in the web app (Governance) and run this again.
set -uo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
ME="$(passport auth status 2>&1 | awk '$1=="subject"{print $2}')"
[ -n "$ME" ] || { echo "Not logged in. Run: passport login"; exit 1; }
N=0
if ! PASSPORT_DIR="$ADMIN_DIR" passport auth status >/dev/null 2>&1; then
  echo "No admin session: skipping the revocation. Revoke the agent's grants by hand in the web app (Governance), then the preflight below tells you if any is left."
  ADMIN_OK=0
else
  ADMIN_OK=1
fi
[ "${ADMIN_OK:-0}" = 1 ] && for G in $(api GET "/api/v2/access-grants?namespaceId=$NS_ID" | jq -r --arg u "$ME" '.body.data[]? | select(.status=="active" and .userId==$u) | .id'); do
  api DELETE /api/v2/access-grants/$G >/dev/null && N=$((N+1))
done
[ "${ADMIN_OK:-0}" = 1 ] && echo "Revoked $N active grant(s) of $ME."
passport refresh >/dev/null 2>&1
"$(dirname "${BASH_SOURCE[0]}")/seed-scratch.sh"
"$(dirname "${BASH_SOURCE[0]}")/preflight.sh"
