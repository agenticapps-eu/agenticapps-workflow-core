# A second flow-done loses nothing, and only a finished change is called done

Linear issue: none. Donald's order of 2026-12-28, from two findings of
flow-done-report-true-state.

## Why

`flow-done` removes the lock and writes the done record. Run again before the
merge, it finds no lock and writes a new record without `reports_to` and
`database`. The orchestrator then hears nothing of the merge, and `flow-cleanup`
leaves the change's database behind.

At the end `flow-done` has the session tell the user that "the change is done",
also after `--blocked` and while the PR is still open.

## What changes

- Without a lock, `flow-done` keeps the done record that is there and only marks
  it as not merged. With neither, it writes a new one as before.
- The closing text says "done" only when the PR is merged and the epic closed.
  Otherwise it says that the change is paused, or that its PR is open and what
  closes the epic.
