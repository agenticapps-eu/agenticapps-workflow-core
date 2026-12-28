# Design: flow-done-report-true-state

## D1. The exit code of bd close decides

Measured with bd 1.3.4: `bd close` exits 1 when it refuses, for an open child, an
open blocker and an unknown id, and exits 0 when it closed the epic or the epic
was closed before. Counting the discovered beads as well was the alternative. It
repeats a rule of Beads and misses the other refusals.

`flow-done` keeps its own count of open beads without `discovered` ones and does
not try to close while there are any: that message is the more exact one.

The reason of Beads is shown without control characters, five lines and 600 bytes
at most, as the error of `gh` is.

## D2. An open epic after a merge is no failure of flow-done

The exit code stays 0 and the done record says `merged: true`, as it is today
with open beads. The PR is merged, so the worktree may go.

## D3. The background process and gh

It asks once more after the wait; that answer decides. When there is none, the
orchestrator gets the outcome, the epic and the log's path, not the text of `gh`,
which goes to the log. No further tries: the wait already asked every minute, and
a person can run `flow-done` again.

The exit code stays 1. The lock is gone by then, and the done record keeps
`merged: false`, so `flow-cleanup` leaves the worktree.
