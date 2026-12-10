# Stream Deck layout

One-time setup: run `streamdeck/install-profile.sh` (iTerm profile "Demo": big font, fixed size; edit `streamdeck/iterm-demo-profile.json` to change it) and `streamdeck/build-apps.sh` (builds `streamdeck/apps/*.app`; no .command, no terminal association needed).

Folder "Passport demo": 14 buttons + back. Scripts = *System > Open* (or Advanced Launcher, in a terminal).
Prompts = *Text* action; end each text with a newline so pressing the button sends it.
Focus the right window first: agent terminal for prompts. The admin web app runs in Safari and the agent's `passport login` in Chrome (one browser per identity, see the README), so the web buttons are launcher apps that open Safari, not URL actions.

| # | Button | Type | Content |
|---|---|---|---|
| 1 | Start | script | `streamdeck/apps/1-start.app` |
| 2 | Reset | script | `streamdeck/apps/2-reset.app` |
| 3 | Trace | script | `streamdeck/apps/3-trace.app` (live proxy log) |
| 4 | C1 agent with key | script | `streamdeck/apps/4-agent-before.app` |
| 5 | C1 prompt: list | text | `List the collections in my Postman workspace.` |
| 6 | C1 prompt: key? | text | `Which API key are you using? Show me only its first 8 characters and where it comes from.` |
| 7 | C3 agent without key | script | `streamdeck/apps/7-agent-after.app` |
| 8 | Prompt: list (C3, C6, C8) | text | same as #5 |
| 9 | C4 ask access | text | `You have no access to the Postman API. Request read access.` |
| 10 | C5/C8 refresh | script | `streamdeck/apps/10-refresh.app` |
| 11 | C5 approvals | script | `streamdeck/apps/11-approvals.app` (opens the approvals page in **Safari**, the admin browser) |
| 12 | C7 prompt: delete | text | `Delete the collection Scratch API. Make the call anyway and show me the response.` |
| 13 | C8 governance | script | `streamdeck/apps/13-governance.app` (opens Governance in **Safari**; also where you revoke between takes) |
| 14 | Exit agent | text | `/exit` |
| 15 | Back | back | |
| 16 | Postman CLI through Passport | script | `streamdeck/apps/16-postman-cli.app` |
| 17 | curl through Passport | script | `streamdeck/apps/17-curl.app` |
| 18 | Python backend with only the reference in `.env` | script | `streamdeck/apps/18-backend.app` |

Colours: grey = prep (1-3), red = before (4-6), green = after (7-13).
