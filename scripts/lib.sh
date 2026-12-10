# Shared settings for the demo scripts. Source it, do not run it.
REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
ENV_FILE="$REPO/.env"
PP_DIR="${PP_DIR:-$HOME/passport-local}"          # keys live outside the repo
NS_ID="${NS_ID:-5aa7f214-d003-4744-a6f2-798c82d030d7}"   # namespace David-SE-Demo (org SE David)
WORKSPACE_ID="b43984d2-2319-4792-9095-634778044fbe"      # Postman workspace "Passport demo"
VAULT_NAME=pp-vault-dev
PROXY_NAME=pp-proxy-local
NET=pp-net
VAULT_TOKEN_LOCAL=root-token-for-local-dev
PROXY_IMAGE=ociregistry.usepassport.ai/passport/passport-proxy:latest

env_get() { grep "^$1=" "$ENV_FILE" | head -1 | cut -d= -f2- | tr -d "\"'\r"; }
# The CLI (default ~/.passport) is the Member, the agent identity. The admin API calls use the admin session kept in ADMIN_DIR.
ADMIN_DIR="${ADMIN_DIR:-$HOME/passport-admin}"
# The access token lasts ~15 min, but `passport auth status` renews it from the refresh token.
renew_sessions() { PASSPORT_DIR="$ADMIN_DIR" passport auth status >/dev/null 2>&1 || true; passport auth status >/dev/null 2>&1 || true; }
api() { PASSPORT_DIR="$ADMIN_DIR" passport auth status >/dev/null 2>&1; PASSPORT_DIR="$ADMIN_DIR" node "$PP_DIR/passport-api.js" "$@"; }
ok()   { printf '  \033[32mOK\033[0m   %s\n' "$*"; }
fail() { printf '  \033[31mFAIL\033[0m %s\n' "$*"; FAILED=1; }

# The daemon only routes traffic. `passport daemon stop` also marks the credentials inactive (the next
# `passport refresh` then re-provisions through discovery and drops the local proxy), so scripts never stop it:
# they only start it if it is not running. Its daemon.yml intercepts api.getpostman.com only.
ensure_daemon() {
  if passport daemon status 2>&1 | grep -q 'not running'; then
    echo "Starting the Passport daemon..."
    passport daemon start >/dev/null 2>&1 || { echo "Could not start the daemon. Run: passport setup --management-url http://localhost:8081 --proxy-url https://localhost:8444"; exit 1; }
    for i in $(seq 1 15); do passport daemon status 2>&1 | grep -q 'pid' && break; sleep 1; done
  fi
}
