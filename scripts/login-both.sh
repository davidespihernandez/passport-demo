#!/usr/bin/env bash
# Re-login of BOTH identities in one go: the admin (kept in ADMIN_DIR) and the agent (default ~/.passport).
# The script only handles the CLI side (moving sessions aside, pointing the CLI to the local proxy, keepalive).
# WHO you log in as is decided by the browser, which stays manual: before each login the script pauses so you can
# sign out of the Passport web app (the CLI opens the default browser, so a private window is not an option). If the browser still has the admin session open,
# the agent login silently reuses it and you end up with the wrong user.
# Run it with: ! scripts/login-both.sh
set -uo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
TS=$(date +%Y%m%d-%H%M)
[ -f /tmp/pp-keepalive.pid ] && kill "$(cat /tmp/pp-keepalive.pid)" 2>/dev/null
# old sessions go aside (with a copy), so the login never asks about overriding
[ -d "$HOME/.passport" ] && mv "$HOME/.passport" "$HOME/passport-old-agent-$TS"
[ -d "$ADMIN_DIR" ] && mv "$ADMIN_DIR" "$HOME/passport-old-admin-$TS"
echo; echo "1/2  ADMIN login"; echo "     Before continuing: log out of the Passport web app in the browser so it asks for the email."; read -rp "     Press Enter to start the admin login " _; passport login
if [ -f "$HOME/.passport/passportrc" ]; then mv "$HOME/.passport" "$ADMIN_DIR"; else echo "Admin login failed"; exit 1; fi
echo; echo "2/2  AGENT login"; echo "     Before continuing: log out of the Passport web app again, otherwise the browser reuses the admin."; read -rp "     Press Enter to start the agent login " _; passport login
[ -f "$HOME/.passport/passportrc" ] || { echo "Agent login failed"; exit 1; }
passport setup --management-url http://localhost:8081 --proxy-url https://localhost:8444 >/dev/null 2>&1 || true
printf 'version: 2\nintercept:\n  - api.getpostman.com\nbypass: []\n' > "$HOME/.passport/daemon.yml"
echo; echo "admin:"; PASSPORT_DIR="$ADMIN_DIR" passport auth status 2>&1 | grep -E 'subject|org'
echo "agent:"; passport auth status 2>&1 | grep -E 'subject|org'
[ "$(PASSPORT_DIR="$ADMIN_DIR" passport auth status 2>&1 | awk '$1=="subject"{print $2}')" = "$(passport auth status 2>&1 | awk '$1=="subject"{print $2}')" ] && echo "WARNING: admin and agent are the SAME user. Sign out in the browser and run this script again."
nohup perl -MPOSIX -e 'setsid(); exec @ARGV' "$(dirname "${BASH_SOURCE[0]}")/keepalive.sh" >/dev/null 2>&1 &
echo; echo "Done. Now run scripts/start.sh (or the Start button) if the proxy is not running."
