# Design: flow-start-limit-per-orchestrator

## D1. The orchestrator is the block in `reports_to`

The lock of a session started from an agent in Orca already names the caller. The
limit counts the live sessions whose `reports_to` is the caller's own block, so
no new field and no migration of open locks is needed. A chat keeps its id over
`/clear` and a restart, so its count survives both.

Who the caller is gets decided once, for the limit and for the lock: an agent
found in the process tree, `claude` or `codex`, in an Orca chat or terminal. Any
other host found counts as none, as the spec already says.

A session without `reports_to` belongs to no orchestrator: started from a plain
shell, taken with `--here`, or started in Rex, where nobody is reported to. An
agent in a Rex pane that calls `--new-session` therefore falls under the shared
limit of the sessions without an orchestrator. Writing `reports_to` for Rex too
was the alternative; it would make `flow-done` ask for a report nobody receives.

## D2. `flow-panes` carries the column

`flow-panes` already decides what is live and reads each lock. It prints the
lock's `reports_to` as a fourth column, `-` when there is none, and `flow-start`
counts the rows with its own value. Reading the locks a second time in
`flow-start` was the alternative: the label has no repository, so the same change
id in two repositories could not be matched to its lock. The first three columns
stay, so callers that read them are unaffected.

## D3. Left as it is

- The limit is checked before the worktree is made and outside the mutex, so
  starts that overlap can exceed it together, as before. That includes a start in
  Rex, which counts once its pane has its label. The limit keeps an orchestrator
  from starting too much; it is no reservation.
- `--ticket` creates its planned epic before the limit is checked, as before. The
  epic is what waits for `flow-next`.
- Without `rex` and outside Orca nothing is started and nothing is counted.
- When Orca does not answer, its locks count as live, as everywhere in flow.
- When `rex` fails, `flow-panes` shows no Rex pane, so they are not counted, as
  before.
