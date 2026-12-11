#!/usr/bin/env bash
# Looks up the ids of your demo namespace and its read group with the AGENT's Passport API key (read-only)
# and writes NS_ID and READ_GROUP_ID to .env.   Usage: scripts/find-ids.sh [namespace name]
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
NAME="${1:-Passport-Demo}"
K="$(env_get PASSPORT_API_KEY_AGENT)"; [ -n "$K" ] || { echo "PASSPORT_API_KEY_AGENT is empty in .env"; exit 1; }
B=https://api.usepassport.ai/public/v1
get() { curl -s -H "Authorization: Bearer $K" "$B/$1"; }
set_env() { if grep -q "^$1=" "$ENV_FILE" 2>/dev/null; then sed -i.bak "s|^$1=.*|$1=$2|" "$ENV_FILE" && rm -f "$ENV_FILE.bak"; else printf '%s=%s\n' "$1" "$2" >> "$ENV_FILE"; fi; }
NS="$(get namespaces | jq -r --arg n "$NAME" '(.data // .)[]? | select(.name==$n) | .id' | head -1)"
[ -n "$NS" ] || { echo "No namespace named '$NAME'. Namespaces visible to this key:"; get namespaces | jq -r '(.data // .)[]? | "  \(.name)  \(.id)"'; exit 1; }
RG="$(get namespaces/$NS/resource-groups | jq -r '(.data // .)[]? | select(.name=="Postman API - read") | .id' | head -1)"
[ -n "$RG" ] || { echo "Namespace found ($NS) but no resource group named 'Postman API - read'."; exit 1; }
set_env NS_ID "$NS"; set_env READ_GROUP_ID "$RG"
echo "NS_ID=$NS"; echo "READ_GROUP_ID=$RG"; echo "Written to .env"
