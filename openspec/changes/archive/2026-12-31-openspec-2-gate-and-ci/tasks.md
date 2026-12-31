# Tasks: openspec-2-gate-and-ci

- [x] 1.1 `tools/openspec-cli.test.sh`: the gate against the installed CLI, and the pins of
      both workflows. Red first: the published workflow has no pin.
- [x] 1.2 Pin 2.5.0 in `.github/workflows/openspec-gate.yml` and in the published
      `openspec-gate.ci.yml`. CI runs the new test.
- [x] 1.3 `CHANGELOG.md`, with what 2.5.0 newly refuses.
- [x] 1.4 Validate the other repositories with 2.5.0, read-only, and report failures.
- [x] 2.1 Code review by another vendor and security check of the diff.
- [x] 2.2 Full suite with 1.6.0 and 2.5.0.
- [x] 2.3 Archive, open the PR, get checks green. No merge.
