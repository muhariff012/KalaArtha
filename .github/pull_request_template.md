## Summary

Describe this change in 1-3 sentences and the problem it solves.
Link the related Issue if any, for example `Closes #12`.

## Changes

- 
- 

## How to test

Run and check what applies:

- [ ] `flutter pub get`
- [ ] `flutter analyze --no-fatal-infos` (0 errors, 0 warnings)
- [ ] `flutter test` (all pass)
- [ ] `cd mcp-server && cargo test` (all pass, if the MCP server changed)
- [ ] Tried manually in the app: describe the steps here

## Checklist

- [ ] The change is small and focused on one thing.
- [ ] **No secrets committed**: no tokens, passwords, real `.env`
      files, Android keystores, or `android/key.properties`.
- [ ] **AI does not touch finance**: this change adds no AI tool or
      feature for transactions, budgets, fund requests, or the
      finance password.
- [ ] The finance password stays only with the Treasurer and selected
      editors; AI proposals still wait for human approval.
- [ ] Before/after screenshots attached if the UI changed.
- [ ] README/docs updated if app behavior changed, without claiming
      features that do not exist yet.
