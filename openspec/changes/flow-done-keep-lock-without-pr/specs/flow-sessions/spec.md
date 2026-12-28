## ADDED Requirements

### Requirement: flow-done releases a change only when its PR is known

Without `--blocked`, `flow-done` SHALL ask GitHub for the branch's PR before it
removes the lock or writes the done record. When it gets no PR, it SHALL change
neither, SHALL exit 1 and SHALL say on stderr whether there is no PR or GitHub
could not be asked, the latter with the error of `gh`. When a lock exists, the
message SHALL say that it is kept.

#### Scenario: No PR yet

- **WHEN** `flow-done` runs on a pushed branch without a PR
- **THEN** the lock SHALL be unchanged, no done record SHALL be written and the
  exit code SHALL be 1
- **AND** the message SHALL say that there is no PR and that the lock is kept

#### Scenario: GitHub cannot be asked

- **WHEN** `gh` fails for another reason than a missing PR
- **THEN** the lock SHALL be unchanged, no done record SHALL be written and the
  exit code SHALL be 1
- **AND** the message SHALL show the error of `gh` and SHALL NOT say that there
  is no PR

#### Scenario: The PR is open

- **WHEN** `flow-done` finds the PR open
- **THEN** it SHALL remove the lock, write the done record with `merged: false`
  and leave the epic open until the merge

#### Scenario: The change is paused

- **WHEN** `flow-done --blocked` runs on a pushed branch without a PR
- **THEN** it SHALL release the lock without asking GitHub
