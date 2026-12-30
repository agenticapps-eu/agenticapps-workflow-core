## MODIFIED Requirements

### Requirement: The installer is short enough to be read before it is trusted

The installer SHALL NOT exceed 225 executable lines, counting neither comments
nor blank lines.

> **Raised from 223 to 225 by `workflow-host-vibe`, with the overage itemised.**
> The change adds two lines: the `vibe` entry in `HOSTS` and the call of the
> openspec binder's `--check` in check mode.
>
> **Raised from 221 to 223 by `flow-agent-overview`, with the overage itemised.**
> The change adds two lines: the overview binder's call in the install path and
> its `--check` call in check mode. `flow-overview` itself is published by that
> binder, so `ARTIFACTS` does not grow.
>
> **Raised from 219 to 221 by `flow-mail`, with the overage itemised.**
> Measured 2026-12-21 with the canonical counter
> `grep -cvE '^[[:space:]]*(#|$)'`: 219 before the change. The change adds
> two lines: the mail binder's call in the install path and its `--check`
> call in check mode. The path is written inline, so no variable is added. The
> provider is published by the flow binder, so `ARTIFACTS` does not grow.
> That gives 221, which is the new budget.
>
> **Raised from 217 to 219 by `flow-beads-in-core`, with the overage itemised.**
> Measured 2026-12-18 with the canonical counter
> `grep -cvE '^[[:space:]]*(#|$)'`: 216 before the change. The change adds
> three lines: the `FLOWBIND` variable, its call beside the opsx binder call,
> and its `--check` call in check mode. The closing line is replaced, not
> added. The scripts are published by the binder, so `ARTIFACTS` does not grow.
> That gives 219.

Mandatory: every mode named in this specification, publishing, skill binding,
the global floor binding, the openspec binder's
bind and check calls, the flow binder call, the mail binder call, the
overview binder call, the
foreign-binding refusal, the legacy manifest, and every acceptance and
preservation rule. None may be omitted to fit.

Deferrable, in order: reporting distinctions within check mode that collapse
into a coarser but still correct state; then the archived-binding sweep's
per-name reporting, which may collapse to a count.

Anything deferred SHALL be reported to the operator, naming what was deferred
and why.

#### Scenario: The budget is measured

- **WHEN** the installer's executable lines are counted
- **THEN** the count is at most 225, or the budget has been raised in this
  document with the overage itemised

#### Scenario: The budget cannot be met

- **WHEN** the behaviour this specification requires cannot fit the budget
- **THEN** what is dropped is taken from the deferrable list, in the stated order
- **AND** each deferral is reported to the operator with the reason
- **AND** no mandatory behaviour is omitted to fit

#### Scenario: The mandatory behaviour alone exceeds the budget

- **WHEN** the mandatory behaviour alone cannot fit the budget
- **THEN** the overage is reported together with the behaviour responsible
- **AND** the budget is not raised without amending this specification

#### Scenario: The growth is accounted for

- **WHEN** this change is complete
- **THEN** the installer's line count is reported against its count before the
  change
- **AND** the difference is attributed to named behaviour rather than absorbed

## ADDED Requirements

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
  the six openspec skills, each as a symlink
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
- **THEN** it reports that no commands were generated, names Vibe, and exits 0

#### Scenario: The user's own Vibe files

- **WHEN** `~/.vibe` holds a configuration, an `AGENTS.md` or skills of the user
- **THEN** a run leaves them byte-identical

### Requirement: The check mode reports the openspec skills of each host

`install.sh --check` SHALL report for every known host how many of the six
openspec skills are bound in its directory. An entry SHALL count only when it is a
symlink to the skill of that name in the binder's store for that host, and that
skill has a `SKILL.md`. The check SHALL write nothing, SHALL generate nothing,
and SHALL work without the `openspec` CLI. An incomplete host SHALL NOT change
the exit status.

#### Scenario: The shared directory is bound, the openspec skills are not

- **WHEN** omp is bound, `~/.vibe/skills` does not exist, and the check runs
- **THEN** it reports 0 of 6 openspec skills for `vibe`

#### Scenario: A link dangles

- **WHEN** an openspec skill's link points at a path that is gone
- **THEN** the check does not count it

#### Scenario: Another skill with a similar name

- **WHEN** the directory also holds `openspec-change-review`, a copied openspec
  skill, or an openspec name linked to somewhere else
- **THEN** the check counts none of them
