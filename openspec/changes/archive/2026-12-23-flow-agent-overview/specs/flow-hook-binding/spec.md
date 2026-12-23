## MODIFIED Requirements

### Requirement: The binder publishes flow and writes hooks for hosts that have an adapter

`bind-flow.sh --host <h>…` SHALL publish the flow scripts on every run,
whatever the hosts. For `claude` it SHALL write into `~/.claude/settings.json`,
and for `codex` into `~/.codex/hooks.json`, exactly one SessionStart group, one
SessionEnd group, one UserPromptSubmit group (ADR-0036) and one Stop group
(ADR-0037), of the form stated in the design, without a `matcher`. Each command SHALL be
`$HOME/.agenticapps/bin/flow-session-<start|end|prompt|stop> --host <h>`. The Codex
SessionEnd handler and all UserPromptSubmit and Stop handlers SHALL carry
`"timeout": 3`. For `opencode`, `pi` and `omp`
it SHALL report "no flow adapter", SHALL write no host configuration, and SHALL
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
