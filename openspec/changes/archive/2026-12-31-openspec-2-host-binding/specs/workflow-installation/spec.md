## REMOVED Requirements

### Requirement: The openspec tooling is bound machine-level, not written per repository

**Reason**: It describes commands and per-host shapes that OpenSpec 2 no longer generates.
**Migration**: "The openspec skills are bound machine-level from one store" replaces it.

## ADDED Requirements

### Requirement: The openspec skills are bound machine-level from one store

The installer SHALL let the `openspec` CLI generate its skills once into the binder's
store and SHALL bind them by symlink into each requested host's own skill directory. The
project initializer SHALL invoke `openspec init --tools none`, so that no repository
receives them.

A skill in a repository is a version of behaviour per repository, which is the drift
this workflow exists to remove. The CLI's own global scope is not used (ADR-0044).

Each run SHALL generate the skills again, so that an updated CLI reaches every host. The
CLI SHALL NOT write into the user's home while it generates, except to remove its own
old Codex prompts. A run whose generation fails SHALL leave the store and all bindings as
they were, SHALL say why, and SHALL exit non-zero. A generation that lacks one of the
seven skills the check counts has failed. No command files are bound.

When `~/.agents/skills` holds openspec skills, as the CLI's global scope leaves them, the
binder and its check SHALL report them as a second set. They SHALL NOT remove them.

#### Scenario: A host is bound

- **WHEN** the installer binds a requested host
- **THEN** every generated skill is a symlink from the host's skill directory into the
  store
- **AND** nothing is written into `~/.agents/skills` for it

#### Scenario: Several hosts are bound

- **WHEN** two hosts are requested
- **THEN** their links point at the same files

#### Scenario: The CLI was updated

- **WHEN** the installer runs again after an update of the CLI
- **THEN** the store holds the skills of the new version
- **AND** a link of ours to a skill that version does not generate is gone, also for a
  host that was not requested

#### Scenario: The CLI cannot generate

- **WHEN** the installed `openspec` is older than 2, fails, or leaves an incomplete set
- **THEN** existing links still resolve to the same content, the message names the
  installed version, the old Codex prompts are still there, and the binder exits
  non-zero

#### Scenario: The CLI's global scope was used

- **WHEN** `~/.agents/skills` holds `openspec-propose`
- **THEN** a run and `--check` name the second set, and it stays as it is

#### Scenario: A repository is initialized

- **WHEN** the project initializer creates `openspec/`
- **THEN** it passes `--tools none`, so the repository receives no skill file

### Requirement: The binder removes what its earlier versions left

For each host it binds, the binder SHALL remove its own leftovers: symlinks named after an
openspec skill or an `opsx` command whose target lies in the store and that this run did
not bind, and what earlier versions generated for that host inside the store. For Codex
the `opsx-*.md` prompts that OpenSpec 1 wrote SHALL be removed when their text is
unchanged. It SHALL NOT remove or change any other file, directory or link.

#### Scenario: A machine bound with OpenSpec 1

- **WHEN** a host has skill and command links into its old store directory and is bound
  again
- **THEN** its skill links point at the new set, its `opsx` links and its old store
  directory are gone, and no link of ours dangles

#### Scenario: Another host was not requested

- **WHEN** only one of two hosts bound earlier is requested
- **THEN** the other host's links still resolve

#### Scenario: An entry is not ours

- **WHEN** a file, a directory or a link to somewhere else has the name of an openspec
  skill or an `opsx` command, the user edited an `opsx-*.md` prompt, or put a file of
  their own into the old store directory
- **THEN** it stays as it is

## MODIFIED Requirements

### Requirement: Vibe is a host with one shared and one own skill directory

For the host `vibe` the installer SHALL bind the workflow's and the upstream
skills into `~/.agents/skills` and the openspec CLI's skills into
`~/.vibe/skills`. Vibe loads both; its own code names them (3.2.9,
`user_skills_dirs`). The installer SHALL NOT bind a name into both directories. An
entry of the user under one of these names is left alone and reported, as for
every host. Vibe SHALL be
detected by its executable `vibe`. The installer SHALL write nothing else under
`~/.vibe`.

#### Scenario: Vibe is installed alone

- **WHEN** `install.sh --host vibe` runs on a machine without omp
- **THEN** `~/.agents/skills` holds the workflow's skills and `~/.vibe/skills`
  the seven openspec skills, each as a symlink
- **AND** no name is in both directories

#### Scenario: Vibe is detected by its executable

- **WHEN** `install.sh --host auto` runs
- **THEN** `vibe` is bound when its executable is on the PATH
- **AND** a `~/.vibe` directory alone does not make it a detected host

#### Scenario: Vibe and omp are both bound

- **WHEN** both hosts are requested
- **THEN** `~/.agents/skills` is reported once, naming both
- **AND** omp's openspec skills stay in `~/.omp/agent/skills` alone

#### Scenario: The CLI generates no commands for Vibe

- **WHEN** the openspec binder binds `vibe`
- **THEN** it writes nothing under `~/.vibe` but the skill links, and exits 0

#### Scenario: The user's own Vibe files

- **WHEN** `~/.vibe` holds a configuration, an `AGENTS.md` or skills of the user
- **THEN** a run leaves them byte-identical

### Requirement: The check mode reports the openspec skills of each host

`install.sh --check` SHALL report for every known host how many of the seven
openspec skills are bound in its directory. An entry SHALL count only when it is a
symlink to the skill of that name in the binder's store, and that
skill has a `SKILL.md`. The check SHALL write nothing, SHALL generate nothing,
and SHALL work without the `openspec` CLI. An incomplete host SHALL NOT change
the exit status.

#### Scenario: The shared directory is bound, the openspec skills are not

- **WHEN** omp is bound, `~/.vibe/skills` does not exist, and the check runs
- **THEN** it reports 0 of 7 openspec skills for `vibe`

#### Scenario: A link dangles

- **WHEN** an openspec skill's link points at a path that is gone
- **THEN** the check does not count it

#### Scenario: Another skill with a similar name

- **WHEN** the directory also holds `openspec-change-review`, a copied openspec
  skill, or an openspec name linked to somewhere else
- **THEN** the check counts none of them
