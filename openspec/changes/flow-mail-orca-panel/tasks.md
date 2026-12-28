# Tasks: flow-mail-orca-panel

## 1. JSON from `flow-mail-ui`

- [x] 1.1 Tests in `tools/flow-mail.test.sh` for every scenario of the first
  requirement; the `vb` stub models `channels` and a channel read. RED.
- [x] 1.2 `flow-mail-ui --json`. GREEN.

## 2. The panel

- [x] 2.1 `tools/flow-mail-panel.test.sh`, and the plugin's own tests for worker and
  panel. RED.
- [x] 2.2 Manifest, protocol, worker, panel. GREEN.
- [x] 2.3 CI line, README of the plugin, `CHANGELOG.md`.

## 3. Checks

- [x] 3.1 All suites, `flow-mail-panel.test.sh` with Orca (output into the PR), shellcheck, type check, `openspec validate --all`.
- [x] 3.2 A PNG against the real board and one with the board unreachable;
  `orca plugin inspect`.
- [x] 3.3 Code review of the diff and a security check.
