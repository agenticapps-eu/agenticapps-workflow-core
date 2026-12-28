## ADDED Requirements

### Requirement: flow-done calls an epic closed only when Beads closed it

After the merge, `flow-done` SHALL say that the epic is closed only when
`bd close` succeeded. It SHALL NOT try while beads other than `discovered` ones
are open, and SHALL NOT force the close. When the epic stays open, it SHALL say so
and why, on stdout and in a note on the epic: how many beads are not done, or the
reason of Beads in quotes, as one line of printable ASCII, 600 bytes at most. Nothing
it prints, notes or sends SHALL then call the epic or the change closed or done. The exit code SHALL be 0 and the done record SHALL say
`merged: true` in both cases.

#### Scenario: Only a discovered bead is open

- **WHEN** the PR is merged and the epic has an open `discovered` child
- **THEN** `flow-done` SHALL say that the epic stays open, with the reason of Beads
- **AND** it SHALL NOT say that the epic is done or closed

#### Scenario: Beads refuses without an open child

- **WHEN** the PR is merged and another open bead blocks the epic
- **THEN** `flow-done` SHALL say that the epic stays open, with the reason of Beads

#### Scenario: Other beads are open

- **WHEN** the PR is merged and the epic has an open child that is not `discovered`
- **THEN** `flow-done` SHALL say that the epic stays open and how many such beads
  are not done

#### Scenario: Nothing is open

- **WHEN** the PR is merged and Beads closes the epic
- **THEN** `flow-done` SHALL say that the epic is closed

### Requirement: The background process notes an unknown end

When `gh` fails on the last question of the background process of `flow-done`, or
answers without a number and a state, the process SHALL note on the epic that the
state of the PR is not known and that it did not close the epic, without the text
of `gh`. The exit code SHALL be 1 and the done record SHALL keep `merged: false`.

#### Scenario: A session without an orchestrator

- **WHEN** `gh` fails at the end of the wait and the session has no `reports_to`
- **THEN** the note SHALL be on the epic and no message SHALL be sent

## MODIFIED Requirements

### Requirement: The orchestrator learns of the merge

In a session with `reports_to`, `flow-done` SHALL tell it to report and SHALL
offer no next change. After the merge, its background process SHALL send the
orchestrator, when that is a chat, how it went: merged and closed, merged with
the epic still open and why, not merged, or that the state of the PR is not
known. The last SHALL name the epic and the log and leave out the text of `gh`.
It SHALL try ten times, half a minute apart, until Orca takes the message,
and then give up.

#### Scenario: The merge comes after the report

- **WHEN** the PR merges after the worker reported and Beads closes the epic
- **THEN** a message that the epic is closed SHALL be sent to the orchestrator

#### Scenario: Beads refuses to close the epic

- **WHEN** the PR merged and beads are open or Beads refuses to close the epic
- **THEN** the message SHALL say that the epic stays open and why, and SHALL NOT
  say that it is closed

#### Scenario: The PR is closed without a merge

- **WHEN** the background process finds the PR closed and not merged
- **THEN** it SHALL send the orchestrator that the change is not merged

#### Scenario: GitHub gives no answer at the end

- **WHEN** the background process ends without knowing the state of the PR
- **THEN** it SHALL send the orchestrator that this state is not known and that it
  did not close the epic
