# Tasks

## 1. Tests first

- [x] 1.1 `tools/reviewer-cli-conformance.sh`: an `agy` stub that speaks
      stream-json, a `gemini` stub that records being called, section F.
- [x] 1.2 RED: section F against 1.2.0 — 19 passed, 7 failed.

## 2. The change

- [x] 2.1 `reviewer-cli.sh` 1.3.0: the `gemini` arm on `agy`.
- [x] 2.2 `run-plan-review.sh` 1.3.2: installed-check follows the binary.
- [x] 2.3 GREEN: both conformance harnesses.
- [x] 2.4 One real review through the wrapper, and one run that asks for a
      write and a shell command and gets neither.

## 3. Close

- [ ] 3.1 Plan review (`run-plan-review.sh`), then Stage-2 code review.
- [ ] 3.2 `openspec validate --all` green; archive; PR.
- [ ] 3.3 `./install.sh` from `main` after merge, then
      `tools/reviewer-cli-conformance.sh --family`.
