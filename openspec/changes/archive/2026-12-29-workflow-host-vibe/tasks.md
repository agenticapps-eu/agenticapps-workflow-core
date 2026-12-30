# Tasks: workflow-host-vibe

- [x] 1.1 `bind-openspec-tools.sh`: host `vibe` and `--check`. Tests first.
- [x] 1.2 `install.sh`: host `vibe` and the check call; line budget 225. Tests first.
- [x] 1.3 `run-plan-review.sh` and `openspec-change-gate.sh` accept `vibe` as
      implementing host, not as reviewer. Conformance rows first.
- [x] 1.4 Docs and `CHANGELOG.md`.
- [x] 1.5 Vibe's own loader finds every skill once in a scratch HOME; a commit is
      refused while `openspec validate --all` is red and passes afterwards.
- [x] 1.6 Code and security review of the diff.
