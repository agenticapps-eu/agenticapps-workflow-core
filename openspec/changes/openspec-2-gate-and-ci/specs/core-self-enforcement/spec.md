## ADDED Requirements

### Requirement: The gate is tested against the installed OpenSpec CLI

Core SHALL test the gate against the `openspec` CLI that is installed, not only against
the harness's stub, and CI SHALL run that test. The stub proves what the gate does with
an exit code. Only the real CLI proves that the exit code still means what the gate
takes it to mean.

#### Scenario: A sound change

- **WHEN** the gate runs with the installed CLI on a repository whose one change is valid
- **THEN** it exits 0

#### Scenario: A change that does not validate

- **WHEN** the gate runs with the installed CLI on a change with a requirement that has no scenario
- **THEN** it blocks, in CI mode with exit 1 and in hook mode with exit 2

#### Scenario: No CLI is installed

- **WHEN** the test runs and finds no `openspec`
- **THEN** it fails and says so

### Requirement: The published CI workflow pins the OpenSpec version core runs

The CI workflow that core publishes for other repositories SHALL install an exact version
of the `openspec` CLI, and SHALL name the same version as core's own workflow. Otherwise
an `openspec` release changes the verdict there without a commit, or the published
workflow names a version core never ran.

#### Scenario: A workflow has no exact version

- **WHEN** core's workflow, the published one or both install `openspec` without an exact version
- **THEN** the test fails and names each such file

#### Scenario: The two workflows name different versions

- **WHEN** core's workflow and the published one pin different versions
- **THEN** the test fails and shows both
