# Flow goes into core: one skill, seven scripts, hooks for Claude and Codex

Linear issue: none.

## Why

Measured 2026-12-18:

- Flow exists only as Donald's personal setup. The `flow-beads` skill lives in
  `~/.claude/skills`, the scripts in `~/.beads-stores/bin`, the tracker settings
  in `~/.config/flow/repos.yaml`, and two hook entries in
  `~/.claude/settings.json`. Core has none of it.
- Ten repositories have a Beads store. Codex is trusted in seven of them and
  gets nothing: no skill, no hook, no line in `~/.codex/AGENTS.md`. A Codex
  session there does not see the epic and can take up a change that a Claude
  session holds.
- `flow-start` requires a `clickup:` label on the epic. Every claude-mods epic
  lacks one, so `flow-start` refuses all of them today.
- Donald decided on 2026-11-24 that flow starts in core and works with every
  harness, and on 2026-12-18 that the installer writes the flow hooks itself
  (option 1).

## What changes

- **Skill** `skills/flow-beads/SKILL.md`, which names no host. It keeps the
  scope check (a repo with no store gets no effect), the epic-per-change rule,
  logging, needs-decision, discovered work, landing the plane and the archive
  check. Its "Host differences" section describes host capabilities, not host
  names, because nothing under `skills/` may name a host. The tracker, the
  ticket label and the URL come from `repos.yaml`. It does not mention
  neuroflash, ClickUp or Todoist.
- **Scripts** in `reference-implementations/flow/`: `flow-start`, `flow-done`,
  `flow-next`, `flow-cleanup`, `flow-panes`, `flow-session-start` and
  `flow-session-end`. Each carries a `flow-version` marker and is published to
  `~/.agenticapps/bin` through the shared installer. Each finds the others in
  `~/.agenticapps/bin`. Host detection lives in one place, and it decides two
  things: the next step `flow-start` prints, and the session it starts. A lock
  belongs to one Rex pane and one session id, so a stale Codex thread cannot
  release a change another session is still working on.
- **Values that are hard-coded today become `repos.yaml` fields.** These are
  the ticket id pattern, the ticket label, the ticket URL, and the database's
  compose service, port, user and name prefix. Donald's current values move
  into his entries. When a repo has no ticket, its branch is just
  `<change>`. Core ships `reference-implementations/flow/repos.example.yaml`
  and never ships the real file.
- **Binder** `reference-implementations/flow/bind-flow.sh`. `install.sh` calls
  it once with the requested hosts. It publishes the seven scripts, writes the
  SessionStart and SessionEnd entries for `claude` (`~/.claude/settings.json`)
  and `codex` (`~/.codex/hooks.json`), and reports `opencode`, `pi` and `omp`
  as "no flow adapter".
- **The installer** says exactly what it writes. The closing line "no host
  configuration was written" goes. `bd`, `jq`, `gh`, `wt` and `rex` are
  reported when missing and never fail the install.
- **ADR-0034**: the installer binds the flow hooks through a binder. It is the
  one exception to "the installer writes no host configuration".

## Not in scope

- Todoist. The "Needs me" mirror and the "Triage to ClickUp" list leave flow
  (Donald, 2026-12-18; brief `PROMPT-flow-triage.md`). No core script calls
  `needs-me-sync`.
- `flow-status`, `flow-deploy-report`, `needs-me-sync` and `repos.yaml` stay
  personal. Core calls `flow-status` only when it exists in
  `~/.config/flow/bin`, and never fails without it.
- `~/.codex/AGENTS.md`. The skill is bound into `~/.codex/skills`, and the
  SessionStart hook names it. That is the instruction.
- Deploy batching and the trial log. Both are neuroflash-specific and stay in a
  personal note.
- Hooks for opencode, pi and omp.
- Anything in a product repository.

## Impact

- `install.sh`: three executable lines: one variable, the install call and the
  `--check` call. The budget goes from 217 to 219, with the overage itemised in
  the spec.
- New capabilities `flow-sessions` and `flow-hook-binding`. The
  `workflow-installation` requirements on host configuration and on the line
  budget are modified.
- Donald's machine moves from the personal copies to the core ones in Phase 3
  of the brief, not in this change's diff.
