# test-runs

## ADDED Requirements

### Requirement: A session runs the tests that can tell it something new

The workflow skill SHALL tell a session how much to test and how often:

- During RED and GREEN, only the tests for what changed.
- The full suite once, at the end: at verification, after the fixes from code
  review.
- A passing run SHALL NOT be repeated unless something it covers has changed since.
- Benchmarks only for performance work, before and after the change.

For migrations, security changes and hard-to-reproduce bugs the skill SHALL set no
such limit.

The rule SHALL NOT remove a RED run, a GREEN run, a gate, a review or a check that
a hook or CI runs. Its text SHALL name no host and SHALL stand outside the
canonical block of spec section 11.

#### Scenario: A task in a repository with a large suite

- **WHEN** a session writes a failing test and then the code that makes it pass
- **THEN** it runs the tests for that change at RED and again at GREEN
- **AND** it does not run the full suite for that task

#### Scenario: Code review leads to a fix

- **WHEN** code changes after code review
- **THEN** the full suite runs at verification, on the changed code

#### Scenario: Nothing changed since the full run

- **WHEN** the full suite passed at verification and nothing it covers has changed
- **THEN** branch close relies on that run and does not repeat it

#### Scenario: Performance work

- **WHEN** a task is performance work
- **THEN** it is measured before the change and again after it

#### Scenario: A bug that does not reproduce reliably

- **WHEN** a session works on a bug that appears only in some runs
- **THEN** it may repeat a passing test as often as it needs
