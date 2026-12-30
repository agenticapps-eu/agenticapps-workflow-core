# flow-hook-binding Specification

## Purpose
Governs the binder that publishes the flow scripts and writes the flow
SessionStart, SessionEnd and UserPromptSubmit hooks for hosts that have an
adapter. It owns only
its exact entries, appends them, and moves no other. It backs up, writes
atomically, is idempotent, and leaves a file it cannot parse untouched. Its
check mode writes nothing, its remove mode deletes only its own entries, and
hook trust stays the operator's. Tools that flow needs are reported, never
required.
## Requirements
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

### Requirement: The binder owns only its exact entries and moves no other

A group SHALL be the binder's only when its `hooks` array is non-empty and
every handler is `type: command` with a `command` equal to one of the binder's
strings for that host and event. The binder SHALL NOT change, reorder or remove
any other group. A new group SHALL be appended at the end of its event's array.
A differing group of the binder's SHALL be replaced at its own index, and any
further group of the binder's SHALL be removed.

#### Scenario: Foreign groups are present

- **WHEN** the event already holds three foreign groups
- **THEN** after binding, those three SHALL be unchanged and at indices 0 to 2,
  and the flow group SHALL be at index 3

#### Scenario: Look-alike groups

- **WHEN** the event holds a group with an empty `hooks` array, a group running
  `$HOME/.agenticapps/bin/flow-session-custom`, and a group mixing the
  binder's command with a foreign one
- **THEN** none of them SHALL be changed or removed

#### Scenario: Another flow hook is present

- **WHEN** the event holds a group running `$HOME/.beads-stores/bin/flow-session-start`
- **THEN** the binder SHALL leave it in place and SHALL report that another flow
  hook runs alongside

### Requirement: Binding is idempotent, backed up, atomic and safe on odd files

A second run SHALL change no byte. Before its first write to a file in a run,
the binder SHALL copy it to `<target>.pre-flow.<n>` with mode 0600. It SHALL
write through a temporary file and a rename onto the resolved target, keeping a
symlink and the target's mode. A missing file or directory SHALL be created,
and a missing or empty file SHALL count as `{}`. A file that does not parse, or
whose `hooks` is not an object or whose event is not an array, SHALL be
reported and left untouched, and the binder SHALL exit 1.

#### Scenario: Two runs

- **WHEN** the binder runs twice with the same hosts
- **THEN** the second run SHALL report no change and SHALL create no backup

#### Scenario: A fresh home

- **WHEN** neither `~/.claude` nor `~/.codex` exists
- **THEN** both files SHALL be created with only the flow groups

#### Scenario: A symlinked settings file

- **WHEN** `~/.claude/settings.json` is a symlink
- **THEN** after binding it SHALL still be a symlink, and its target SHALL hold
  the flow groups

#### Scenario: Broken JSON

- **WHEN** `~/.codex/hooks.json` does not parse
- **THEN** the binder SHALL report it, SHALL NOT write it, and SHALL exit 1

### Requirement: Check and remove

`--check` SHALL report, per host, whether each flow entry is present, missing
or different, and SHALL write nothing. `--remove` SHALL delete only the
binder's groups. For `~/.codex/hooks.json` only, when a foreign group followed
one of them, it SHALL say that the group's trust position moved.

#### Scenario: Remove after bind

- **WHEN** the binder binds and then removes
- **THEN** each file SHALL parse to the same JSON value as before binding

#### Scenario: Remove from Claude settings

- **WHEN** `--remove --host claude` deletes a group with a foreign group after it
- **THEN** the output SHALL NOT mention trust

### Requirement: Hook trust is the operator's

The binder SHALL NOT write `~/.codex/config.toml`, any `[hooks.state]` entry or
any trust bypass. After writing Codex hooks it SHALL print that Codex runs them
only after they are trusted in `/hooks`.

#### Scenario: Codex is bound

- **WHEN** the binder writes `~/.codex/hooks.json`
- **THEN** `~/.codex/config.toml` SHALL be unchanged
- **AND** the output SHALL name `/hooks`

### Requirement: Tools flow needs are reported, never required

The binder SHALL report each of `bd`, `gh`, `wt` and `rex` that is not on PATH,
and SHALL still bind. Without `jq` it SHALL publish the scripts, write no JSON,
print "flow hooks not bound: jq is missing", and exit 0.

#### Scenario: bd is missing

- **WHEN** `bd` is not on PATH
- **THEN** the output SHALL name it and the binding SHALL still happen

#### Scenario: jq is missing

- **WHEN** `jq` is not on PATH
- **THEN** no host file SHALL change and the binder SHALL exit 0

### Requirement: OpenCode gets one plugin file

For `opencode` the binder SHALL install
`~/.config/opencode/plugins/agenticapps-flow.js` through the shared installer, and SHALL
leave nothing else behind under `~/.config/opencode`. The file is the binder's when it
carries a `flow-version` marker. A file of that name without the marker SHALL be left
unchanged, reported, and make binding exit 1. `--check` SHALL report the plugin as
present, missing, different or not ours. `--remove` SHALL delete it only when it is the
binder's, and SHALL otherwise leave it, say so and exit 0. Without `jq` the plugin
SHALL NOT be installed, because the hooks need it.

#### Scenario: OpenCode is bound

- **WHEN** `bind-flow.sh --host opencode` runs in a home with other plugins and an
  `opencode.json`
- **THEN** the plugin file SHALL be there and every other file SHALL be unchanged
- **AND** a second run SHALL change nothing

#### Scenario: A foreign file of that name

- **WHEN** the file exists without the marker
- **THEN** binding SHALL leave it, name it and exit 1
- **AND** `--check` SHALL report it as not ours, and `--remove` SHALL leave it

#### Scenario: Remove

- **WHEN** the binder binds and then removes
- **THEN** the plugin file SHALL be gone and the other plugins SHALL be unchanged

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

