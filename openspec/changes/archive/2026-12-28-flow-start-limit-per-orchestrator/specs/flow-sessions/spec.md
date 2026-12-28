## ADDED Requirements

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
about SHALL count.

`--here` SHALL NOT be limited, nor a start outside Orca without `rex`, which
starts no session. The count is taken once, at the call: starts that overlap do
not see each other and MAY together exceed the limit.

`flow-panes` SHALL print the `reports_to` of each session as its fourth column,
and `-` when there is none or it is not a plain word.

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
