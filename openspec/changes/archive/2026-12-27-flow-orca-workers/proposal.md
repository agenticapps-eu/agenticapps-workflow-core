# Flow sessions run in Orca, and report back to the session that started them

Linear issue: none. Donald asked for it on 2026-12-27, after a look at Orca as a
second home for his agents beside Rex.

## Why

An orchestrating session can start the next change's session with
`flow-start --new-session`, but in Rex nothing comes back: it does not learn that
the change is done, has a question or stopped. Orca can start an agent as a
worker and wakes the session that started it. `flow` knows only Rex: it finds a
session by `REX_BLOCK`, so in Orca it locks nothing and starts sessions in Rex.

Donald also hands over plans of several changes. `flow-next` offers every
`planned` epic, including one that waits on another change of the same plan.

Measured 2026-12-27 on Orca 1.4.324, macOS, Claude Code 2.1.358, in a throwaway
repository:

- A chat has `ORCA_AGENT_SESSION_ID`, a terminal agent `ORCA_PANE_KEY`. The chat's
  id stays the same across `/clear` and an app restart.
- `/clear` in a chat ends the process (SessionEnd, reason `other`); the next
  message starts a new one (SessionStart, source `startup`). Orca also ends idle
  chats' processes.
- After an app restart `orca agent list` leaves a terminal agent out until its
  next turn; `orca terminal list` has it throughout.
- `orca orchestration worker-start` runs the SessionStart hook before it returns.
  It takes no environment for the new session.
- A plan of two dependent changes ran end to end, and a third with a question.
- `orca agent send` reaches chats only.

## What changes

- A lock's block names a Rex pane or an Orca session; one place derives it.
- `flow-start --new-session`, called by an agent in Orca, starts the session as a
  worker that reports to the caller. From a plain shell in Orca it starts it
  without a report.
- `flow-done` in such a session asks for the report instead of offering a next
  change, and tells the orchestrator again once the PR has merged.
- `flow-next` leaves out planned epics that an open epic blocks.
- The skill says how to lay out a plan of several changes and how to orchestrate.

Rex behaves as before. The overview panel stays a Rex panel.

## Not in this change

An overview panel for Orca, binding Orca's own hooks, waking Rex sessions.
