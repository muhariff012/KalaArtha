# Contributing to KalaArtha

Thank you for helping. KalaArtha is an open-source (MIT) committee app
that each user deploys themselves on their own device/server — no
third-party service is required.

## How to contribute

1. **Star ⭐ and fork** this repository.
2. **Report bugs / suggest features** through the **Issues** tab:
   include reproduction steps, the expected result, the actual
   result, and a screenshot if you can.
3. **Discuss** ideas in the **Discussions** tab if the repo owner has
   enabled it.
4. **Submit code**:
   - Fork the repository, then clone your fork.
   - Create a new branch, for example `fix/schedule-conflict` or
     `feature/new-export`.
   - Make small changes focused on one thing.
   - Run the tests (see below) until they pass.
   - Push the branch to your fork, then open a **Pull Request** to
     this repository's `main` branch and explain your change.

## Running the tests

Neutral requirements: Flutter SDK, Git, Rust (via rustup), Android
SDK + JDK 17 for the APK, Visual Studio C++ only for a local `.exe`
build.

```bash
flutter pub get
flutter analyze --no-fatal-infos
flutter test
cd mcp-server && cargo test
```

## Important rules

- **Never commit secrets**: MCP tokens, the finance password, a real
  `.env` file, Android keystores (`.jks`/`.keystore`), and
  `android/key.properties` must not enter the repository. Use
  `.env.example` for variable names without real values.
- **AI must never touch finance.** Do not add MCP tools or AI
  features for transactions, budgets, fund requests, or the finance
  password.
- **The finance password is only for the Treasurer** and the editors
  the Treasurer selects. The Chair does not automatically have
  finance editing access.
- **AI proposals wait for human approval** (Chair/Coordinator) before
  becoming official schedules/tasks. AI must not approve its own
  proposals.
- Member photos come only from each member's own account profile.
- Do not claim features that do not exist yet in the README/docs —
  state the honest limits.

## GitHub collaborators

Collaborators are only for people who develop the **code**, not for
using the app. Ordinary committee members simply join a group in the
app with an invite code (`KALA-XXXXXX`).

| Role | Suggested access |
|---|---|
| Project owner | Admin |
| Core developers | Write / Maintain |
| Reviewers / documentation | Read / Triage |

The repo owner adds collaborators via **Settings → Collaborators →
Add people**, and that person accepts the invitation.

## Cost

Using and developing KalaArtha is free (MIT). A public GitHub
repository and Actions builds for the `.exe`/APK are free within
GitHub's reasonable limits. Deploying on your own computer/server is
free apart from electricity + internet; costs only appear if you rent
a VPS/domain or publish officially to the Google Play Store (one-time
developer registration fee). Estimated ranges are in the **Cost**
section of [README.md](README.md).
