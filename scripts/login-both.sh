#!/usr/bin/env bash
# Re-login of BOTH identities in one go: the admin (kept in ADMIN_DIR) and the agent (default ~/.passport).
# Needs a browser: log in as the ADMIN first, then as the AGENT (use a private window for the second one,
# otherwise the browser reuses the admin session). Then it points the CLI to the local proxy and restarts the keepalive.
# Run it with: ! scripts/login-both.sh
set -uo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
TS=$(date +%Y%m%d-%H%M)
[ -f /tmp/pp-keepalive.pid ] && kill "$(cat /tmp/pp-keepalive.pid)" 2>/dev/null
# old sessions go aside (with a copy), so the login never asks about overriding
[ -d "$HOME/.passport" ] && mv "$HOME/.passport" "$HOME/passport-old-agent-$TS"
[ -d "$ADMIN_DIR" ] && mv "$ADMIN_DIR" "$HOME/passport-old-admin-$TS"
echo; echo "1/2  Log in as the ADMIN"; passport login
if [ -f "$HOME/.passport/passportrc" ]; then mv "$HOME/.passport" "$ADMIN_DIR"; else echo "Admin login failed"; exit 1; fi
echo; echo "2/2  Log in as the AGENT (private browser window)"; passport login
[ -f "$HOME/.passport/passportrc" ] || { echo "Agent login failed"; exit 1; }
passport setup --management-url http://localhost:8081 --proxy-url https://localhost:8444 >/dev/null 2>&1 || true
printf 'version: 2\nintercept:\n  - api.getpostman.com\nbypass: []\n' > "$HOME/.passport/daemon.yml"
echo; echo "admin:"; PASSPORT_DIR="$ADMIN_DIR" passport auth status 2>&1 | grep -E 'subject|org'
echo "agent:"; passport auth status 2>&1 | grep -E 'subject|org'
nohup perl -MPOSIX -e 'setsid(); exec @ARGV' "$(dirname "${BASH_SOURCE[0]}")/keepalive.sh" >/dev/null 2>&1 &
echo; echo "Done. Now run scripts/start.sh (or the Start button) if the proxy is not running."
