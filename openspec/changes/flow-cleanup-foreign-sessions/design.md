# Design: flow-cleanup-foreign-sessions

## D1. Ask the two apps where their sessions are

Measured on 2026-12-30:

- Orca's `agent list` and `terminal list` carry `worktreeId`, `<repo>::<path>` for a
  worktree and `folder:<id>` for a bot's own folder, whose path `worktree ps` has. An
  idle chat has no process, but is listed.
- Rex names no directory in `block ls`. `rex block call -s <session> -b <block>
  process` gives the `cwd` of the process in the foreground, of the pane's first
  process and of those between them.

`open_sessions` in `flow-lib` prints a block and a directory for every chat, connected
terminal and Rex pane. A worktree is in use when one of these directories is the
worktree or lies in it, both with symbolic links resolved. All processes of a pane count, not only the one in the
foreground: a shell in the worktree may run a program elsewhere. A pane without a
process, such as a finished one or a panel, has no session.
Every process but `login`, which belongs to root, has to name its directory; else Rex has
not answered in full.

Rejected: any process with its directory in the worktree (`lsof`). It would also see
other terminal apps, but it misses Orca's idle chats, so both lists are needed anyway,
and processes left behind keep worktrees for good: two of the worktrees looked at had
only a forgotten `sleep` in them.

## D2. Whose session does not count

The session the record names is judged as before: gone, or the caller's own. With
`--session-end` the caller is ending, so it does not count either, also when the record
names another session. Every other session keeps the worktree.

## D3. No answer

One app without an answer is enough to remove nothing in that pass, since the session
may be there. That includes an app that is not installed: from here it looks the same as
one that is not found. `flow-cleanup` says which one it was. `--wait` tries again.

`rex` is on PATH only in Rex's own panes. `flow-cleanup` mostly runs from Orca, so
`open_sessions` falls back to the CLI inside `/Applications/Rex.app`, as `orcac` does for
Orca. The other scripts keep looking on PATH only: they decide about locks, not
worktrees, and are not part of this change.

## D4. When it is asked

After the records are read, as today, so that a session that began since is not missed.
A removal can take minutes, so the apps are asked again before the next one. A session
opened in the seconds between the answer and the removal is not seen; a lock is, because
that is checked under the mutex.
