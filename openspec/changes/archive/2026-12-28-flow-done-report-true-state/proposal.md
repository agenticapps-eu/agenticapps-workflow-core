# flow-done reports the true state

Linear issue: none. Donald's order of 2026-12-28, from two findings of
flow-done-keep-lock-without-pr.

## Why

After the merge `flow-done` runs `bd close` on the epic and ignores the answer.
Beads refuses while any child is open, also a `discovered` one, which `flow-done`
does not count. It then prints "epic done" and tells the orchestrator "epic
closed", although the epic is open and what waits on it is not ready. Seen with
#139 and #140.

When `gh` fails on the last question of the background process, that process ends
with a line in its log. The orchestrator, told to expect word of the merge, hears
nothing.

## What changes

- `flow-done` says the epic is closed only when `bd close` closed it. Otherwise
  it says that the epic stays open and why, in the terminal, on the epic and to
  the orchestrator.
- When the background process cannot learn the state of the PR, it notes that on
  the epic and tells the orchestrator.

Not decided here: whether an epic with open `discovered` beads should be closed.
Beads keeps refusing it, and `flow-done` does not force it.
