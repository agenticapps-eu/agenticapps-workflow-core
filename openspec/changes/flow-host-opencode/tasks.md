# Tasks: flow-host-opencode

- [x] 1.1 The plugin, tests first.
- [x] 1.2 `bind-flow.sh` installs, checks and removes it; `install.sh --check` reports
      it. Tests first.
- [x] 1.3 `flow-start`, `flow-lib` and the session hooks know `opencode`. Tests first.
      Versions.
- [x] 1.4 ADR-0040, `docs/HOW-IT-FITS-TOGETHER.md`, `CHANGELOG.md`. All suites green,
      shellcheck clean.
- [x] 1.5 Real runs with `opencode-go` in a scratch HOME: epic in context, variables,
      lock taken and released; a commit refused while `openspec validate --all` is red
      and accepted after; `run-plan-review.sh --implementing-host opencode`.
- [ ] 1.6 Code and security review of the diff.
