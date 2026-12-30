# A clean-up keeps a worktree while any session is open in it

Linear issue: none. Donald's order of 2026-12-30.

## Why

`flow-cleanup` knows only the session that a done record or a lock names. A session
that somebody opens in the worktree of a merged change without `flow-start` is not
seen, and the worktree goes from under it. On 2026-12-30 follow-up work, with a
production deploy, ran in such a worktree: `flow-start` does not take a merged change
again, so there was no lock.

## What changes

- `flow-cleanup` asks Orca and Rex which directory each of their sessions is in, and
  keeps the worktree while one is in it, whoever opened it. It goes once that session
  has ended.
- When one of the two does not answer, or not in full, nothing is removed.
- Rex is also found when `rex` is not on PATH, which is so in every Orca session.
  Otherwise the rule above would stop every clean-up started there.

Not changed: files git ignores still go with the worktree (Donald, 2026-12-30), and a
worktree without a merged done record is never touched. Not covered: a session in
another terminal app.
