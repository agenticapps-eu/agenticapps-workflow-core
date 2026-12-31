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
  A gate whose skill asks for a run of its own SHALL still get it, except branch
  close, as the next point says.
- The full run from the end SHALL also count at branch close, in place of the run
  that the skill of that gate asks for, when both hold:
  - The session can name the command, its result and the commit it ran on, and
    nothing was uncommitted during the run. It names all three at branch close, and in
    the PR body when there is a PR.
  - Nothing the run depends on has changed since that commit. The session compares
    the commit with the present state, and accounts for what git does not show, such
    as installed dependencies and the environment.

  When one of them fails or the session cannot tell, branch close SHALL run the full
  suite. A run on the merged result of a local merge SHALL stay due.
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

- **WHEN** the full suite passed at verification on a commit with nothing uncommitted,
  and only text that no test reads has changed since
- **THEN** branch close does not run the suite again
- **AND** the session names the command, the result and the commit of that run, in the
  PR body when there is a PR

#### Scenario: Something changed before branch close

- **WHEN** code, tests, test data, configuration, dependencies or environment that the
  suite depends on changed after the full run, for example because `main` was merged in
- **THEN** branch close runs the full suite

#### Scenario: The earlier run cannot be proven

- **WHEN** the session cannot name the command, the result or the commit of the full
  run, files were uncommitted during it, or it is unclear whether something it depends
  on has changed
- **THEN** branch close runs the full suite

#### Scenario: The branch is merged locally

- **WHEN** the earlier full run counts and branch close merges the branch locally
- **THEN** the suite does not run again before the merge, and the session names the
  command, the result and the commit of the earlier run in its report
- **AND** the tests run on the merged result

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

### Requirement: Tests leave nothing behind, even after a hard kill

The workflow skill SHALL tell a session that writes or changes a test which creates
something outside its own process, such as a database, a login, a container or a
simulator:

- A teardown alone is not enough, because it does not run after a hard kill.
- A later run SHALL recognise what killed runs left and delete it.
- That cleanup SHALL NOT touch what a run that is still going uses.

The skill SHALL describe one way to do this in general terms, so that a reader who
cannot open the example it names still understands it. It SHALL NOT prescribe that
way, nor whether the cleanup happens at the start or at the end of a run.

#### Scenario: A run is killed

- **WHEN** a test run that created a database is killed with SIGKILL
- **THEN** a later run recognises that database as left behind and deletes it

#### Scenario: Two runs at the same time

- **WHEN** a run cleans up while another run is still going
- **THEN** it leaves alone what the other run created

#### Scenario: A test that stays in its process

- **WHEN** a test creates nothing outside its own process
- **THEN** the rule asks nothing of it
