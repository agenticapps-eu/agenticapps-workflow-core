# Tasks: flow-agent-overview

## 1. Tests first (RED)

- [ ] 1.1 Stubs: `rex` models panels (`block new`, `call`, `close`, `ls`) and can
  fail or hang; `ps` answers for terminals, commands and environments.
- [ ] 1.2 `tools/flow-overview.test.sh`: every scenario of the `flow-overview`
  spec, and the binder's.
- [ ] 1.3 `flow-bind`, `flow-scripts` and `install` tests: the Stop group, the
  hooks' calls, the binder call and the budget of 223.

## 2. Implementation (GREEN)

- [ ] 2.1 `flow-lib`: `by_deadline` from `flow-mail`, the branch-to-change rule from
  `flow-session-start`, and `overview`.
- [ ] 2.2 `flow-overview`; `flow-session-stop`; calls in `flow-session-start` and
  `flow-session-prompt`.
- [ ] 2.3 Plugin in core with values and times kept per pane; `bind-flow-overview.sh`;
  `install.sh`.
- [ ] 2.4 `bind-flow.sh`: the Stop group. ADR-0037.
- [ ] 2.5 `CHANGELOG.md`; all suites green, shellcheck clean.

## 3. Live

- [ ] 3.1 Isolated Rex server: open, fill, toggle, late write, close with the pane; capture.
- [ ] 3.2 Donald's Rex, one new Claude Code and one new Codex session, after he
  installed: panel opens with repo, branch, flow and beads; ctx changes.

## 4. Review, archive, ship

- [ ] 4.1 Code review of the diff by another vendor; security check.
- [ ] 4.2 Archive; validate green.
- [ ] 4.3 PR; logbook entry; order status.
