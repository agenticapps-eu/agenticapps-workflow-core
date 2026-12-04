# Tasks

## 1. Test first

- [x] 1.1 RED: `tools/code-review-input.test.sh`. It extracts the `git diff`
      lines from the *What code review reads* block in
      `skills/agentic-apps-workflow/SKILL.md` and runs them on a scratch
      repository whose branch changes `src/a.ts`, a `linguist-generated`
      fixture, a `linguist-generated=false` lock file and files under
      `openspec/`. Assert: the input holds `src/a.ts` and the lock file, not the
      fixture and not `openspec/`; the left-out list names the fixture and both
      `openspec/` paths and nothing else; `.gitattributes` itself stays in the
      input; a repository with no `.gitattributes` leaves out only
      `openspec/`. Run it and see it fail because the block does not exist.

## 2. The rule

- [x] 2.1 `SKILL.md`: a *What code review reads* paragraph after "Code-review is
      yours to pass", carrying the fetch and the two commands, the
      requirements-by-path rule (proposal, tasks, spec deltas),
      the size line and left-out list for the record, and the 200 000-byte rule
      for sessions that use vendors. Version 4.3.0 → 4.4.0.
- [x] 2.2 GREEN: `tools/code-review-input.test.sh` passes.
- [x] 2.3 CI runs the test (`.github/workflows/openspec-gate.yml`).
- [x] 2.4 ADR-0033: `linguist-generated` is the marker, with the rejected
      alternatives.
- [x] 2.5 `CHANGELOG.md` entry under Unreleased.

## 3. Close

- [ ] 3.1 Republish: run `./install.sh` after merge; the skill is symlinked into
      every host, so this only confirms the links resolve to 4.4.0.
- [x] 3.2 Stage-2 code review by the new rule. Run in this session at the
      operator's word (2026-12-04), not in a cleared one: a fresh reviewer
      given only the review input, the change's proposal, tasks and spec delta
      by path, and `the-pragmatic-programmer` and `refactoring` (it reported
      reading both). No external vendor.
      Input at `c06fc86` against `origin/main` `e9ac6d8`: full diff 22 719
      bytes, review input 10 256 bytes (5 files). Left out:
      `openspec/changes/code-review-input/{REVIEWS.md,proposal.md,tasks.md}`,
      `.../specs/code-review-input/spec.md`. No generated paths; core marks
      none. Under 200 000 bytes, so the vendor rule does not apply. The
      reviewer received the whole input.
      Verdict: with fixes, no critical findings. Folded in, test first:
      `attr:linguist-generated` matched only the bare form, so `=true` paths
      stayed in the input and were missing from the left-out list (important;
      now both forms); no test told the merge-base range from a plain one
      (important; `origin/main` now moves after the branch is cut); pathspecs
      narrowed when run from a subdirectory (now `:/` and `top`); no
      `origin/main` (one clause); "reads only the diff" now "the review input
      below"; the test requires exactly one input and one left-out line; ADR
      line over 80 columns; `|| exit 2` on the scratch push. Left: the
      scenarios on requirements-by-path, the record and the vendor threshold
      rest on prose alone. They govern how a session conducts a review, which
      nothing enforces (ADR-0027), so no test exists for them by design.
- [x] 3.3 `openspec validate --all` green; archive; PR.
