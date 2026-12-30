# Tasks: flow-host-vibe

- [x] 1.1 `flow-vibe-hook`, the session scripts and `flow_host` know `vibe`. Tests first.
- [x] 1.2 `bind-flow.sh` installs, checks and removes the plugin; `install.sh --check`
      reports it. Tests first.
- [x] 1.3 `flow-start` starts Vibe in Orca and in Rex. Tests first.
- [ ] 1.4 ADR-0042, `docs/HOW-IT-FITS-TOGETHER.md`, `CHANGELOG.md`, versions.
- [ ] 1.5 Real Vibe in a scratch HOME with the bound plugin and the stand-in model: epic
      in context, variables, lock taken and released, a reviewer below it; a commit refused
      while `openspec validate --all` is red and accepted after.
- [ ] 1.6 Code and security review of the diff. All suites green, shellcheck clean.
