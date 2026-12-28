# Design: flow-done-rerun-and-wording

## D1. When the record is kept

The order is: the lock, then the done record, then a new record. The record is
kept when it is readable and names the current branch. `--change` can point at the
record of another branch; keeping that one would have `flow-cleanup` remove the
wrong worktree. Copying only `reports_to` and `database` into a new record was the
alternative; it loses every field added later.

`main` is set again, as it is with a lock. The file is replaced through a
temporary file, because it is read and written in one step; when that fails the
lock stays, as it holds the only other copy of these fields.

Two runs before the merge start two background processes. Each writes the same
end and each tells the orchestrator, so it may hear of the merge twice. A second
run that writes `merged: false` just after the first process wrote `true` starts a
process of its own, which writes `true` again. No lock is added for this.

## D2. The closing text

`offer` already takes a text. The three calls without one get theirs; no new
mechanism. The background process may give up or find that Beads refuses, so its
text says how long it waits and promises no closed epic. In a session with an orchestrator the text does not appear: that
session is told to report, which stays as it is.
