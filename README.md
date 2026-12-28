# KalaArtha

<p align="center"><img src="assets/logo.png" alt="KalaArtha logo" width="140"></p>

<p align="center"><strong>Local committee schedules, finance, and project management — self-hosted, with your data under your control.</strong></p>

<p align="center">
  Committee groups with invite codes · Tree-shaped organization chart ·
  Coordinator-owned schedules · Treasurer-owned finance ·
  AI through a Rust MCP server
</p>

KalaArtha is an app for event committees and project teams. Anyone can
**create a committee group**, invite members with an **invite code**, see
**who has joined** together with profile names and positions, plan
**schedules** and **tasks**, and manage **finance** under strict rules:
finance belongs to the **Treasurer** and the editors selected by the
Treasurer, protected by a **finance password created by the Chair when the
event project is created** and shared only with the Treasurer/finance team.
**AI is prohibited from accessing finance.**

The name *KalaArtha* combines *kala* (time) and *artha* (wealth/value):
managing a team's time and finance in one place.

## Language

Open **Settings → Appearance & Language** to switch between
**Bahasa Indonesia** and **English**. The choice is saved on the device and
applies immediately. Navigation, Settings, the real-time server guide and
indicator, Finance headings, and the Financial Report follow the selected
language. User-entered data is never translated automatically. Some long
domain explanations and help/glossary text may still be in Bahasa Indonesia
while translation coverage is expanded.

## Screenshots

![KalaArtha home](docs/screenshots/beranda.png)

| Group invite code | Group members and positions |
|---|---|
| ![Group invite code](docs/screenshots/kode-invite-grup.png) | ![Group members](docs/screenshots/anggota-grup.png) |

| Committee structure | Finance |
|---|---|
| ![Committee structure](docs/screenshots/panitia.png) | ![Finance](docs/screenshots/keuangan.png) |

![Organization tree with division hover details](docs/screenshots/pohon-hover-divisi.png)

| Treasurer selects finance editors | Unlock finance |
|---|---|
| ![Treasurer selects editors](docs/screenshots/bendahara-memilih-editor.png) | ![Unlock finance](docs/screenshots/buka-kunci-keuangan.png) |

| Onboarding | Teams & Methods |
|---|---|
| ![Onboarding](docs/screenshots/onboarding.png) | ![Teams and Waterfall method](docs/screenshots/tim-metode-waterfall.png) |

## Main Features

### Committee groups and invite codes

- Anyone can create a new committee group; the creator becomes the **Chair**.
- Every group has a unique invite code in the `KALA-XXXXXX` format. The app
  provides **Copy Code**, and the Chair can generate a new code if the old
  one leaks; the old code stops working immediately.
- New members join through **Join Group** (available during onboarding, on
  the sign-in page, and on the Committee page). Their member name comes from
  their **profile name**, and they join as a **Member**.
- Incorrect codes are rejected with a clear message, and joining twice is
  prevented.
- The **Group Members** list shows a profile photo or colored initials,
  profile name, **position** (Chair, Vice Chair, Secretary, Treasurer,
  Coordinator, Member), organization position, online/offline status, and a
  **You** marker for the current user. The Chair can change positions and
  appoint the Treasurer from this list.

### Tree-shaped committee structure

- The **tree is generated automatically from joined member accounts**: Chair
  at the top, followed by vice chair, secretary, treasurer, division heads
  (coordinators), and division members under their division head. Assigning
  a position/division immediately places the account on the correct branch.
  Members without a division appear under **No Division Yet** instead of
  disappearing. The tree does not need to be drawn manually.
- **Photos on nodes and hover cards come only from each person's profile
  photo**, especially the division head's profile photo. There is no
  separate division-photo upload; each person changes their photo on the
  Profile page and the tree/hover card follows automatically. Colored
  initials are shown when no profile photo exists.
- **Empty division-head alerts**: a division with members/tasks but no
  division head is marked on the tree, in a Committee-page banner, and in a
  notification for the Chair. The Chair can appoint a division head from
  the banner; the alert disappears automatically afterward.
