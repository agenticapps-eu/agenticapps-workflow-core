# Tasks: flow-mail-orca-panel-write

## 1. The script

- [x] 1.1 Tests in `tools/flow-mail.test.sh` for the added requirement; the `vb` stub
  models `actors`. RED.
- [x] 1.2 `flow-mail-ui --json profiles | reply | post | post-to | mark`. GREEN.

## 2. The panel

- [x] 2.1 Tests for worker and panel: reply, mark, new message, drafts, failures. RED.
- [x] 2.2 Protocol, worker, panel, scenarios for `orca plugin check`. GREEN.
- [x] 2.3 Manifest 0.2.0, README of the plugin, `CHANGELOG.md`.

## 3. Checks

- [x] 3.1 Full suite, `orca plugin test` and `check`, type check, shellcheck,
  `openspec validate --all`.
- [x] 3.2 A PNG from `orca plugin shot --scenario`; the access list from `orca plugin inspect`.
- [x] 3.3 Code review of the diff and a security check.
