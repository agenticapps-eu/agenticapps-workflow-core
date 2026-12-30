# Design: single-full-run-at-close

## D1. The override stands in the workflow skill

`finishing-a-development-branch` is upstream and rejects an earlier run of the session:
"A green run only proves the tree it ran on." The rule keeps that argument. The run
counts only for the tree it ran on, and the session shows that nothing the run depends
on differs. Editing the upstream skill was the alternative; an update would undo it.

## D2. The proof is command, result and commit

The commit makes the claim checkable: `git diff --name-only <commit>` and `git status`
list what changed since, uncommitted files included. That works only when the commit
holds what was tested, so a run with uncommitted files does not count. Git does not show
installed dependencies or the environment; the session has to know that they are the
same, and otherwise runs again. The three facts go into the PR body, because that is what
branch close writes, and into the report to the user when a local merge has no PR.

A file with a hash of the tested state was the alternative. It would be a mechanism for
something a commit already identifies.

## D3. The archive lies between the two

Step 6 changes `openspec/` after the run of step 5. In most repositories no test reads
that directory and the run still counts. In this repository `tools/spec-placement.test.sh`
reads `openspec/specs/`, so an archive that changes a spec means a second run. That is
the rule at work, not an exception. Running only the affected tests was the alternative;
the decision says that branch close runs the suite again.

## D4. Not a decision record

The rule is one paragraph in one skill and easy to take back, so it stands here.

## D5. No automated test

As in `skill-test-run-limits`: the text tells a session how to work, and a test that
greps it for its own words would only repeat them. Checked by hand instead: the section
11 block is still verbatim, and the new text names no host.