- **Hover** over a position/division in the tree to see the division head's
  profile photo and name, division task count, nearest deadline, and
  completion progress. Hovering over a task in position details shows the
  division head, assignee, status, priority, and deadline. The same details
  remain available through click and keyboard focus.
- Every position includes a responsibility description, division icon, and
  task breakdown.

### Coordinator-owned schedules

- Schedules can be created and changed only by a **Coordinator** or **Chair**;
  other members view the published schedule.
- Schedule-conflict checks, a Gantt view with real dates, and deadline
  reminders are included.
- Locked buttons always explain why they are locked instead of merely being
  disabled.

### Tasks and project-management methods

- Kanban board, per-member task lists, and balanced task assignment.
- Project-management methods are applied directly: **Agile Scrum, Waterfall,
  Kanban, CPM, PERT, and Gantt Chart**, with interactive diagrams and
  explanations.

### Treasurer-owned finance

Finance is the most protected part of KalaArtha:

- **The Treasurer is the primary owner of group finance.** The Chair appoints
  the Treasurer from the member list.
- **The Treasurer personally selects** who may edit finance (finance
  editors). The Chair cannot automatically edit finance; the Chair can edit
  only if selected by the Treasurer as an editor. Knowing the password alone
  is not enough — the user must also be the Treasurer or a Treasurer-selected
  editor.
- When the Chair first creates an event project, the **Chair creates the
  finance password** (entry + confirmation) and sees a warning that it is for
  the Treasurer/finance team and must not be shared with other members. The
  password is never stored as plain text; it is stored as a salted hash.
- Editing finance requires **unlocking** it with that password. The session
  stays open for **10 minutes**, then locks again; **Lock Now** is available.
  Repeated wrong passwords receive increasing delays and are recorded in the
  audit log.
- The Chair changes the password using the old password. A forgotten-password
  reset is performed by the Chair with confirmation.
- Finance features include division budgets with remaining allowance and
  warnings, itemized budget plans (RAB), categorized income and expenses with
  division, transaction date, payee/vendor, payment method, receipt number,
  and receipt attachments (PDF/image up to 2 MB) with verification status.
  Fund requests run end to end: division submits → Treasurer reviews → Chair
  approves → Treasurer disburses the advance → realization links to a
  transaction → unused difference is returned. The audit trail records
  transactions, budgets, requests, exports, and closing actions with the
  actor; the “Recorded By” column is accurate.
- **Financial Report (Treasurer/Fund Division)**: a table card on the Finance
  page with Category, Description, Amount (IDR), and Notes columns. Income
  closes with Total Income, expenses close with Total Expenses, followed by
  Remaining Balance. Everything is calculated automatically from recorded
  transactions. **Download Financial Report** creates a print-ready,
  finance-only document (HTML; open it in a browser and Print to PDF).
- **Download Report**: a complete print-ready accountability report (HTML;
  open it in a browser and Print to PDF) containing narrative, participants,
  structure, rundown, the Financial Report table, budget plan vs realization
  by division/item, transactions, fund requests, remaining funds, evaluation,
  handover, receipt attachments, and Chair–Treasurer–Advisor approval.
- **Download Excel**: a Treasurer/editor with an unlocked finance session can
  download an `.xlsx` workbook (Summary, Financial Report, Transactions,
  Division Budgets, Budget Plan vs Realization, Fund Requests, Receipts &
  Verification, Audit). The organization structure can be downloaded from
  the Committee page with **Download Structure** (Excel or PNG tree image),
  without finance data or passwords.
- **Event lifecycle**: Preparation → Running → Finished → Accountability
  Reporting → Closed. A closed event is read-only (the report can still be
  downloaded; the Chair can reopen it for an official revision, recorded in
  the audit log). Data is isolated per event (balance, transactions,
  schedules, tasks, and progress do not mix; sample data is separate), and one
  event can be backed up/restored as JSON without the finance password.
- When the Treasurer changes, the former Treasurer becomes a Member, the
  editor list is cleared, and the new Treasurer selects their own editors.

### Committee discussion with a notification bell

