# test-runs Specification

## Purpose
How much a session tests and how often, so that it does not repeat runs that show
nothing new, without losing a RED, a GREEN or a gate.
## Requirements
### Requirement: A session runs the tests that can tell it something new

The workflow skill SHALL tell a session how much to test and how often:

- During RED and GREEN, only the tests for what changed and for what depends on
  it; more when the session cannot tell what depends on it.
- The full suite once, at the end: at verification, after the fixes from code
  review, or in `verification-before-completion` on the routes without a step 5.
  It runs again when it failed or when a fix came after it. A change that no test
  can notice needs no run.
- A passing run SHALL NOT be repeated unless something it depends on has changed
  since: code, tests, test data, configuration, dependencies or environment.
  A gate whose skill asks for a run of its own SHALL still get it.
- Benchmarks only for performance work, before and after the change.

For migrations, security changes and hard-to-reproduce bugs the skill SHALL set no
upper limit. The runs above remain due for them.

The rule SHALL NOT remove a RED run, a GREEN run, a gate, a review or a check that
a hook or CI runs. Its text SHALL name no host and SHALL stand outside the
canonical block of spec section 11.

#### Scenario: A task in a repository with a large suite

- **WHEN** a session writes a failing test and then the code that makes it pass
- **THEN** it runs the tests for that change at RED and again at GREEN
- **AND** it does not run the full suite at RED or at GREEN
- **AND** the full suite runs once at verification

#### Scenario: Code review leads to a fix

- **WHEN** code changes after code review
- **THEN** the full suite runs at verification, on the changed code

#### Scenario: The full run fails

- **WHEN** the full suite fails at verification and the session fixes the cause
- **THEN** the full suite runs again

#### Scenario: A dependency is updated after a passing run

- **WHEN** a run passed and a dependency it uses is updated afterwards
- **THEN** that run no longer counts and is repeated

#### Scenario: A typo in a README

- **WHEN** a change touches only text that no test reads
- **THEN** no test run is needed for it

#### Scenario: Nothing changed since a passing run

- **WHEN** a run passed, nothing it depends on has changed and no gate asks for a
  run of its own
- **THEN** the session does not repeat it

#### Scenario: Branch close asks for the suite

- **WHEN** the skill of the branch-close gate asks for a full run
- **THEN** the session runs it, also when the run at verification passed

#### Scenario: Performance work

- **WHEN** a task is performance work
- **THEN** it is measured before the change and again after it

#### Scenario: A migration

- **WHEN** a change contains a migration
- **THEN** the session may run more checks than the limits name
- **AND** RED, GREEN and the full run at the end are still due

#### Scenario: A bug that does not reproduce reliably

- **WHEN** a session works on a bug that appears only in some runs
- **THEN** it may repeat a passing test as often as it needs

