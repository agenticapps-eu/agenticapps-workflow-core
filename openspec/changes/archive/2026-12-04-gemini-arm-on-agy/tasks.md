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

- [x] 3.1 Plan review (`run-plan-review.sh`), then Stage-2 code review.
      Plan review: gemini and codex counted, both REQUEST-CHANGES, findings
      declined by the operator (REVIEWS.md). Rebased onto `07e5e33` on
      2026-12-04; the one conflict was two new CHANGELOG entries, both kept.
      Stage-2 on 2026-12-04, in-session at the operator's word, by a fresh
      reviewer given only the review input (skill 4.4.0 rule) and this change
      by path, with `the-pragmatic-programmer` and `refactoring` (read both).
      Input at `6e7cf0e`: full diff 33 752 bytes, review input 19 168 bytes,
      left out the four files of this change directory; whole input received.
      Verdict: with fixes, no critical. Folded in, test first: `jq -s` lost
      the review when agy printed one non-JSON line (now `fromjson?` per line,
      row added); the agy-only scenario passed only on machines without a
      Gemini CLI (row with a cut PATH, fails on 1.3.1 here); stream-json flags
      and gemini in the default set now asserted; a stderr comment that
      overstated what the producer shows; three over-long lines. Left: no
      timeout row for the gemini arm (the reviewer's hand check exited 4); a
      non-SUCCESS result with text, and no temp-file trap — both within the
      error-handling findings the operator declined at plan review.
- [x] 3.2 `openspec validate --all` green; archive; PR.
- [x] 3.2a Reads scoped to the repository, at the operator's word on
      2026-12-05, after a security check on the PR flagged `read_file(*)` and a
      deny list that let unlisted tool kinds through. RED: two section F rows,
      28 passed, 2 failed. GREEN: 30/0; producer harness 70/0. agy ranks deny
      over allow whatever the path, so a read outside the repository falls to
      agy's default ask, which headless mode auto-denies by ending the turn
      empty: exit 1, review not counted. Live on agy 1.5.24: a canary file
      outside the repository was read under the old rules and not under the
      new ones (exit 1, canary in neither stream); a read inside the
      repository from a subdirectory still answered. The spec scenario and
      delta changed with it, so the REVIEWS.md digest is now stale.
- [ ] 3.3 `./install.sh` from `main` after merge, then
      `tools/reviewer-cli-conformance.sh --family`.
