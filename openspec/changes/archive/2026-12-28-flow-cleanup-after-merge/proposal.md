# The worktree of a merged change goes by itself

Linear issue: none. Donald's order of 2026-12-28.

## Why

Worktrees of merged changes stay, and Orca's sidebar grows. 14 done records with
`merged: true` lay there on 2026-12-28. The causes, read in the scripts and
measured:

- `flow-session-end` leaves at once for an Orca chat, before it gets to
  `flow-cleanup`. The hook has never cleaned up after a chat.
- When a change merges, its session is still open: the worker runs `flow-done`
  itself. Orca releases a worker two minutes after `worker_done` (26 of 26 workers
  of 27 and 28 December: 2:00 to 2:01). Nothing looks again after that.
- `flow-start` cleans up only when the calling session takes the change itself. An
  orchestrator always starts new sessions.

## What changes

- `flow-start` also cleans up when it starts a new session, in Orca and in Rex.
- After the merge `flow-done` leaves a process behind that removes the worktree once
  the session is gone. The background wait for the merge ends the same way.
- The end of an Orca chat's process cleans up after sessions that are gone.
- `flow-cleanup` keeps more than before: a worktree a lock names, one whose git state
  cannot be read, and one with commits nobody can show to be pushed. When the
  removal fails, the record stays, so that it is tried again.

Not changed: worktrees without a done record, and records that are not merged. A PR
that merges after `flow-done` stopped waiting still needs another `flow-done`.
