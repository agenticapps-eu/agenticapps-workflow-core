## MODIFIED Requirements

### Requirement: The binder publishes flow and writes hooks for hosts that have an adapter

`bind-flow.sh --host <h>…` SHALL publish the flow scripts on every run,
whatever the hosts. For `claude` it SHALL write into `~/.claude/settings.json`,
and for `codex` into `~/.codex/hooks.json`, exactly one SessionStart group, one
SessionEnd group, one UserPromptSubmit group (ADR-0036) and one Stop group
(ADR-0037), of the form stated in the design, without a `matcher`. Each command SHALL be
`$HOME/.agenticapps/bin/flow-session-<start|end|prompt|stop> --host <h>`. The Codex
SessionEnd handler and all UserPromptSubmit and Stop handlers SHALL carry
`"timeout": 3`. For `opencode` and `vibe` it SHALL install the plugin of the requirements
below. For every other host it SHALL report "no flow adapter", SHALL write no host configuration, and SHALL
NOT fail. It SHALL print every file it wrote, or "no host configuration
written".

#### Scenario: Both hosts are bound

- **WHEN** `bind-flow.sh --host claude --host codex` runs
- **THEN** each file SHALL hold exactly one flow SessionStart group, one flow
  SessionEnd group, one flow UserPromptSubmit group and one flow Stop group
- **AND** the output SHALL name both files

#### Scenario: A host without an adapter

- **WHEN** `bind-flow.sh --host pi` runs
- **THEN** it SHALL print "pi: no flow adapter", SHALL publish the scripts, and
  SHALL exit 0

## ADDED Requirements

### Requirement: Vibe gets one plugin directory

For `vibe` the binder SHALL install `plugin.json` and `ai.mistral.vibe/hooks.toml` in
`~/.vibe/plugins/agenticapps-flow/` and SHALL write nothing else under `~/.vibe`. The
hooks SHALL call `$HOME/.agenticapps/bin/flow-vibe-hook` for `session_start`, for
`pre_agent` of the main agent and for `session_end`. The directory is the binder's when
neither it, nor `ai.mistral.vibe`, nor one of the two files is a symlink and its
`hooks.toml` carries a `flow-version` marker. One that is not SHALL
be left unchanged, reported, and make binding exit 1. An installed newer version SHALL
stay. `--check` SHALL report the plugin as present, missing, different or not ours.
`--remove` SHALL delete the two files only when the directory is the binder's, then the
directories if they are empty, and SHALL otherwise leave it, say so and exit 0. Without
`jq` the plugin SHALL NOT be installed.

#### Scenario: Vibe is bound

- **WHEN** `bind-flow.sh --host vibe` runs in a home whose `~/.vibe` holds an
  `AGENTS.md`, a `hooks.toml`, a `config.toml` and another plugin
- **THEN** the plugin SHALL be there and every other file SHALL be unchanged
- **AND** a second run SHALL change nothing

#### Scenario: A foreign directory of that name

- **WHEN** the directory exists and its `hooks.toml` has no marker, or it, its
  `ai.mistral.vibe` or one of the two files is a symlink
- **THEN** binding SHALL leave it, name it and exit 1
- **AND** the target of the symlink SHALL be unchanged
- **AND** `--check` SHALL report it as not ours, and `--remove` SHALL leave it

#### Scenario: Remove

- **WHEN** the binder binds and then removes
- **THEN** the plugin SHALL be gone and the other files SHALL be unchanged
