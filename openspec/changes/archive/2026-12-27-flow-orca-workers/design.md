# Design: flow-orca-workers

## D1. The lock is written before the session starts

In Rex, `flow-start` holds the mutex until the lock has its pane. Orca's start
returns only when the agent is ready, and the agent is ready only after its
SessionStart hook, which waits for that mutex. So in Orca the lock is written
first, with an empty block and a `starting` time, and the mutex is released. The
hook takes a lock that is starting, has no block, names its worktree and its
host, and writes its own block into it. This is the only case in which a session
is matched by worktree. A starting lock counts as held for three minutes.

## D2. Liveness comes from Orca, and no answer means alive

`flow-next` drops locks of sessions that are gone, and `flow-cleanup` removes their worktrees. A chat is alive while the
agent list has it, a terminal while the terminal list has it connected. When
Orca does not answer, its locks stay: the app may only be restarting, and its
agents keep running meanwhile.

The same now holds for Rex. `flow-cleanup` took a missing `rex` for "no pane is
alive": on 2026-12-27, run from a shell without `rex` on PATH, it removed the
worktree of a merged change while its session was still open.

## D3. The end of a chat's process ends nothing

A chat outlives its process (idle stop, `/clear`, update). SessionEnd therefore
releases no lock of a chat. `flow-done` or D2 does. A terminal agent's SessionEnd
works as in Rex.

## D4. Two messages to the orchestrator

`worker_done` comes from the worker once `flow-done` has run; the PR may still be
open then, and the next change of a plan waits for the merge. The background
process that closes the epic after the merge sends a second message. It tries ten
times, half a minute apart, because Orca may be restarting. An orchestrator in a
terminal gets only the first message: Orca takes the second only for chats, and
`flow-start` says so.

## D5. Beads stay the record

One Orca task per change, no copy of the beads. Orca's tasks and runs carry the
messages and nothing else reads them.

## Left open

- Any session of the right host that opens in the worktree within the three
  minutes, before the worker's hook, can take the lock. `worker-start` offers
  nothing to tell the two apart.
- A finished worker chat closed itself in every run of the pilot. One that stays
  open keeps its worktree, as a Rex pane does.
