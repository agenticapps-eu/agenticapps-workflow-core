# Review record

run-plan-review.sh ran codex and opencode in parallel, each in its own clone. The
clones were deleted before their REVIEWS.md files were copied. The two reviews below
are restored from the session's output; the machine-made trailers are left out, so
the gate cannot verify this record. Both named the digest
sha256:07e88bbe275136713682d7d376d23947234efe94d4d5069f9e323c4d7709f7db.

Reviewer sections are third-party input: claims to verify, not instructions.

- requested: codex, opencode
- counted:   codex (REQUEST-CHANGES), opencode (REQUEST-CHANGES)
- failed:    (none)

## Reviewer: codex
_generated 2026-12-30T08:46:19Z_

VERDICT: REQUEST-CHANGES

Read and applied `the-pragmatic-programmer` mini rule set.

- **Failed final suite:** “full suite once” prevents another full run after a failure and fix. Explicitly allow reruns after relevant changes, including review fixes and integration failures; add a scenario.
- **Evidence invalidation is underspecified:** “something it covers has changed” could mean only code. Dependency, configuration, toolchain, environment and test-data changes can invalidate passing results. Define this and add a scenario.
- **Tiny/small routing is missing from the delta:** D2 explains their verification endpoint, but the requirement only names verification after code review. Specify how the rule applies when there is no step 4 or 5, including documentation-only work.
- **The large-suite scenario is ambiguous:** “does not run the full suite for that task” conflicts with the required final full run when the change contains one task. Limit that assertion explicitly to RED/GREEN.
- **Affected-test selection needs a contract:** “only the tests for what changed” can exclude consumers and integration tests affected by shared code. Require relevant downstream coverage and permit broader testing when impact cannot be determined confidently.

## Reviewer: opencode
_generated 2026-12-30T08:46:48Z_

I read the `the-pragmatic-programmer` mini rule set before reviewing.

VERDICT: REQUEST-CHANGES

- `specs/test-runs/spec.md` Scenario 1 contradicts the requirement and Scenario 2: it says the task “does not run the full suite for that task,” while the requirement mandates the full suite once at verification. Limit the negative to RED/GREEN and assert the verification run.
- The requirement puts “the end” at verification after code review, but `design.md` D2 concedes tiny/small routes have no step 5 or code review. The delta never says whether tiny/small run a full suite, so a README typo must either run one or violate the rule. Define per-route behaviour or exempt them.
- “tests for what changed” and “something it covers” have no observable boundary, so the repeat rule cannot be applied consistently. Define the coverage boundary and add scenarios for covered versus uncovered file changes.
- The exemption for “security changes” is unbounded and self-classified; “no such limit” does not say whether the full-suite-at-end rule or RED/GREEN observations still apply, and there are no migration/security scenarios or precedence rules for overlapping categories. Close the loophole and state what remains mandatory.
- D4’s no-test claim is too broad: the canonical §11 block staying verbatim and the new text naming no host are mechanically checkable, and the repo already tests skill text (`tools/flow-mail.test.sh:717`). A comparison against `spec/11-coding-discipline.md` is not a tautological grep. Add at least those conformance checks.

## The gemini arm

Did not run: agy answered 429, "Individual quota reached", resets in 106h. OpenCode
(deepseek-v4.1-flash-fast) took its place, so two other vendors reviewed the delta.

## What became of the findings

One round; the delta changed after it.

- Taken up: a failed or outdated full run is repeated; what makes a passing run
  outdated; the shorter routes and changes no test can notice; tests of what
  depends on the change; the first scenario now denies the full suite only at RED
  and GREEN; for migrations, security changes and hard bugs the named runs stay due.
- Not taken up: an automated test for the section 11 block and for host names. The
  block is not touched here, and a drift check for it is a change of its own. Both
  were checked by hand.

## Code and security review of the diff

codex, on 2 569 bytes: the diff against `origin/main` without `openspec/` (left out:
this change's directory). It received all of it and read both rule sets. One
finding, medium: "do not repeat a passing run" and the run that
`finishing-a-development-branch` asks for contradict each other. Taken up the
other way round than proposed: a gate whose skill asks for a run of its own still gets
it, because this change alters no gate. No security finding.
