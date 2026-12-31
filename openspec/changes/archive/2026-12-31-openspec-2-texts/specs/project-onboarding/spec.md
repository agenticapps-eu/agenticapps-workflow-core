# project-onboarding

## MODIFIED Requirements

### Requirement: A repository carries its truth and nothing more

A repository that uses this workflow SHALL carry exactly two workflow artifacts:
an `openspec/` directory, and one instruction file. Both SHALL be committed.

It SHALL NOT carry **any artifact this workflow publishes** — skills, hooks, hook
shims, host settings written by this workflow, workflow configuration files, or
command definitions. Those are machine-level and are established by `install.sh`.

**This includes the `openspec` CLI's own per-project files.** `openspec init` can
write its skills into the repository, and OpenSpec 1 wrote a set of commands beside
them for most hosts — it is a per-project agent installer, and it is the last thing
still putting behaviour in a repository. `workflow-installation` binds the skills
machine-level instead, and the initializer passes `--tools none`, so a repository
receives none of them and the `openspec-*` skills resolve from the machine.

An earlier revision of this requirement kept them, on the grounds that another
tool owns them and deleting them breaks its commands. Ownership was the right test
and the wrong conclusion: it left new repositories, which never receive them, and
swept repositories, which kept them, in two different shapes — the drift this
capability exists to end.

#### Scenario: A repository carries the openspec CLI's per-host files

- **WHEN** a repository carries `openspec-*` skills or `opsx` command files
- **THEN** they are removed with everything else, because the machine-level
  binding provides the skills, which replace the commands
- **AND** the `openspec-*` skills SHALL still resolve in that repository afterwards

The division is what makes a fresh clone work: the repository carries what is
true *about this repository*, which no other machine can supply, and the machine
carries how to work, which no repository should duplicate. A repository that
carried behaviour would carry a version of it, and versions in repositories are
the drift this workflow spent its history removing.

#### Scenario: A repository is cloned onto a machine with the workflow installed

- **WHEN** a repository carrying `openspec/` and its instruction file is cloned
  onto a machine where the skill resolves for the host in use, the enforcement
  floor is effective for that clone, and `openspec` is present
- **THEN** the workflow is usable with no further per-repository step
- **AND** the condition is those three effects, not the fact that `install.sh`
  exited zero — an install can complete with `openspec` missing, with a host's
  binding unconfirmed, and a clone can set `core.hooksPath` locally and bypass a
  floor that is otherwise active

#### Scenario: The machine is equipped but the clone bypasses the floor

- **WHEN** a cloned repository configures its own hooks path, so the machine-level
  floor does not apply to it
- **THEN** this SHALL be reported as the clone's condition rather than counted as
  a satisfied fresh-clone claim

#### Scenario: A repository is cloned onto a machine without the workflow

- **WHEN** the same repository is cloned where the workflow is not installed
- **THEN** `openspec/` remains readable as the repository's specification, and the
  absence of enforcement is the machine's condition rather than the repository's

#### Scenario: A workflow artifact is found in a repository

- **WHEN** a repository holds a skill, hook, shim, or workflow configuration file
  this workflow publishes
- **THEN** the initializer's check mode SHALL name it and the file it duplicates,
  because it is a copy of something the machine already provides
- **AND** the check mode SHALL be the named reporter, so this is verifiable
  against an implementation rather than an obligation with no holder
