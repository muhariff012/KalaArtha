# Security & Privacy

## Security model

KalaArtha has two reinforcing layers:

1. **Flutter app (Dart)** — the user interface. Buttons a user has no
   right to use are disabled **with the reason shown**, and the state
   layer rejects unauthorized changes.
2. **Rust MCP server** (`mcp-server/`) — the security core for AI. AI
   can only call the 9 provided tools; every call is strictly
   validated, checked against the caller's position, and written to an
   audit log. See [docs/MCP.md](docs/MCP.md).

Usage mode:

- **Local / self-deployed mode**: sign in with a name + position;
  groups, invite codes, members, positions, teams, schedules, tasks,
  transactions, notifications, audit entries, AI proposals, budgets,
  and the finance password hash are stored persistently on the user's
  device. The optional Rust MCP server and the optional real-time sync
  server run on the user's own computer/server. No third-party
  database server is required.

## Access rules

- The **Chair** creates the group, changes positions, appoints the
  Treasurer, and can issue a new invite code. The Chair does **not**
  automatically get to edit finance.
- **The Treasurer is the primary owner of group finance.** Only the
  Treasurer and the **finance editors selected by the Treasurer** can
  manage finance. Knowing the finance password alone is not enough —
  the user must also be the Treasurer or a selected editor. When the
  Treasurer is replaced, the former Treasurer becomes a Member, the
  editor list is cleared, and the finance session is closed.
- **Schedules** can only be created/changed by the Coordinator or the
  Chair; other members can only view them.
- **Invite codes** are unique per group (format `KALA-XXXXXX`). Only
  the Chair can issue a new code, and the old code stops working
  immediately. The member list, profile names, and positions are
  stored locally on the device.
- Enforcement is layered: the UI, the app state layer, and the Rust
  MCP server for AI calls.

## Finance password set by the Chair

- The finance password is created by the **Chair when the event
  project is first created** (entry + confirmation), with an alert:
  "This password is for the finance team (Treasurer). Give it only to
  the Treasurer/finance team, never share it with other members." It
  must be at least 8 characters and contain letters and digits. The
  Treasurer/selected editors enter it to open a finance session.
- The real password is **never stored**. Only a strong salted hash is
  kept:
  - local app: PBKDF2-HMAC-SHA256, random 16-byte salt, 60,000
    iterations, constant-time comparison;
  - Rust MCP server: Argon2id.
- Editing finance requires **unlocking** with that password. The
  session stays open for **10 minutes**, then locks again; there is a
  **Lock Now** button.
- Wrong-password attempts are rate-limited: five failures cause a
  1-minute pause, then 5 minutes, then 15 minutes. Failed attempts
  and important finance activity are recorded in the audit log.
- Changing the password is done by the Chair with the **old password**
  plus confirmation, with the same alert. There is no in-app recovery
  for a truly forgotten finance password. Keep this password safe and
  never share it with other members or with AI.

## AI and the MCP server

- The caller's identity and position come from the **MCP client
  configuration installed by a human**, not from tool arguments made
  up by AI. For a hosted server, a per-user token must match
  (SHA-256 hash) before the identity is accepted.
- **AI is prohibited from finance.** There is no AI finance tool
  (budgets, transactions, summaries, financial reports, deleting
  transactions); legacy finance tool calls are rejected. AI only
  proposes schedules, tasks, team assignments, and structure as
  drafts awaiting Chair/Coordinator approval. Finance is managed
  purely by the human Treasurer/selected editors, including Excel
  report downloads, which are only available while a finance session
  is open.
- **AI never receives, sees, or enters a password.** Passwords are
  entered only by a human through the MCP server terminal; there is
  no password tool.
- Data deletion by AI is always a proposal awaiting human approval.
- The server provides no free file or shell access to AI, stores no
  secrets, and records every tool call in an audit log
  (`audit.jsonl`).

## Real-time sync server (optional)

- The sync server is self-deployed by the user and stores one JSON
  file per event; there is no external database.
- A shared token is required for every request, including `/health`.
  Revision checks prevent stale writes from silently overwriting
  newer data (conflicts return `409`).
- Finance password hashes are rejected by the sync payload, and there
  is no finance endpoint.
- Server URLs must use **HTTPS**; plain HTTP is accepted only for
  localhost / local-network addresses. Public HTTP is rejected.
- For public internet use, put the server behind an HTTPS reverse
  proxy with a domain, a firewall, and backups.

## Secrets & credentials

- **No secrets in code.** There are no embedded (hardcoded) API keys,
  tokens, or passwords in this repository.
- **Local accounts** are just a name + position on the device; there
  is no server account password. The finance password is stored only
  as a hash.
- **Telegram tokens, Discord webhooks, and AI API keys** come only
  from user input / `--dart-define`, are kept in session memory, and
  are never written to files, committed, or printed to logs.
- `.gitignore` covers `.env` (except a value-free `.env.example`),
  keystores, and other credential files. Never upload `.env`, tokens,
  or passwords to GitHub; if one is uploaded by mistake, rotate/revoke
  that secret at its source service immediately.

## Safe practices for users & maintainers

- Do not share the invite code publicly; share it only with
  prospective members. If it leaks, the Chair issues a new code.
- Do not share Telegram bot tokens / Discord webhooks; anyone holding
  one can send messages as your bot/channel. For production, store
  tokens as secrets on your own server and send reminders from there.
- Enable 2FA on your GitHub account and give Write access only to
  people who develop the code — ordinary committee members just join
  with an invite code and do not need to be GitHub collaborators.
- If the MCP or sync server is hosted, per-user tokens, a firewall,
  and encrypted backups of the data folder are mandatory. Never expose
  a server without a token.
- For Windows distribution, consider *code signing* so users do not
  hit SmartScreen/antivirus warnings. See
  [docs/PANDUAN-BUILD-EXE.md](docs/PANDUAN-BUILD-EXE.md).

## Known limits

- Local sign-in lets a person pick their own position on their own
  device. This is fine on a locked personal phone, but risky on a
  shared device.
- Joining by invite matches members by name.
- Tokens/data in local preferences are not encrypted at rest; protect
  the device itself.
- Invite codes do not expire until the Chair issues a new one.

## Reporting a vulnerability

If you find a security issue, please open an *issue* in this repo
with the `security` label (or contact the repo maintainer privately
if the issue is sensitive). Please do not include personal data,
tokens, or passwords in your report.
