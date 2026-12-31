## ADDED Requirements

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