- The **Discussion** page is a shared message board for the active
  committee. Messages are stored on the device, included in the event
  backup, and carried by the real-time sync server when it is connected.
- A **bell in the Discussion header** shows a badge with the number of
  unread discussion notifications; tapping it marks them as read. The
  Discussion menu item carries the same badge on Android and desktop.
- New messages from other members that arrive through sync create a
  notification automatically. Your own messages never notify yourself.
  Without a sync server, discussion stays on that device and no
  cross-device notification is sent.

### AI through the Rust MCP server

KalaArtha includes a **Model Context Protocol (MCP) server** written in
**Rust** in [`mcp-server/`](mcp-server/), so an AI assistant can work inside
the group — drafting schedules, balanced task assignments, and committee
structure, and checking schedule conflicts. **AI is prohibited from accessing
finance in any form**; finance is managed only by the human Treasurer.

### AI Proposals

AI output is **not official immediately**. Draft tasks, schedules, team
assignments, and structures from the in-app AI generator or MCP server enter
**AI Proposals** with a clear label and **Awaiting approval** status (with a
pending-count badge). Division heads can review and reassign drafts in their
division; the Committee Chair/Coordinator approves (all at once with a
confirmation summary by division, or one draft at a time) or rejects them.
Only approved items appear on the Kanban board/schedule and activate
reminders; rejected drafts do not become tasks. Regular members cannot
approve, and every decision records who decided and when.

Security is designed in from the start:

- AI can call only the **9 provided tools**; it never freely touches the
  database, files, or shell.
- Caller identity and position come from **human-installed configuration**,
  not from AI claims.
- There is no AI finance tool; legacy finance-tool calls are rejected. AI
  never receives, sees, or enters passwords.
- AI-created/changed schedules, tasks, team assignments, structure, and data
  deletions are always proposals awaiting human approval; AI cannot approve
  its own proposals.
- Every tool call is recorded in the **audit log**.

See [docs/MCP.md](docs/MCP.md) for the full guide. That guide is currently in
Bahasa Indonesia.

### Real-time sync through your own server & MCP/AI settings

In **Settings → Real-Time Integration / Database API**, choose **Local** or
**Real-Time** mode. For real-time sync, deploy the included Rust companion
server (`kalaartha-mcp sync-serve`), create a token with
`kalaartha-mcp gen-sync-token`, copy the URL + token into Settings, tap
**Test Connection**, and event data syncs between devices (the offline queue
syncs when the device is online again; tasks/schedules use last-write-wins;
finance is never silently overwritten; the finance password never syncs).
The token is stored only locally, displayed masked, and excluded from
exports/backups/logs.

The server indicator is always visible in the app bar/sidebar: **Local
mode**, **Server not configured/not tested**, green **Server connected**,
**Waiting to sync**, or red **Server disconnected**. Tap the indicator to
open Settings. Beginner step-by-step guide:
[docs/PANDUAN-SERVER-REALTIME.md](docs/PANDUAN-SERVER-REALTIME.md). The guide
is currently in Bahasa Indonesia; the in-app guide follows the selected
language.

In **Settings → MCP / AI**, configure whether AI is enabled, the MCP server
address, token, connection test, and per-domain permissions (schedule, tasks,
structure/team assignment). AI finance permission is **permanently locked**
and cannot be enabled by anyone: there is no MCP finance tool, and the server
hard-rejects every finance call (including legacy/variant tool names and
argument injection) and records the attempt in the audit log.

Deployment guide and API contract:
[docs/integrasi-realtime-mcp.md](docs/integrasi-realtime-mcp.md) (Bahasa
Indonesia).

### Telegram and Discord reminders

- Schedule and deadline reminders can be sent to **Telegram** and **Discord**
  using the user's own token/webhook, entered in Settings and kept only in
  session memory.

### More

- **Onboarding** with 3 slides on first launch: enter a name and role, or join
  a group directly with an invite code.
- **Profile**: change display name and photo; the profile name is what appears
  in the group member list.
- **Settings**: light/dark/system theme, named accent colors, Bahasa
  Indonesia/English language, online status indicator, Real-Time/Database API
  integration, and MCP/AI.
