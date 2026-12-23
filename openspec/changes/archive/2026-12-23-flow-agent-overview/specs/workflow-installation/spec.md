## MODIFIED Requirements

### Requirement: The installer writes no host configuration

The installer SHALL NOT create or modify any file a host reads as
configuration, with one exception: it SHALL call
`reference-implementations/flow/bind-flow.sh` once with the requested hosts.
That binder may write the flow SessionStart, SessionEnd, UserPromptSubmit and
Stop groups into `~/.claude/settings.json` and `~/.codex/hooks.json`, and nothing
else (ADR-0034, ADR-0036, ADR-0037). Apart from that call, a host receives skill bindings and nothing
else. `install.sh --check` SHALL call the binder's `--check`, which writes
nothing.

The installer SHALL also call
`reference-implementations/flow-mail/bind-flow-mail.sh` once, directly after
the flow binder, which publishes the provider it points bd at; and its
`--check` in check mode. That binder writes no host configuration: it installs the board CLI under
`~/.agenticapps/board/` and sets the one key `mail.delegate` in bd's user
configuration `~/.config/bd/config.yaml`, which no host reads (ADR-0035). A
non-zero exit SHALL be reported as a skipped step. Missing Node, a failed
npm install and an unpublished provider are reported by the binder and are not
a non-zero exit, so no network is needed to install the workflow.

After the mail binder the installer SHALL call
`reference-implementations/flow-overview/bind-flow-overview.sh` once, and its
`--check` in check mode. It publishes `flow-overview`, writes the Rex plugin
file and no host configuration.
A non-zero exit SHALL be reported as a skipped step; a missing Rex is not one.

The enforcement floor is git and CI, which every host shares. A per-host hook
was the only host-specific thing this installer did, and it was the weakest of
the three surfaces the gate fires at: with no active change the gate returns
satisfied, so the hook never enforced spec-before-code, and the condition it did
enforce is caught again at `git commit` and again in CI. It cost three
implementations, a JSON merge against a file other tools write to, an opt-in
flag, and a Tier 2 dependency.

The flow hooks bring back two of those costs, a JSON merge and `jq`, and they
are accepted for a reason the gate hook never had. The flow hooks enforce
nothing. They carry a change's state and new mail into a session and release
its lock when the session ends, and no git or CI surface runs at those moments. The merge is
bounded: the binder owns exact entries, appends, backs up, writes atomically,
and can be removed. `jq` is still not a Tier 1 dependency: without it, the flow
hooks are reported as not bound and the install succeeds.

Every host is therefore treated identically in `install.sh`. There is
deliberately no per-host branch there. What differs per host lives in the
binders.

#### Scenario: A host is bound

- **WHEN** the installer binds any host
- **THEN** that host's skills are bound by symlink
- **AND** no file that host reads as configuration is created or modified,
  except by the flow binder

#### Scenario: The removed opt-in is passed

- **WHEN** an operator or script passes the opt-in that formerly permitted a
  host configuration change
- **THEN** the run fails with an unknown-argument error naming it
- **AND** it is not accepted, ignored, or silently treated as a no-op

#### Scenario: Every host is bound the same way

- **WHEN** the installer binds two different hosts
- **THEN** neither is treated as a special case in `install.sh`

#### Scenario: The closing report

- **WHEN** an install with hosts finishes
- **THEN** its output SHALL list each host configuration file the flow binder
  wrote, or say that none was written

#### Scenario: The flow binder fails

- **WHEN** the flow binder exits non-zero
- **THEN** the step SHALL be reported as skipped and the install SHALL exit
  non-zero

#### Scenario: The mail binder is called

- **WHEN** an install binds hosts
- **THEN** the mail binder is called once, after the flow binder
- **AND** when it exits non-zero the step is reported as skipped and the
  install exits non-zero

#### Scenario: The overview binder is called

- **WHEN** an install binds hosts
- **THEN** the overview binder is called once, after the mail binder
- **AND** when it exits non-zero the step is reported as skipped and the
  install exits non-zero

#### Scenario: Check mode

- **WHEN** `install.sh --check` runs
- **THEN** it SHALL report the flow entries for `claude` and `codex`
- **AND** it SHALL call the mail binder's and the overview binder's `--check`
- **AND** no file SHALL change

### Requirement: The installer is short enough to be read before it is trusted

The installer SHALL NOT exceed 223 executable lines, counting neither comments
nor blank lines.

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
the global floor binding, the flow binder call, the mail binder call, the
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
- **THEN** the count is at most 223, or the budget has been raised in this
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
