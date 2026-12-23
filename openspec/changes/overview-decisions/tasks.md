# Tasks: overview-decisions

## 1. Tests first (RED)

- [x] 1.1 `tools/flow-overview.test.sh`: every scenario of the delta, for Claude Code
  and Codex; the cases of the mod's store go.

## 2. Implementation (GREEN)

- [x] 2.1 `flow-overview`: decisions from design, new records and beads; the store
  reader goes. Version 1.1.0.
- [x] 2.2 `CHANGELOG.md`; the bd stub models `updated_at` and `close_reason`.

## 3. Checks

- [x] 3.1 All suites, shellcheck, `openspec validate --all`.
- [x] 3.2 Code review of the diff by two other vendors; security check.
- [x] 3.3 A real store and a real change, read-only: right decisions, and the time.
