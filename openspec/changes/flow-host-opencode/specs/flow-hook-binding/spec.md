## ADDED Requirements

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

## MODIFIED Requirements

### Requirement: The binder publishes flow and writes hooks for hosts that have an adapter

`bind-flow.sh --host <h>…` SHALL publish the flow scripts on every run,
whatever the hosts. For `claude` it SHALL write into `~/.claude/settings.json`,
and for `codex` into `~/.codex/hooks.json`, exactly one SessionStart group, one
SessionEnd group, one UserPromptSubmit group (ADR-0036) and one Stop group
(ADR-0037), of the form stated in the design, without a `matcher`. Each command SHALL be
`$HOME/.agenticapps/bin/flow-session-<start|end|prompt|stop> --host <h>`. The Codex
SessionEnd handler and all UserPromptSubmit and Stop handlers SHALL carry
`"timeout": 3`. For `opencode` it SHALL install the plugin file of the requirement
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
