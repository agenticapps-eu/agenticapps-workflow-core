# Design: ask-donald-rule

## D1. The rule stands in `agentic-apps-workflow`

`flow-beads` applies only in a repository with a store, and the problem exists in
every repository. Stating it in both was the alternative; two copies drift.

## D2. Ready work comes first

`flow-beads` says to record a question and continue with what is ready. The rule
keeps that order. A question tool that blocks the session waits until nothing is left
that can go on without the answer; a channel that does not block is used at once.
Always asking at once was the alternative; the ready work would stand still.

## D3. What counts as a request

Only what the work waits for. A closing offer or the report of an open PR is not
one. Otherwise every session would end with a question, and the state would again
say nothing.

## D4. No automated test

The rule governs what an agent does at the end of a turn. A test that greps the skill
for its own words would only repeat them. Checked by hand: the section 11 block is
unchanged and the new text names no host.
