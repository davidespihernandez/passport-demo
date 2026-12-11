#!/usr/bin/env bash
# Generates agent/before/CLAUDE.md and agent/after/CLAUDE.md from the .tmpl files, with the ids of YOUR
# org and workspace (from .env, see docs/setup-org.md). The agent run scripts call this on every start.
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
miss=""; for v in WORKSPACE_ID NS_ID READ_GROUP_ID; do [ -n "${!v}" ] || miss="$miss $v"; done
[ -z "$miss" ] || { echo "Missing in .env:$miss. See docs/setup-org.md (scripts/find-ids.sh fills NS_ID and READ_GROUP_ID)."; exit 1; }
for d in before after; do
  sed -e "s/@@WORKSPACE_ID@@/$WORKSPACE_ID/g" -e "s/@@NS_ID@@/$NS_ID/g" -e "s/@@READ_GROUP_ID@@/$READ_GROUP_ID/g" \
    "$REPO/agent/$d/CLAUDE.md.tmpl" > "$REPO/agent/$d/CLAUDE.md"
done
