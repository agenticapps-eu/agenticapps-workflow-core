## ADDED Requirements

### Requirement: A session in Orca holds a lock like one in Rex

The block of a session SHALL be `REX_BLOCK`, else `orca:<ORCA_AGENT_SESSION_ID>`,
else `orca:pane:<ORCA_PANE_KEY>`, and every flow script SHALL use it where it
used `REX_BLOCK`. An Orca block SHALL count as live while Orca lists its chat or
its connected terminal. SessionEnd in an Orca chat SHALL release no lock.

#### Scenario: The app is closed

- **WHEN** `flow-next` runs while Orca does not answer
- **THEN** the locks of Orca sessions SHALL stay

#### Scenario: The chat is gone

- **WHEN** Orca answers and lists neither the chat nor the terminal of a lock
- **THEN** `flow-next` SHALL drop that lock

#### Scenario: An idle chat's process ends

- **WHEN** SessionEnd arrives in an Orca chat that holds a change
- **THEN** the lock SHALL stay

### Requirement: No answer about a session is not the end of it

When Rex or Orca is missing, fails, takes longer than ten seconds or answers only
in part, every block of it
that a lock or done record names SHALL count as live. No script SHALL remove a
lock, a worktree, a database or a record on such an answer.

#### Scenario: rex is not on PATH

- **WHEN** `flow-cleanup` runs without `rex` on PATH and a merged record names a
  Rex pane
- **THEN** the worktree, its database and the record SHALL stay

### Requirement: A session started from an agent in Orca reports back

`flow-start --new-session` called by an agent in Orca SHALL start the host as an
Orca worker in the change's worktree. It SHALL write the lock with an empty
block, a `starting` time and the caller as `reports_to`, and release the mutex,
before the start. SessionStart SHALL take a lock that is starting, has no block
and names its worktree and host, and no other lock by worktree. A start counts
for three minutes; `flow-next` SHALL drop a starting lock older than that which
still has no block. When the start
fails, `flow-start` SHALL remove its lock unless a session has taken it, keep
the worktree, leave the epic as it was and exit 1.

#### Scenario: The worker takes its lock

- **WHEN** the started session's SessionStart hook runs in the worktree
- **THEN** the lock's `block` and `session` SHALL be that session's

#### Scenario: Another session opens in the worktree later

- **WHEN** a second session starts there after the lock has a block
- **THEN** the lock SHALL be unchanged

#### Scenario: The start fails

- **WHEN** Orca reports that no session was started
- **AND** no session has taken the lock
- **THEN** no lock of this start SHALL remain and `flow-start` SHALL exit 1

#### Scenario: A plain shell in Orca

- **WHEN** `flow-start --new-session` runs there without an agent above it
- **THEN** the session SHALL be started without a report

### Requirement: The orchestrator learns of the merge

In a session with `reports_to`, `flow-done` SHALL tell it to report and SHALL
offer no next change. After the merge, its background process SHALL send the
orchestrator, when that is a chat, how it went: merged and closed, merged with
open beads, or not merged. It SHALL try ten times, half a minute apart, until
Orca takes the message, and then give up.

#### Scenario: The merge comes after the report

- **WHEN** the PR merges after the worker reported
- **THEN** a message that the epic is closed SHALL be sent to the orchestrator

#### Scenario: The PR is closed without a merge

- **WHEN** the background process finds the PR closed and not merged
- **THEN** it SHALL send the orchestrator that the change is not merged

### Requirement: A planned change that waits is not offered

`flow-next` SHALL list a `planned` epic only when Beads reports it ready and no
lock names it. When Beads gives no answer it SHALL say so on stderr.

#### Scenario: The second change of a plan

- **WHEN** the epic of change B depends on the epic of change A, which is not closed
- **THEN** `flow-next` SHALL list A and not B
- **AND** once A's epic is closed, it SHALL list B
