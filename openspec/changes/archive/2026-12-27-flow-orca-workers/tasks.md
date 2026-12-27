# Tasks: flow-orca-workers

## 1. Tests first (RED)

- [x] 1.1 `tools/flow-stubs/orca`; `tools/flow-scripts.test.sh` O: worker start,
      lock before the start, who takes it, liveness, failed start, `--here`,
      plain shell, `flow-done` and the message after the merge.
- [x] 1.2 P: a blocked planned change is not offered.
- [x] 1.3 Q: no answer from Rex or Orca removes nothing; findings of the two
      plan reviews.

## 2. Implementation (GREEN)

- [x] 2.1 `flow-lib`: block, Orca CLI, liveness. The other scripts use the block.
- [x] 2.2 `flow-start`, `flow-session-start`, `flow-session-end`, `flow-done`.
- [x] 2.3 `flow-next`, `flow-panes`, `flow-cleanup`.
- [x] 2.4 Skill, `CHANGELOG.md`, ADR-0038. Suites green, shellcheck clean.

## 3. Live

- [x] 3.1 A plan of two dependent changes, orchestrated from an Orca chat, Claude
      Code workers. 2026-12-27, throwaway repository, `gh` replaced by a local
      fake: the second started after the first had merged.
- [x] 3.2 A worker's question reaches the orchestrator, the answer the worker.
- [x] 3.3 After the install: a Codex worker takes its lock, commits and reports.
      2026-12-27, throwaway repository.
- [x] 3.4 After the install: a change in a real repository, with a real PR.
      2026-12-27: worker, PR, merge, epic closed, orchestrator told.
