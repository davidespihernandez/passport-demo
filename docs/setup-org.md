# Set up the demo from scratch (your own org)

You need **your own Passport org**: a shared one can have other proxies registered, and the default proxy decides
which key your secret references are encrypted for (with another default, your local proxy fails with
`decrypt-failed`). Creating the org takes a few minutes. Steps marked **[verified]** are what we did and ran;
**[not run end to end]** means the pieces were verified but the script as a whole was not run from an empty org.

Tools: Docker, the `passport` CLI, `claude` (Claude Code), `jq`, `node`, `curl`, `openssl`, bash. Optional: the `postman`
CLI and iTerm + Stream Deck. The Passport CLI and the Passport plugin skills (`passport-setup`, `passport-public-api`)
are the official source for anything not covered here; its guide `local-docker.md` explains the proxy in depth.

## 1. Create the org and the two users [verified]

1. Sign up at <https://app.usepassport.ai> with the **admin** email. A new sign-up creates the org (Passport calls it
   a team). We used `name+admin@company.com`. Use plus-addressing so one mailbox serves both users.
2. Create the **agent** user with a second email (`name+agent@company.com`): invite it as a **Member** from the org
   members page and accept the invitation. It must be a Member: an admin approves its own requests, so the
   approval step of the demo would not be real.

Browsers: the admin lives in the **web app, in a different browser** from the agent's. See the README, "Logins and
sessions". In short: the agent logs in with the CLI in your default browser (say Chrome), and you use the admin web
app in another one (say Safari). Never log out in the agent's browser.

## 2. Registry credential and proxy keys [verified]

1. As admin, create a registry key at <https://app.usepassport.ai/org/registry> (Org Settings, Registry), then:
   `printf '%s' "$PASSPORT_REGISTRY_KEY" | docker login ociregistry.usepassport.ai --username passport --password-stdin`
2. Generate the proxy key pair once, outside the repo (`PP_DIR`, default `~/passport-local`):
   ```bash
   mkdir -p ~/passport-local && cd ~/passport-local
   [ -f ca.pem ]  || openssl genrsa -out ca.pem 2048
   [ -f ref.pem ] || openssl genrsa -out ref.pem 2048
   openssl rsa -in ref.pem -pubout -out reference-public-key.pem
   ```
   **Never regenerate `ref.pem` once it is registered**: the secret references stop decrypting. The repo ignores `*.pem`.

## 3. Register your proxy as the org's default [verified]

In the web app (admin): **Team Settings, Access Proxies, Create Access Proxy**:

| Field | Value |
|---|---|
| Proxy URL | `https://localhost:8444` |
| Management Host | `http://localhost:8081` |
| Proxy public key | contents of `~/passport-local/reference-public-key.pem` |

Make it the **default** proxy **before** creating any secret reference (references are encrypted for the default).
`scripts/start.sh` runs the proxy container on those ports.

## 4. The catalog: namespace, groups, secret reference, endpoints

What the demo needs, in one namespace (we call it `Passport-Demo`):

| Item | Value |
|---|---|
| Resource group | `Postman API - read` and `Postman API - write` (the scripts look for the read name exactly) |
| Secret reference | any name, vault type **HashiCorp**, vault key `postman-api-key` |
| Endpoints (host `api.getpostman.com`) | `GET /collections` and `GET /workspaces` in the read group; `DELETE /collections/*` in the write group. Each with the secret `x-api-key` bound to the reference |

**Option A, web app:** Home, Create Namespace, Add Resources, Manual, and add the three endpoints with those groups.

**Option B, script [not run end to end]:** `scripts/setup-catalog.sh` creates all of it with the same API calls we ran.
It needs an **admin CLI session** and the helper `passport-api.js` (copy `scripts/passport-api.js` from the Passport
setup skill into `~/passport-local`). Do it before the agent ever logs in:
```bash
passport login                  # in the browser that holds the ADMIN session
ADMIN_DIR=$HOME/.passport scripts/setup-catalog.sh Passport-Demo
```
It checks that your local proxy is the org's default and writes `NS_ID` and `READ_GROUP_ID` to `.env`.
Then log out of the admin in that browser, so the agent can log in there later.

## 5. Keys and ids in `.env` [verified]

```bash
cp .env.example .env
```
Fill in:
- `POSTMAN_API_KEY_SA`: a Postman API key of a service account or test user. Create a workspace with a few
  collections (the demo lists them) and put its id in `WORKSPACE_ID`. `scripts/seed-scratch.sh` creates the
  disposable `Scratch API` that the DELETE targets.
- `PASSPORT_API_KEY_AGENT`: log into the web app **as the agent**, Organization, API keys, create a key.
- `NS_ID`, `READ_GROUP_ID`: run `scripts/find-ids.sh Passport-Demo`; it reads them with the agent key and writes them
  to `.env` (if you used option B they are already there).

## 6. First run [verified]

```bash
scripts/start.sh
```
With no CLI session it opens the browser for the agent's login (see the README). When the preflight prints `Ready.`
and `CLI identity: ...+agent...`, follow `docs/demo-script.md`. The agent `CLAUDE.md` files are generated from
`agent/*/CLAUDE.md.tmpl` with your ids each time you start an agent (`scripts/render-agent.sh`).

## Between takes

Revoke the agent's grants by hand in the web app (Governance, admin browser) and press Start again.
