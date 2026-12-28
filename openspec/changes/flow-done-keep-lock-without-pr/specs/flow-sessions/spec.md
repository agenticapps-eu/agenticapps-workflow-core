## ADDED Requirements

### Requirement: flow-done releases a change only when its PR is known

Without `--blocked`, `flow-done` SHALL ask GitHub for the branch's PR before it
removes the lock or writes the done record. When it gets no PR, or
an answer without a number and a state, it SHALL change neither, SHALL exit 1 and
SHALL say on stderr whether there is no PR or GitHub could not be asked, the
latter with the first lines of the error of `gh`. The message SHALL say that the
lock is kept when there is one, and only then. `--no-wait` SHALL make no
difference to this.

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

#### Scenario: A later run fails

- **WHEN** an earlier `flow-done` removed the lock and `gh` fails on the next run
- **THEN** the done record SHALL be unchanged and the message SHALL NOT claim
  that a lock is kept

#### Scenario: The PR is open

- **WHEN** `flow-done` finds the PR open
- **THEN** it SHALL remove the lock, write the done record with `merged: false`
  and leave the epic open until the merge

#### Scenario: The change is paused

- **WHEN** `flow-done --blocked` runs on a pushed branch without a PR
- **THEN** it SHALL release the lock without asking GitHub
