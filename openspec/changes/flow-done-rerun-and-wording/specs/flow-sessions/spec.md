## ADDED Requirements

### Requirement: A later flow-done keeps the done record

When `flow-done` releases a change and there is no lock, it SHALL keep a readable
done record that names the current branch, with every field, and SHALL only set
`main` and `merged: false`. When there is no such record, it SHALL write a new
one. A lock SHALL win over a record. When the record cannot be written, `flow-done`
SHALL leave the lock and the old record, say so on stderr and exit 1.

#### Scenario: Run again before the merge

- **WHEN** an earlier `flow-done` removed the lock and wrote a record with
  `reports_to` and `database`, and `flow-done` runs again while the PR is open
- **THEN** the record SHALL still have both, with `merged: false`
- **AND** the background process it starts SHALL tell that orchestrator of the merge

#### Scenario: Neither lock nor record

- **WHEN** `flow-done` runs without a lock and without a done record
- **THEN** it SHALL write a new record with the worktree, branch and epic

#### Scenario: The record is of another branch or not readable

- **WHEN** there is no lock and the record names another branch or is no JSON
- **THEN** `flow-done` SHALL write a new record for the current branch

#### Scenario: The record cannot be written

- **WHEN** the new record cannot be put in place
- **THEN** the lock SHALL stay and the exit code SHALL be 1

### Requirement: flow-done calls only a finished change done

In a session without an orchestrator, `flow-done` SHALL have the user told that
the change is done only when its PR is merged and its epic closed. After
`--blocked` it SHALL say that the change is paused and only blocked beads are
left. While the PR is open it SHALL name the PR, say that it is not merged yet,
and say what follows: a background process that waits up to so many minutes for
the merge and then closes the epic, or with `--no-wait` another `flow-done` after
the merge. The offer of `/clear` and `/compact` SHALL stay in
every case.

#### Scenario: The change is paused

- **WHEN** `flow-done --blocked` ends
- **THEN** the closing text SHALL say that the change is paused, not that it is done

#### Scenario: The PR is open and nobody waits

- **WHEN** `flow-done --no-wait` finds the PR open
- **THEN** the closing text SHALL say that the PR is not merged yet and that
  `flow-done` has to run again after the merge, not that the change is done

#### Scenario: The background process waits

- **WHEN** `flow-done` finds the PR open and starts the background process
- **THEN** the closing text SHALL say that the PR is not merged yet and how long
  the background process waits to close the epic, not that the change is done
