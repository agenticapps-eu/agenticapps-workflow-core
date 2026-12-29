# Design: flow-cleanup-after-merge

## D1. The last worktree: a process that waits, and the hook behind it

`flow-cleanup --wait <minutes>` makes a pass every minute until no merged record
waits for a session, or the time is over. `flow-done` starts it after a merge with
180 minutes, the time it also waits for a merge. For a worker it is done after two
or three minutes.

It dies with a restart of the machine, and a chat may stay open longer. So the
SessionEnd hook of every Orca chat starts it too, with five minutes: Orca stops idle
chats all day, and a chat being closed may still be listed when its hook runs. A
session in Rex or in a terminal cleans up its own at its end, as before. What is
left: after a restart the worktree stays until the next chat's process ends.

Rejected: a launchd job (one more thing to install and remove, for a case that the
two above cover); closing the worker's session from `flow-done` (it may be in use,
and Orca does it anyway); a pass at SessionStart (that is the `flow-start` that must
not be needed).

## D2. An unattended pass removes only what a session left

`flow-cleanup` without options removes the caller's own worktree once the caller is
elsewhere. A process in the background is always elsewhere and carries the
session's block, so it would take the worktree from under an open session. `--gone`,
which `--wait` implies, drops that rule: only a record that names a session goes, and
only when that session is gone. A record without a session is left to SessionEnd and
to `flow-start` in the session, as today. `flow-start --new-session` uses `--gone` too: an
orchestrator may still have its own finished worktree open.

## D3. Stricter, since nobody watches

- `git log origin/<branch>..HEAD` fails when the remote branch was deleted and
  pruned, and that counted as "nothing unpushed". `flow-done` now records the commit
  it found pushed (`head`): read first, then checked against the remote branch as
  last fetched. Without the remote branch only that commit is safe, and a record without
  one is kept.
- A failing `git status` counted as clean. It now keeps the worktree.
- A change taken up again has a lock with the same worktree. It keeps the worktree.
- The record was deleted even when `wt remove` failed, and the worktree was then
  forgotten for good. It now stays until the directory is gone, and the database is
  dropped after the worktree went, not before.
- The records are read before the terminals are asked, as `flow-next` does it: a
  session that began in between is missing from the answer.

## D4. Errors and time

`flow-start`, also with `--here`, and `flow-done` start the clean-up detached, last, and without looking
at its result: neither can fail or hang on it. It gets a process session of its own
(`setsid`), and so does the wait for the merge, because Orca ends the worker's
processes two minutes after its report. It runs in `/`, not in the worktree it
removes. The process of `flow-done` writes to `done/<change>.log`.

## D5. Against a change that is taken up again

A pass reads every record before it asks the terminals. Under the repository's mutex,
the one `flow-start` writes its lock under, it then checks that the record still reads
the same, that no lock names the worktree and that nothing in it is local, and marks
the record (`removing`, with the time). Only then, outside the mutex, it stops the
containers, removes the worktree and drops the database, each for two minutes at most.
`flow-start` looks for the mark under the mutex and ends with exit 1 before it writes a
lock. So either the lock is seen, or the mark is.

A mark counts for ten minutes, longer than the three steps can take, so a clean-up that
was killed blocks nothing for good. It names the process: while that runs, held up by a
sleeping Mac for example, the mark counts for up to a day. Two clean-ups at once: the
second sees the mark.

The mutex names its holder. It is taken over a minute after a dead one, ten after one
that lives, and whoever holds it asks again before it writes. `flow-done` writes its
record under it too. `wt remove` runs with `--foreground`: by default its fallback goes
on after `wt` returned. It gets the path that was looked at, not the branch.

Names of databases are cut and their signs replaced, so two changes can have the same
one. It is dropped only when no lock and no other record names it, and `flow-start`
refuses a change whose database is being dropped.

Not covered, as before: files git ignores go with the worktree, and a session that
works in the worktree without a flow lock is not seen.

Rejected: the slow steps under the mutex. It is taken for dead after a minute, and a
`flow-start` for any other change of the repository would fail after ten seconds.
