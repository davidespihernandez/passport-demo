# passport-demo

Demo for a webinar on **Postman Passport**: an AI agent (Claude Code) calls an authenticated API
(the Postman API) **without ever holding the API key**. A human approves access, and revoking it
needs no key rotation.

Full walkthrough with what to say and what to type: [`docs/demo-script.md`](docs/demo-script.md).

## Story (chapters)

1. **Before**: the agent has the Postman API key in its environment. It works, and it could print or misuse the key.
2. **Admin setup**: namespace, secret reference (key stays in a vault), resource groups (read / write), proxy.
3. **Same agent, no key**: it uses a `{{vault:<uuid>}}` placeholder; with no grant the call fails (401).
4. **Agent asks for access** as its own Passport identity (a Member), with its own API key.
5. **A human admin approves**; the agent runs `passport refresh` and gets a new certificate.
6. **The call works**; the proxy log is the trace.
7. **DELETE is denied** (read grant only).
8. **Revoke without rotating** the Postman key; the next certificate no longer has access.

## Requirements

- Docker (runs the Passport proxy and a dev HashiCorp Vault locally)
- `passport` CLI, `claude` (Claude Code), `jq`, `node`, `curl`, bash. Optional: `postman` CLI (the "other tools" part), iTerm (Stream Deck)
- A **Passport org of your own** (the shared demo org can have other proxies registered, and the default proxy decides which key references are encrypted for: with another default, a local proxy fails with `decrypt-failed`). It needs: one **Admin** and one **Member** user (the Member is the agent's identity), a namespace,
  a registry credential (Org Settings > Registry) to pull the proxy image
- A Postman API key (service account) and a workspace with a few collections plus a disposable `Scratch API`

## Quick start

```bash
cp .env.example .env          # fill it in (never commit .env)
scripts/start.sh              # Vault + proxy, seeds the key, runs preflight
scripts/reset.sh              # back to the clean state: no grants
agent/before/run.sh           # chapter 1: agent WITH the key
agent/after/run.sh            # chapters 3-8: agent WITHOUT the key, own Passport identity
```

`scripts/refresh.sh` = `passport refresh` + `passport whoami` (after an approval or a revocation).
The proxy log (the trace): `scripts/trace.sh` (readable view of `docker logs -f pp-proxy-local`).

### Same call, three ways

Once the agent has a read grant, the same `GET /collections` works from any HTTPS tool. The key is never
in the command, only the `{{vault:<uuid>}}` reference from `passport whoami`:

| Script | Tool | Path to the proxy |
|---|---|---|
| `agent/after/run.sh` (the agent runs it) | `passport request` | the CLI |
| `scripts/postman-cli.sh` | `postman request` | the Passport **daemon** |
| `scripts/curl-request.sh` | plain `curl` | the Passport **daemon** |
| `scripts/backend-demo.sh` | a tiny Python backend (`backend/app.py`, standard library only) whose `.env` holds only the reference | the Passport **daemon** |

The daemon (`passport daemon status`) is a local HTTPS proxy on port 10144. Tools reach it through
`HTTPS_PROXY` and trust its CA (`~/.passport/ca.pem`); the scripts pass both explicitly. It only routes
traffic. `passport setup` starts it and the three scripts above start it if needed. **Do not run `passport daemon stop`**: it marks the credentials inactive, and the next `passport refresh` re-provisions through discovery and drops the local proxy (re-run `passport setup --management-url ... --proxy-url ...`, which `scripts/start.sh` does). `scripts/start.sh` writes `~/.passport/daemon.yml` so that it only intercepts `api.getpostman.com`: the default `'*'` also catches Claude Code's own traffic, and with an expired session the daemon refuses every connection (`ERR_PROXY_TUNNEL`). The proxy container still reads the secret from the vault and injects it, and the daemon does **not**
add the key by itself, the reference is still needed. A `DELETE` with the read reference gets `secretReferences=[]`
in the trace and a 401 from Postman, same as with the CLI.

Things that bit us (details in `docs/demo-script.md`):
- The CLI only works correctly with the default dir `~/.passport`; keep the **agent identity** (the Member) logged in there, and the admin session in `~/passport-admin` (used by the scripts). `passport login` ignores `PASSPORT_DIR` and writes to `~/.passport`: to log in the admin, move `~/.passport/passportrc` aside, log in as admin, move the new `passportrc` to `~/passport-admin/`, then log in again as the Member. Check with `passport auth status` in both dirs (the `subject` must differ).
- `scripts/login-both.sh` re-logs in both identities (admin first, then the agent; log out of the Passport web app before each login, otherwise the browser reuses the previous user. The CLI opens the default browser, so a private window is not an option), points the CLI to the local proxy and restarts the keepalive.
- If the admin session expires (a few days idle), `scripts/start.sh` stops before starting Docker, and `reset` prints `token expired`. Log the admin in again as above.
- Grants live in the 5-minute certificate: an approval or a revocation reaches the agent only after `passport refresh` (or the next expiry). Say "within minutes", not "instantly".
- The `{{vault:<uuid>}}` changes with every new grant: read it from `passport whoami` after `passport refresh`.
- `NO_PROXY` must not exclude `postman.com`, or calls bypass the proxy.
- The access token lasts ~15 min; `passport auth status` renews it from the refresh token. `scripts/start.sh` launches `scripts/keepalive.sh`, which renews both sessions (agent and admin) every 5 min, and `reset`/`refresh` renew them too.

## Stream Deck (optional)

Run the whole demo with buttons, no typing: build the launchers with `streamdeck/build-apps.sh`
(creates `streamdeck/apps/*.app`, not committed, they hold local paths), run `streamdeck/install-profile.sh`
(iTerm "Demo" profile: big font and window) and follow the button table in [`docs/streamdeck.md`](docs/streamdeck.md).
Requires iTerm. Launcher windows get `node` from nvm and `claude` from `~/.local/bin` (see `streamdeck/_open.sh`); other
setups may need to adjust that PATH line. The first launch may ask for macOS automation permission for iTerm.

## Layout

| Path | Purpose |
|---|---|
| `scripts/` | `start` (bring everything up), `preflight` (is it ready?), `reset` (no grants, recreates `Scratch API` if missing), `seed-scratch`, `refresh`, `trace` (readable proxy log), `postman-cli` and `curl-request` (same call through the daemon), `keepalive` (renews sessions), `lib.sh` (shared vars) |
| `postman/collections/Passport demo` | Collection for the Postman desktop app: header `x-api-key: {{passportKey}}`, variable holding the vault reference. `scripts/postman-ref.sh` fills in the current reference (do not commit it, it changes per grant). Needs Postman proxy `localhost:10144` and `~/.passport/ca.pem` as CA. Not yet verified in the app |
| `backend/` | `app.py`: 27-line HTTP backend (the Stream Deck button shows its source first, then runs it); `.env` (generated by `scripts/backend-demo.sh`, gitignored) has only `POSTMAN_KEY_REF={{vault:<uuid>}}`. Python 3.13 rejects the Passport CA in strict mode (no Authority Key Identifier), so the app relaxes `VERIFY_X509_STRICT` |
| `agent/before`, `agent/after` | Agent folders: `CLAUDE.md` + `run.sh`. Before: key in env. After: no key, uses Passport and requests access through the Passport public API |
| `streamdeck/` | `_open.sh` (new iTerm window), `build-apps.sh` (launcher apps), `install-profile.sh` (iTerm "Demo" profile: font and size) |
| `docs/` | `demo-script.md` (script and verified facts), `streamdeck.md` (button layout) |
| `postman/` | Folder linked to the Postman workspace (Native Git) |

## Rules

- Secrets only in `.env` (gitignored). `.env.example` holds placeholders.
- Proxy keys (CA, reference), `~/.passport/` and the dev vault token files never go in this repo.
- This repo is public. Treat every commit as published.
- The Passport org used here is shared; rotating the registry key or changing the default proxy affects other people.

## Still open

- Whether Passport supports OAuth flows (docs only describe static secrets), and a per-call activity view in the web app.
- Whether the daemon can inject the key without the reference (in our tests it cannot), and what the reference key (`ref.pem`) protects.
- Whether Passport can scope by MCP tool (the call body) and not only by method and path.
- A deployment variant for agents running outside your laptop (CLI/daemon in the container, proxy reachable from there): not verified.
