# The full run at the end also counts at branch close

Linear issue: none. Donald's decision of 2026-12-30.

## Why

A session runs the full suite at step 5 and again at branch close, because
`finishing-a-development-branch` asks for a run of its own. When nothing changed in
between, the second run shows nothing new.

Separately, `writing-plans` saves to `docs/superpowers/plans/` by default, and the
workflow does not say that a plan belongs in the change.

## What changes

**This changes a gate.** Branch close no longer always gets a run of its own.

- `agentic-apps-workflow` 4.7.0 -> 4.8.0, *Test runs*: the full run from the end counts
  at branch close while nothing it depends on has changed since: code, tests, test data,
  configuration, dependencies, environment. If something changed, or the session cannot
  tell, branch close runs the suite again.
- The earlier run is proven by its command, its result and the commit it ran on, with
  nothing uncommitted. The session compares that commit with the present state and names
  all three at branch close, in the PR body when there is one. Without that proof the run does not count.
- The same skill says that a plan from `writing-plans` is the change's `tasks.md`.

## Not in scope

- The upstream skills. The override stands in the workflow skill.
- The run on the merged result after a local merge, every other gate, hooks and CI.
- The canonical block of spec section 11. Spec section 02 asks branch close for a PR
  description and no test run, so it needs no change.
