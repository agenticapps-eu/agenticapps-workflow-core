## ADDED Requirements

### Requirement: flow-done calls an epic closed only when Beads closed it

After the merge, `flow-done` SHALL say that the epic is closed only when
`bd close` succeeded. When Beads refuses, it SHALL say that the epic stays open
and give the reason of Beads, on stdout and in a note on the epic. It SHALL NOT
force the close. The exit code SHALL be 0 and the done record SHALL say
`merged: true` in both cases.

#### Scenario: Only a discovered bead is open

- **WHEN** the PR is merged and the epic has an open `discovered` child
- **THEN** `flow-done` SHALL say that the epic stays open, with the reason of Beads
- **AND** it SHALL NOT say that the epic is done or closed

#### Scenario: Other beads are open

- **WHEN** the PR is merged and the epic has an open child that is not `discovered`
- **THEN** `flow-done` SHALL say that the epic stays open and how many such beads
  are not done

#### Scenario: Nothing is open

- **WHEN** the PR is merged and Beads closes the epic
- **THEN** `flow-done` SHALL say that the epic is closed

## MODIFIED Requirements

### Requirement: The orchestrator learns of the merge

In a session with `reports_to`, `flow-done` SHALL tell it to report and SHALL
offer no next change. After the merge, its background process SHALL send the
orchestrator, when that is a chat, how it went: merged and closed, merged with
the epic still open and why, not merged, or that the state of the PR is not
known. It SHALL try ten times, half a minute apart, until Orca takes the message,
and then give up.

#### Scenario: The merge comes after the report

- **WHEN** the PR merges after the worker reported
- **THEN** a message that the epic is closed SHALL be sent to the orchestrator

#### Scenario: Beads refuses to close the epic

- **WHEN** the PR merged and Beads refuses to close the epic
- **THEN** the message SHALL say that the epic stays open and why, and SHALL NOT
  say that it is closed

#### Scenario: The PR is closed without a merge

- **WHEN** the background process finds the PR closed and not merged
- **THEN** it SHALL send the orchestrator that the change is not merged

#### Scenario: GitHub gives no answer at the end

- **WHEN** `gh` fails on the last question of the background process
- **THEN** it SHALL send the orchestrator that the state of the PR is not known
  and that the epic stays open, and SHALL note that on the epic
