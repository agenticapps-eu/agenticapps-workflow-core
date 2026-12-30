## ADDED Requirements

### Requirement: flow-start names the model of a new session

`flow-start --model <id>` SHALL start the new session with that model: in Orca by
Orca's `--model`, in Rex and in the command printed without Rex by the `--model` of the
host. Without `--model`, `claude` and `codex` SHALL be started exactly as before. The
note on the epic SHALL name the model that was given.

The id SHALL begin with a letter or digit and hold only letters, digits and
`. _ : / @ [ ] -`. Any other value, an empty one included, SHALL be refused with exit 2,
and so SHALL `--model` when the session that runs `flow-start` takes the change itself.

A new `opencode` session SHALL be started only with a model whose id begins with
`opencode-go/deepseek`, `opencode-go/qwen`, `opencode-go/kimi` or `opencode-go/glm`.
Without one, `flow-start` SHALL exit 2 and say which models it takes. Each of these
refusals SHALL come before a worktree, an epic, a lock or a session is created.

#### Scenario: A worker with a model

- **WHEN** an agent in Orca runs `flow-start --new-session --model opus <change>`
- **THEN** Orca SHALL be called with `--model opus`
- **AND** the note on the epic SHALL name `opus`

#### Scenario: From a plain shell in Orca

- **WHEN** `flow-start --new-session --host codex --model <id> <change>` runs there
- **THEN** `orca agent launch` SHALL be called with `--model <id>`

#### Scenario: In Rex

- **WHEN** `flow-start --new-session --model <id> <change>` starts Claude Code or Codex
  in Rex
- **THEN** the command SHALL carry `--model <id>`

#### Scenario: No model for Claude Code or Codex

- **WHEN** a session of either is started without `--model`
- **THEN** neither Orca nor the host SHALL get a `--model`

#### Scenario: OpenCode without an allowed model

- **WHEN** a new OpenCode session is to be started without `--model`, with
  `opencode/deepseek-v4.1-flash-free` or with `opencode-go/gpt-6-luna`
- **THEN** `flow-start` SHALL exit 2, name the allowed models and create no worktree

#### Scenario: A value that is no model id

- **WHEN** `--model` is empty, begins with `-` or holds a space
- **THEN** `flow-start` SHALL exit 2 and create no worktree

#### Scenario: The session takes the change itself

- **WHEN** `flow-start --here --model <id> <change>` runs
- **THEN** it SHALL exit 2 and take no lock

#### Scenario: Orca does not know the model

- **WHEN** Orca refuses the start because of the model
- **THEN** `flow-start` SHALL show Orca's message and end as after any failed start

## MODIFIED Requirements

### Requirement: The calling host is found from the process tree

`flow_host` SHALL walk the parent processes of the calling script and SHALL
return the first of `codex`, `claude`, `opencode` or `raycast` it meets, or none; `raycast`
is a process named `Raycast Agents`. No environment variable SHALL decide the
host. A `--host` argument SHALL override the walk. `flow-start` SHALL accept
only `claude`, `codex` and `opencode` as hosts and SHALL treat any other host the walk finds
as none. The step that `flow-start --here` prints and the session that
`--new-session` starts SHALL follow the host. A started session SHALL NOT
inherit the caller's `CLAUDECODE`, `CODEX_THREAD_ID`, `CODEX_SESSION_ID`,
`FLOW_OPENCODE_SESSION`, `FLOW_CHANGE` or `FLOW_EPIC`.

#### Scenario: Codex started from inside a Claude pane

- **WHEN** the nearest agent ancestor is `codex` and `CLAUDECODE=1` is set
- **THEN** the host SHALL be `codex`

#### Scenario: A shell run by Raycast Agents

- **WHEN** the shell's parent process is `Raycast Agents`
- **THEN** `flow_host` SHALL return `raycast`
- **AND** `flow-start` run from it SHALL behave as with no host, while
  `--host raycast` SHALL exit 2

#### Scenario: flow-start --here from Codex

- **WHEN** a Codex session runs `flow-start --here <change>`
- **THEN** the printed next step SHALL tell it to use the worktree path as the
  working directory of every command
- **AND** it SHALL NOT mention `EnterWorktree`

#### Scenario: flow-start --new-session from Codex

- **WHEN** a Codex shell runs `flow-start --new-session <change>`
- **THEN** the started command SHALL be `codex -C <worktree>`
- **AND** its environment SHALL NOT contain `CLAUDECODE` or the caller's
  `CODEX_THREAD_ID`

#### Scenario: flow-start --here from OpenCode

- **WHEN** an OpenCode session runs `flow-start --here <change>`
- **THEN** the lock SHALL name host `opencode` and the session id from
  `FLOW_OPENCODE_SESSION`
- **AND** the printed next step SHALL be the one Codex gets

#### Scenario: flow-start --new-session with OpenCode

- **WHEN** `flow-start --new-session --host opencode --model <id> <change>` runs
- **THEN** in Orca the session SHALL be started with `--agent opencode --model <id>`
- **AND** in Rex the started command SHALL be `opencode <worktree> --model <id> --prompt <task>`

#### Scenario: No host and no Rex

- **WHEN** `flow-start` runs with no host found and `rex` absent
- **THEN** it SHALL create the worktree and the lock, print the command that
  would start the session, and start nothing
