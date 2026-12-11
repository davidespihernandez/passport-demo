#!/usr/bin/env bash
# Creates the demo catalog in YOUR Passport org: namespace, read and write resource groups, one secret
# reference and three endpoints (GET /collections, GET /workspaces, DELETE /collections/*), then fills
# NS_ID and READ_GROUP_ID in .env. Optional: you can do the same in the web app (docs/setup-org.md).
#
# Needs an ADMIN CLI session and the helper passport-api.js in $PP_DIR (see docs/setup-org.md).
# The calls are the ones we ran against our own org. Your proxy must already be registered as the org's
# DEFAULT proxy: secret references are encrypted for the default proxy.
#   Usage: ADMIN_DIR=$HOME/.passport scripts/setup-catalog.sh [namespace name]
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
NAME="${1:-Passport-Demo}"
[ -f "$PP_DIR/passport-api.js" ] || { echo "Missing $PP_DIR/passport-api.js (copy it from the Passport setup skill, see docs/setup-org.md)"; exit 1; }
[ -z "$NS_ID" ] || { echo "NS_ID is already set in .env ($NS_ID). Remove NS_ID and READ_GROUP_ID from .env to create a new catalog."; exit 1; }

call() { # method path [json]: prints the response body, stops on a non-2xx status
  local r; r="$(api "$@" 2>/dev/null)" || { echo "API call failed: $1 $2 (admin session?)" >&2; exit 1; }
  echo "$r" | jq -e '(.status|tostring) | test("^2")' >/dev/null || { echo "API error on $1 $2: $(echo "$r" | jq -c '.body' | cut -c1-300)" >&2; exit 1; }
  echo "$r" | jq -c '.body'
}
set_env() { if grep -q "^$1=" "$ENV_FILE" 2>/dev/null; then sed -i.bak "s|^$1=.*|$1=$2|" "$ENV_FILE" && rm -f "$ENV_FILE.bak"; else printf '%s=%s\n' "$1" "$2" >> "$ENV_FILE"; fi; }

DEF="$(call GET /api/v2/tenant/config | jq -r '[.data[]|select(.isDefault==true)][0] | "\(.proxyName) \(.proxyEndpoint)"')"
echo "Default proxy of the org: $DEF"
case "$DEF" in *localhost:8444*) ;; *) echo "The default proxy must be YOUR local proxy (endpoint https://localhost:8444). Register it first (docs/setup-org.md, step 4)."; exit 1;; esac

NS="$(call POST /api/v1/namespaces "$(jq -nc --arg n "$NAME" '{name:$n,description:"Passport webinar demo"}')" | jq -r .data.id)"; echo "namespace $NAME: $NS"
grp() { call POST /api/v1/namespaces/$NS/resource-groups "$(jq -nc --arg n "$1" --arg d "$2" '{name:$n,description:$d,source:"manual"}')" | jq -r .data.id; }
RD="$(grp 'Postman API - read' 'Read-only calls to the Postman API')"; WR="$(grp 'Postman API - write' 'Destructive calls to the Postman API')"
echo "groups: read $RD, write $WR"
SR="$(call POST /api/v2/secret-references "$(jq -nc --arg ns "$NS" '{namespaceId:$ns,name:"POSTMAN_API_KEY_LOCAL",vaultType:"hashicorp",vaultKey:"postman-api-key"}')" | jq -r .data.id)"; echo "secret reference: $SR"
ep() { call POST /api/v2/resource-endpoints "$(jq -nc --arg ns "$NS" --arg m "$1" --arg p "$2" --arg sr "$SR" --arg g "$3" \
  '{namespaceId:$ns,method:$m,host:"api.getpostman.com",path:$p,secrets:[{label:"x-api-key",secretReferenceId:$sr}],resourceGroupIds:[$g]}')" >/dev/null; echo "endpoint $1 $2"; }
ep GET /collections "$RD"; ep GET /workspaces "$RD"; ep DELETE '/collections/*' "$WR"
set_env NS_ID "$NS"; set_env READ_GROUP_ID "$RD"
echo "Done. NS_ID and READ_GROUP_ID written to .env"