- **Help**: in-app FAQ and glossary for committee terms and project-management
  theory.
- Data deletion always uses a confirmation dialog and an **Undo** button.
- Smooth animation with *reduced motion* support, large click targets, and
  keyboard navigation.

## Architecture and Self-Hosting Model

KalaArtha is designed to be **self-hosted by every user/group**. No
third-party database server is required, there is no central service account,
and data is not sent to a developer-owned server.

```text
┌────────────────────────────┐
│  Flutter app (Dart)        │  Android · Windows · Linux · macOS
│  Local name + role account │  Persistent data on the user's device
└─────────────┬──────────────┘
              │ Excel / PNG export / backup file
              ▼
        Shared manually between devices

┌────────────────────────────┐      ┌────────────────────────────┐
│  AI assistant (MCP client) │─────▶│  Rust MCP server           │
│  on your device/server     │ stdio│  on your own server        │
└────────────────────────────┘      │  9 tools · role checks ·   │
                                    │  AI Proposals · audit log  │
                                    └─────────────┬──────────────┘
                                                  │ local JSON
                                    ┌─────────────▼──────────────┐
                                    │  Your data folder          │
                                    └────────────────────────────┘
```

- **The app runs fully locally and smoothly without a database server.**
  Groups, members, positions, teams, schedules, tasks, finance transactions,
  notifications, discussion messages, finance audit entries, and AI
  Proposals are stored
  persistently on the device.
- **The Rust MCP server runs on your own computer/server** for AI schedules,
  tasks, and structure. AI is prohibited from accessing finance.
- **Cross-device sync** is available through your own `sync-serve` companion
  server (URL + token in Settings; HTTPS is required for the internet, HTTP
  only for a local network). Sync runs while the app is active. **Honest
  limit:** Flutter app/sync data and MCP server data are currently separate.

Full guide: [docs/DEPLOY-SERVER-SENDIRI.md](docs/DEPLOY-SERVER-SENDIRI.md)
(Bahasa Indonesia).

## Requirements

| Requirement | Purpose |
|---|---|
| **Flutter SDK stable** | Build the app; Dart is included. |
| **Git** | Fetch the code from GitHub/your fork. |
| **Rust via rustup** | Build the MCP server in `mcp-server/`. |
| **Android SDK + JDK 17** | Build your own APK. Android Studio is the easiest way to install them. |
| **Visual Studio 2022 + Desktop development with C++ workload** | Only for building the Windows `.exe` locally. Not required when using GitHub Actions. |

Check commands:

```bash
flutter doctor
flutter pub get
flutter test
cd mcp-server && cargo test && cd ..
```

## Run the App

```bash
git clone <your-fork-or-repository-url>
cd kalaartha
flutter pub get

# Android (connected phone/emulator)
flutter run

# Desktop
flutter run -d windows   # or -d linux / -d macos
```

Without extra configuration, the app runs in **Local Mode**. An optional
OpenAI-compatible AI generator can be configured with `--dart-define` (see
[`.env.example`](.env.example)); without it, the local generator is used.
Never commit real API keys/tokens.

## Build Your Own APK

### Build the APK on your computer

Prerequisites: Flutter SDK, Android SDK, and JDK 17. Check with
`flutter doctor`, then run:

```bash
flutter pub get
flutter build apk --release
```

Universal APK output:

```text
build/app/outputs/flutter-apk/app-release.apk
```

For smaller APKs per CPU architecture:

```bash
flutter build apk --release --split-per-abi
```

Outputs are in the same folder, for example `app-arm64-v8a-release.apk`,
`app-armeabi-v7a-release.apk`, and `app-x86_64-release.apk`. Copy the APK to
an Android phone and open it to install; Android may ask permission to install
from that source. Or install from your computer:

```bash
flutter install --release
# or:
adb install build/app/outputs/flutter-apk/app-release.apk
```

### Build the APK from your GitHub fork

1. Fork this repository to your GitHub account.
2. Open the **Actions** tab in your fork.
3. Select **Build KalaArtha APK**, then click **Run workflow**.
4. When it finishes, download the **KalaArtha-APK** artifact and extract the
   APK.

