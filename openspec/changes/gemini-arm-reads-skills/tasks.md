## 1. Review

- [ ] 1.1 Plan review (`run-plan-review.sh`); dispositions in `REVIEWS.md`. No
      code before the operator says the plan is reviewed.

## 2. Tests first

- [ ] 2.1 `tools/reviewer-cli-conformance.sh`: with a fake `$HOME` holding
      `.agents/skills`, the allow list is exactly the repository and the
      store's real path; without the store, exactly the repository; the deny
      rules and `allowNonWorkspaceAccess: false` unchanged.
- [ ] 2.2 RED against `reviewer-cli.sh` 1.3.0; counts here.

## 3. Build

- [ ] 3.1 `reviewer-cli.sh` 1.4.0: add the store to `permissions.allow`.
- [ ] 3.2 GREEN: `tools/reviewer-cli-conformance.sh`,
      `tools/run-plan-review-conformance.sh`; `openspec validate --all`.
- [ ] 3.3 Real run through the new wrapper: the three probes from the
      proposal (the rule-set probe returns text, exit 0), plus a symlink in a
      store pointing outside, a sibling of the store, and a file outside both
      roots (each: no canary text in the output).
- [ ] 3.4 CHANGELOG entry.

## 4. Close

- [ ] 4.1 Code review of the diff; findings in `REVIEWS.md`.
- [ ] 4.2 PR; archive this change as its last commit.
