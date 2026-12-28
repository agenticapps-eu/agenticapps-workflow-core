# Tasks: flow-done-rerun-and-wording

- [ ] 1.1 Without a lock, `flow-done` keeps the done record of this branch and only
      sets `merged: false`. Tests first in `tools/flow-scripts.test.sh`.
- [ ] 1.2 `--blocked` and an open PR, with and without `--no-wait`, get their own
      closing text. Tests first.
- [ ] 1.3 Version 1.1.3, skill and `CHANGELOG.md`. Suites green, shellcheck clean.
- [ ] 1.4 Code and security review of the diff.