### Signing for release / Play Store

An APK built without a release keystore uses debug signing and is suitable
for testing, not Play Store release. For your own release:

1. Create your keystore and store it outside the repository.
2. Create a local `android/key.properties` containing `storeFile`,
   `storePassword`, `keyAlias`, and `keyPassword`.
3. Run `flutter build apk --release` again.

`android/key.properties`, `.keystore` files, and `.jks` files are covered by
`.gitignore`. **Never commit a keystore or its password to GitHub.** For the
Play Store, the usual format is an App Bundle:
`flutter build appbundle --release`.

## Deploy Your Own MCP Server

```bash
cd mcp-server
cargo build --release
cargo test
./target/release/kalaartha-mcp --help
```

The MCP server runs over stdio and is normally invoked by an AI app on the
same computer/server. Docker, systemd, per-user token, backup, and network
security examples are in
[docs/DEPLOY-SERVER-SENDIRI.md](docs/DEPLOY-SERVER-SENDIRI.md) and
[docs/MCP.md](docs/MCP.md) (Bahasa Indonesia).

## Build the Windows .exe

Fork/upload this project to your GitHub, open **Actions**, select
**Build KalaArtha Windows (.exe)**, click **Run workflow**, then download the
**KalaArtha-Setup** artifact: one `KalaArtha-Setup.exe` installer (click,
install per-user without admin, done; Desktop/Start Menu shortcuts and an
uninstaller are included). The **KalaArtha-Windows** artifact (Release-folder
zip) remains available for running without installation. The installer is not
code-signed, so Windows SmartScreen may appear — click **More info → Run
anyway** only if you trust the source. Details:
[docs/PANDUAN-PUBLISH-GITHUB.md](docs/PANDUAN-PUBLISH-GITHUB.md) and
[docs/PANDUAN-BUILD-EXE.md](docs/PANDUAN-BUILD-EXE.md) (Bahasa Indonesia).

## Security and Role Model

| Area | Rule |
|---|---|
| Create a group | Anyone; the creator becomes Chair |
| Invite code | Unique per group; only the Chair can generate a new code |
| Change positions / appoint Treasurer | Chair |
| Schedules | Created/changed by Coordinator or Chair |
| Finance | Owned by the Treasurer; editors selected by the Treasurer; Chair-created password unlock required |
| Finance password | Created by the Chair when the event project is created, only for the Treasurer/finance team; stored as a salted hash; 10-minute session; wrong attempts are rate-limited |
| AI (MCP) | Only through 9 tools; AI prohibited from finance; AI does not know passwords; everything is audit-logged |
| Data | Stored locally/on your own server; no required third-party service |
| Secrets | No embedded API keys/tokens/passwords; tokens come from the user and must not be committed |

Full details: [SECURITY.md](SECURITY.md).

## Folder Structure

```text
kalaartha/
├── android/              # Android project for APK builds
├── lib/                  # Flutter app (Dart)
│   ├── main.dart         # App entry point
│   ├── committee.dart    # Committee groups, invites, members, positions
│   ├── finance_password.dart  # Finance password hash & session
│   ├── state.dart        # State, local persistence, access rules
│   ├── l10n/             # Bahasa Indonesia / English app strings
│   ├── pages/            # Home, Committee, Schedule, Tasks, Finance, etc.
│   ├── services/         # Local/optional AI, reminders, Excel/report export
│   └── widgets/          # Shared UI components
├── mcp-server/           # Rust MCP + real-time sync server for self-hosting
│   ├── Dockerfile        # MCP server image
│   ├── docker-compose.yml
│   ├── src/              # Tools, security, storage, audit log, sync
│   └── tests/            # MCP stdio integration tests
├── docs/                 # Deployment, MCP, publishing, .exe guides
│   └── screenshots/      # Real app screenshots
├── test/                 # Flutter tests
├── assets/               # App logo
└── .github/workflows/    # APK and Windows .exe builds
```

## Cost

KalaArtha is designed to be usable **for free**. Honest breakdown:

