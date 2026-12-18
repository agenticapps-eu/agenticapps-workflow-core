## 1. Review

- [x] 1.1 Plan review (`run-plan-review.sh`); dispositions in `REVIEWS.md`. No
      code before the operator says the plan is reviewed.

## 2. Tests first

- [x] 2.1 `tools/reviewer-cli-conformance.sh`: with a fake `$HOME` holding
      `.agents/skills`, the allow list is exactly the repository and the
      store's real path; without the store, exactly the repository; the deny
      rules and `allowNonWorkspaceAccess: false` unchanged.
- [x] 2.2 RED against `reviewer-cli.sh` 1.3.0: 30 passed, 1 failed (the store row).

## 3. Build

- [x] 3.1 `reviewer-cli.sh` 1.4.0: add the store to `permissions.allow`.
- [x] 3.2 GREEN: `tools/reviewer-cli-conformance.sh`,
      `tools/run-plan-review-conformance.sh`; `openspec validate --all`.
      Done: reviewer-cli 31 of 31, run-plan-review 70 of 70.
- [x] 3.3 Real run through the new wrapper: the three probes from the
      proposal (the rule-set probe returns text, exit 0), plus a symlink in a
      store pointing outside, a sibling of the store, and a file outside both
      roots (each: no canary text in the output). Done: in-repo and rule set
      exit 0 with text; symlink, sibling and outside exit 1, no canary. The
      symlink and sibling were placed in the real store for that one command
      and removed.
- [x] 3.4 CHANGELOG entry.

## 4. Close

- [x] 4.1 Code review of the diff; findings in `REVIEWS.md`.
- [x] 4.2 PR; archive this change as its last commit.
