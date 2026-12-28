## ADDED Requirements

### Requirement: flow-start does not wait for a Rex that does not answer

`flow-start` SHALL give each question to Rex at most ten seconds. When the new
session would run in Rex and Rex gives no answer, `flow-start` SHALL exit 1 before
it creates a worktree or a lock, and say that Rex does not answer. A start in Orca
SHALL go on. The command that opens the Rex session itself has no deadline.

#### Scenario: Rex hangs and the session starts in Orca

- **WHEN** an agent in Orca with fewer sessions than the limit runs
  `flow-start --new-session` and Rex hangs
- **THEN** the session SHALL be started

#### Scenario: Rex hangs and the session would start in Rex

- **WHEN** `flow-start --new-session` runs outside Orca and Rex hangs or fails
- **THEN** it SHALL exit 1, say that Rex does not answer and create no worktree

## MODIFIED Requirements

### Requirement: No answer about a session is not the end of it

When Rex or Orca is missing, fails, takes longer than ten seconds or answers only
in part, every block of it
that a lock or done record names SHALL count as live. No script SHALL remove a
lock, a worktree, a database or a record on such an answer.

A block that is in the list of live blocks SHALL be found there whatever the
length of the list and the load of the machine.

#### Scenario: rex is not on PATH

- **WHEN** `flow-cleanup` runs without `rex` on PATH and a merged record names a
  Rex pane
- **THEN** the worktree, its database and the record SHALL stay

#### Scenario: A long list of live blocks

- **WHEN** the list of live blocks is longer than a pipe holds and a lock names the
  first one
- **THEN** `flow-start` SHALL refuse the change as running, `flow-next` SHALL keep
  the lock, `flow-panes` SHALL list the session and `flow-cleanup` SHALL keep its
  worktree

### Requirement: The session limit counts per orchestrator

When `flow-start` starts a new session, it SHALL refuse with exit 3, before it
creates a worktree, a lock or a session, when the sessions it counts have reached
`FLOW_MAX_SESSIONS` (default 3). The orchestrator of a new session is the calling
`claude` or `codex` agent in Orca, a chat or a terminal; `--host` makes no caller
an orchestrator. With one, `flow-start` SHALL count the live and the starting
Orca sessions of every repository whose lock names it as `reports_to`, and no
others. Without one, it SHALL count the sessions that report to nobody, and no
others: the live and the starting ones in Orca and every labelled Rex pane. The
refusal SHALL say which of the two it counted. A session Orca gives no answer
about SHALL count, and when Rex gives no answer, every session whose lock names a
Rex block.

For a new session `FLOW_MAX_SESSIONS` SHALL be one to four digits, read as a
decimal number; unset or empty means the default. `flow-start`
SHALL refuse any other value with exit 2 and a message that names the variable and
the value, before it creates anything.

`--here` SHALL NOT be limited, nor a start outside Orca without `rex`, which
starts no session. The count is taken once, at the call: starts that overlap do
not see each other and MAY together exceed the limit.

`flow-panes` SHALL print the `reports_to` of each session as its fourth column,
and `-` when there is none or it is not a plain word. When Rex gives no answer
within ten seconds, for all its sessions together, `flow-panes` SHALL list the Rex
sessions from their locks. An answer without an id for each session and pane is no
answer. A live Rex pane without a `flow:` label that a lock names SHALL be listed
from that lock.

#### Scenario: Another orchestrator is busy

- **WHEN** three sessions report to orchestrator A and orchestrator B runs
  `flow-start --new-session`
- **THEN** the session SHALL be started

#### Scenario: The orchestrator has three sessions in several repositories

- **WHEN** three sessions in two repositories report to the caller, one of them
  still starting
- **THEN** `flow-start --new-session` SHALL exit 3 and create no worktree

#### Scenario: Sessions without an orchestrator

- **WHEN** three sessions run that report to nobody
- **THEN** an orchestrator without sessions of its own SHALL be able to start one
- **AND** a start from a plain shell SHALL be refused with exit 3

#### Scenario: A plain shell while orchestrators are busy

- **WHEN** three sessions report to an orchestrator and none runs without one
- **THEN** a start from a plain shell SHALL be started

#### Scenario: A session is gone

- **WHEN** one of the caller's three sessions is no longer live
- **THEN** it SHALL NOT be counted

#### Scenario: Orca does not answer

- **WHEN** three locks name the caller and Orca does not answer
- **THEN** `flow-start --new-session` SHALL exit 3

#### Scenario: A session taken here

- **WHEN** the caller has three sessions and runs `flow-start --here`
- **THEN** it SHALL take the change

#### Scenario: Another limit

- **WHEN** the caller has three sessions and `FLOW_MAX_SESSIONS` is 4
- **THEN** `flow-start --new-session` SHALL start the session

#### Scenario: flow-panes lists the orchestrator

- **WHEN** a session reports to `orca:C1` and a Rex pane is labelled `flow:c`
- **THEN** the line of the first SHALL end in `orca:C1` and that of the second in
  `-`

#### Scenario: Rex fails or hangs

- **WHEN** three locks without an orchestrator name Rex blocks and Rex fails or
  hangs
- **THEN** `flow-panes` SHALL list the three
- **AND** a start from a plain shell in Orca SHALL be refused with exit 3

#### Scenario: Rex answers only in part

- **WHEN** Rex lists its sessions but fails or hangs when asked for the panes of one
- **THEN** `flow-panes` SHALL list the sessions of all locks that name a Rex block
- **AND** all questions together SHALL take ten seconds at most

#### Scenario: A Rex pane never got its label

- **WHEN** a lock names a live Rex pane that has no `flow:` label
- **THEN** `flow-panes` SHALL list it with the change of the lock

#### Scenario: The limit is no number

- **WHEN** `FLOW_MAX_SESSIONS` is `abc` and `flow-start --new-session` runs
- **THEN** it SHALL exit 2, name the variable and create nothing
