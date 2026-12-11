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
scripts/reset.sh              # optional: revokes via the admin API (or revoke by hand in Governance, then run start)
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

## Logins and sessions (read this before your first demo)

**Which identities you need.** The demo only needs the **agent** (a Member) logged in with the CLI.
The **admin** is a person in the Passport **web app**: approves requests and revokes grants. The admin
CLI session is optional (only `reset.sh` uses it, to revoke automatically).

**One browser per identity.** `passport login` reuses whatever Passport/AuthKit session your default
browser already has: it can finish in a few seconds without asking for an email and log you in as the wrong
user, even after you log out of the web app (we got the admin when we wanted the agent, and the same
`session_...` id back). Logging out of the web app or opening a private window is not reliable (the CLI opens
the default browser). What works:
- Log in the **agent** with `passport login` in your default browser (say Chrome), with no other Passport tab
  open there as another user.
- Use a **different browser** (say Safari) for the admin web app. Never log out in the agent's browser.
- Check who you are: `passport whoami` after `passport refresh` shows the userId, and `~/.passport/identity.json`
  the `email`. The agent must be the Member, not the admin.
- If `passport login` asks about overriding an existing login, first move `~/.passport/passportrc` aside
  (`mv ~/.passport/passportrc ~/passport-old-agent`), then log in again.

**`scripts/start.sh` handles the login.** With a valid session it does not touch it. If the session is missing or
expired it moves `passportrc` aside, runs `passport login --no-setup` (the browser opens, confirm there) and goes on.
So the routine is always the same: revoke by hand, run Start. This relies on the default browser holding the
**agent's** Passport session and the admin web app living in another browser. The preflight fails if the CLI ends
up logged in as the admin.

Why Start runs setup after a login: a fresh `passport login` provisions the credentials against the org's default
proxy (not your local one). `start.sh` re-runs `passport setup --management-url http://localhost:8081
--proxy-url https://localhost:8444`, starts the daemon and the keepalive, and runs the preflight.
If setup says `daemon control endpoint did not authenticate the expected instance`, or credentials stay
`inactive`, a stale daemon is around: `pkill -f "passport daemon"`, delete `~/.passport/.credentials-inactive`,
`daemon.sock`, `daemon.pid` and `daemon.state.json`, then run `scripts/start.sh` again. (Do not use
`passport daemon stop` in the middle of a demo, see above.) A manual `passport login` that asks about overriding
means a valid session exists: cancel it.

**Resetting between takes.** The simplest reset is manual: revoke the agent's grants in the web app
(Governance, as admin, in the other browser), then run `scripts/start.sh` (it runs `passport refresh` and the
preflight; the preflight prints "no grants in the certificate" when it is clean, or "certificate still has N
endpoint(s)" if a grant is left). `scripts/reset.sh` automates the revocation through the admin API when an admin
CLI session exists, recreates the `Scratch API` collection if a take deleted it, and runs the same checks.

**Session lifetime.** The access token lasts ~15 min and `passport auth status` renews it from the refresh
token. `scripts/start.sh` launches `scripts/keepalive.sh` (detached from the terminal, so closing the window does
not kill it), which renews the sessions every 2 min and logs to `/tmp/pp-keepalive.log`. Even so, sessions have
died on us at the first renewal several times, mainly when more than one identity was logged in from the
same browser; a single agent login with the admin in another browser is the setup under test. If you get
`Your session expired`, log the agent in again as above. Check `/tmp/pp-keepalive.log` before recording: a
session that is not renewing shows an error there. Log in and run `start.sh` right before a take, not the
day before.

Other things that bit us (details in `docs/demo-script.md`):
- The CLI only works correctly with the default dir `~/.passport`. `passport login` ignores `PASSPORT_DIR` and
  writes to `~/.passport`. To keep an admin CLI session as well (optional), `scripts/login-both.sh` logs in both
  identities in order (admin into `~/passport-admin`, then the agent), pausing for you to log out of the web app
  each time. It is the fragile path: prefer the agent-only setup.
- If the admin CLI session expires, `reset.sh` skips the revocation (see above); nothing else needs it.
- Grants live in the 5-minute certificate: an approval or a revocation reaches the agent only after `passport refresh` (or the next expiry). Say "within minutes", not "instantly".
- The `{{vault:<uuid>}}` changes with every new grant: read it from `passport whoami` after `passport refresh`.
- `NO_PROXY` must not exclude `postman.com`, or calls bypass the proxy.
- Old session folders from earlier attempts (`~/passport-old-*`, `~/passport-backup-*`) hold expired tokens: delete them when done.

## Using your own org (what to change)

The repo is set up for one Passport org and one Postman workspace. Someone running it on their own org must
change these values (they are not read from `.env` yet):

| Value | Where | What it is |
|---|---|---|
| `NS_ID` | `scripts/lib.sh` (also overridable with the `NS_ID` env var) | Passport namespace id of your demo |
| `WORKSPACE_ID` | `scripts/lib.sh`, `backend/app.py`, `agent/before/CLAUDE.md`, `agent/after/CLAUDE.md` | Postman workspace whose collections are listed |
| namespace id and **read resource group** id | `agent/after/CLAUDE.md` (the access request the agent sends) | Ids from your org: namespace, and the group with `GET /collections` |
| `ca.pem`, `ref.pem` | `~/passport-local` (`PP_DIR`, outside the repo) | The proxy key pair **registered in your org** as its default proxy. Do not reuse someone else's |
| Agent and admin users | your org | One Member (the agent) and one Admin, different emails; the agent's API key goes in `.env` |
| Proxy endpoint | `scripts/start.sh` (`https://localhost:8444`, management `http://localhost:8081`) | Must match the proxy endpoint registered in your org |

Find the ids with the Passport web app or the admin API (`GET /api/v2/...` through `~/passport-local/passport-api.js`).
A shared org with other proxies registered fails with `decrypt-failed` (see Requirements): use your own.

## Stream Deck (optional)

Run the whole demo with buttons, no typing: build the launchers with `streamdeck/build-apps.sh`
(creates `streamdeck/apps/*.app`, not committed, they hold local paths), run `streamdeck/install-profile.sh`
(iTerm "Demo" profile: big font and window) and follow the button table in [`docs/streamdeck.md`](docs/streamdeck.md).
Requires iTerm. Launcher windows get `node` from nvm and `claude` from `~/.local/bin` (see `streamdeck/_open.sh`); other
setups may need to adjust that PATH line. The approvals and Governance buttons open **Safari** (the admin browser; see "Logins and sessions"), built by the same script. The first launch may ask for macOS automation permission for iTerm.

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

- Why sessions sometimes die early (service max-age vs. our login setup), and the supported way to run two identities on one machine (`passport login --alias` and `PASSPORT_DIR` are untested).
- Whether Passport supports OAuth flows (docs only describe static secrets), and a per-call activity view in the web app.
- Whether the daemon can inject the key without the reference (in our tests it cannot), and what the reference key (`ref.pem`) protects.
- Whether Passport can scope by MCP tool (the call body) and not only by method and path.
- A deployment variant for agents running outside your laptop (CLI/daemon in the container, proxy reachable from there): not verified.