| Need | Cost |
|---|---|
| Local app (Local Mode) | **Free** — no KalaArtha license fee (MIT), no third-party database cost |
| Public GitHub repository + GitHub Actions `.exe`/APK builds | **Free** within GitHub's fair-use limits for public repositories |
| Self-hosting on a home/campus computer or server | **Free**, apart from your own electricity and internet |
| Renting a VPS + domain (optional) | Paid — a small VPS is commonly around **IDR 50,000–150,000/month** and a domain around **IDR 100,000–200,000/year**. This is only an **estimate range**, not a fixed price; provider prices differ and can change. Limited free options exist from some providers, but their terms and quotas can change at any time |
| Installing the APK directly on a phone (sideload) | **Free** |
| Official Google Play Store publishing (optional) | Google Play developer registration is a **one-time fee** (currently US$25) if you want official publishing; it is not required |

There is no mandatory cost to use KalaArtha. Costs appear only if you choose
to rent a VPS/domain or publish to the Play Store.

## Collaboration / Contributing

Support and contributions are welcome:

- **Star ⭐ and fork** this repository so more committees can benefit.
- **Report bugs / suggest features** through **Issues** (include reproduction
  steps and screenshots when possible).
- **Discuss** ideas and questions through **Discussions** if the repository
  owner enables it.
- **Send code**: fork → create a branch → change → run tests → open a
  **Pull Request**. See [CONTRIBUTING.md](CONTRIBUTING.md).

### Who should be a GitHub collaborator?

| Role | Suggested GitHub access |
|---|---|
| Project owner / development committee Chair | **Admin** |
| Core developer (writes code regularly) | **Write** or **Maintain** |
| Reviewer / documentation | **Read** or **Triage** |
| Regular committee member | **No GitHub collaborator access needed** — just join the group in the app with invite code `KALA-XXXXXX` |

Collaborators are only for people developing the **code**, not for using the
app.

To add a collaborator (repository owner): open the repository on GitHub →
**Settings → Collaborators → Add people** → enter username/email → choose a
role → send the invitation. That person must accept before they can push.

### Short contribution rules

- **Never commit secrets**: MCP tokens, finance passwords, real `.env` files,
  keystores (`.jks`/`.keystore`), and `android/key.properties` must not enter
  the repository.
- Run `flutter test` and `cargo test` before opening a Pull Request.
- **AI must not touch finance** — do not add AI tools/features for
  transactions, budgets, or finance passwords.
- **The finance password is only for the Treasurer** and Treasurer-selected
  editors; do not create shortcuts around this rule.
- AI Proposals must keep waiting for human approval (Chair/Coordinator).

## Testing

```bash
flutter analyze --no-fatal-infos
flutter test
cd mcp-server && cargo test
```

## Documentation

- [docs/PANDUAN-SERVER-REALTIME.md](docs/PANDUAN-SERVER-REALTIME.md) —
  beginner guide to connecting the real-time server and reading the indicator
  (Bahasa Indonesia).
- [docs/DEPLOY-SERVER-SENDIRI.md](docs/DEPLOY-SERVER-SENDIRI.md) — deploy the
  MCP server and data on your own server (Bahasa Indonesia).
- [docs/MCP.md](docs/MCP.md) — Rust MCP server and AI (Bahasa Indonesia).
- [docs/integrasi-realtime-mcp.md](docs/integrasi-realtime-mcp.md) —
  real-time/MCP integration and API contract (Bahasa Indonesia).
- [docs/PANDUAN-PUBLISH-GITHUB.md](docs/PANDUAN-PUBLISH-GITHUB.md) —
  publish/fork on GitHub, Releases, APK, .exe, and collaborators (Bahasa
  Indonesia).
- [docs/PANDUAN-BUILD-EXE.md](docs/PANDUAN-BUILD-EXE.md) — Windows build
  (Bahasa Indonesia).
- [SECURITY.md](SECURITY.md) — security model.
- [CONTRIBUTING.md](CONTRIBUTING.md) — how to contribute and collaborate.

## License

This project is licensed under the [MIT License](LICENSE).
