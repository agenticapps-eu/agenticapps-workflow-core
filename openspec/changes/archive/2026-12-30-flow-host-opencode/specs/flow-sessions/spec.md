## ADDED Requirements

### Requirement: An OpenCode session runs the flow hooks through the plugin

On the first message of a session in an OpenCode process, before the model answers, the
plugin SHALL run `flow-session-start --host opencode` with the directory, the session id
and `source` `startup` for a session created since the process started, else `resume`.
Its output SHALL be in the system prompt of every model call of that session. Every
variable it exports, and `FLOW_OPENCODE_SESSION` with the session id, SHALL be in the
environment of the shell commands of that OpenCode process in that directory, those of
subagents included. Messages SHALL be handled one after the other. On each message the plugin SHALL run
`flow-session-prompt` and add its output, if any, to the message. A hook that is
missing, fails or takes too long (30 seconds at the start, 3 for the mail) SHALL NOT
stop the message.

The scripts SHALL be run by absolute path with the payload on stdin, and no value
SHALL become part of the text of a shell command. The file that carries the variables SHALL be readable only by the user and be
deleted on every path. No value of `DATABASE_URL` SHALL be logged or put into a prompt
by the plugin.

After the OpenCode process has ended, `flow-session-end --host opencode` SHALL run with
the directory and the id of the session whose start ran last, which is the one the lock
names. The script decides whether that session owns the lock. When the plugin is unloaded and the process
goes on for more than ten seconds, it SHALL NOT run.

The plugin SHALL run nothing in a process below another `claude`, `codex` or `opencode`,
and nothing for a session that has a parent session or about which OpenCode gives no
answer.

#### Scenario: A worker starts in Orca

- **WHEN** `flow-start` started an OpenCode session and its first message arrives
- **THEN** the starting lock SHALL carry its block and session id
- **AND** the epic SHALL be in the system prompt, and `BEADS_DIR` and the lock's
  `DATABASE_URL` in the environment of its shell commands

#### Scenario: A reviewer below another agent

- **WHEN** a Claude Code session that holds a lock runs `opencode run`
- **THEN** the lock SHALL be unchanged during that run and after it

#### Scenario: A subagent

- **WHEN** a session with a parent session gets a message
- **THEN** no hook SHALL run, and its shell commands SHALL have the variables

#### Scenario: A new session in the same process

- **WHEN** the user starts another session in the same OpenCode
- **THEN** `flow-session-start` SHALL run for it with `source` `startup`, and the lock
  SHALL carry its id

#### Scenario: OpenCode ends in a Rex pane

- **WHEN** the process of the session that holds the lock ends
- **THEN** the lock SHALL be released

#### Scenario: OpenCode reloads its configuration

- **WHEN** the plugin is unloaded and the process goes on
- **THEN** the lock SHALL stay
- **AND** when the process ends later, also without another message, the lock SHALL be released in a Rex pane

#### Scenario: A repository without a store

- **WHEN** a session runs in a repository without a store
- **THEN** nothing SHALL be added to its prompt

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

- **WHEN** `flow-start --new-session --host opencode <change>` runs
- **THEN** in Orca the session SHALL be started with `--agent opencode`
- **AND** in Rex the started command SHALL be `opencode <worktree> --prompt <task>`

#### Scenario: No host and no Rex

- **WHEN** `flow-start` runs with no host found and `rex` absent
- **THEN** it SHALL create the worktree and the lock, print the command that
  would start the session, and start nothing

### Requirement: Before each prompt, new mail is announced

`flow-session-prompt --host <claude|codex|opencode>` SHALL be the `UserPromptSubmit`
hook; for OpenCode the plugin calls it. For mail it SHALL read `cwd` and `session_id` from the payload on stdin
and nothing else; it SHALL hand the payload to `flow-overview hook prompt`,
in any directory and before the check for a store, which
returns at once. In a repository with a store, it SHALL print the output of
`flow-mail notify --new --session <session_id>` for the profile
`<host>-<repo>`. Anywhere else, with a missing or invalid `--host`, without
`cwd` or without `jq`, it SHALL print nothing. It SHALL never print a decision
that blocks the prompt, SHALL print nothing that begins with `[` or `{`, and
SHALL always exit 0.

#### Scenario: New mail

- **WHEN** a prompt is submitted in a repository with a store and an unread
  thread not announced before in this session
- **THEN** the hook prints the notice and exits 0

#### Scenario: Nothing new

- **WHEN** the same thread is still unread at the next prompt
- **THEN** the hook prints nothing

#### Scenario: No store

- **WHEN** a prompt is submitted in a repository without a store
- **THEN** the hook prints nothing, calls no board and exits 0

#### Scenario: A broken payload

- **WHEN** stdin is not JSON or has no `cwd`
- **THEN** the hook prints nothing and exits 0

### Requirement: The session limit counts per orchestrator

When `flow-start` starts a new session, it SHALL refuse with exit 3, before it
creates a worktree, a lock or a session, when the sessions it counts have reached
`FLOW_MAX_SESSIONS` (default 3). The orchestrator of a new session is the calling
`claude`, `codex` or `opencode` agent in Orca, a chat or a terminal; `--host` makes no caller
an orchestrator. With one, `flow-start` SHALL count the live and the starting
Orca sessions of every repository whose lock names it as `reports_to`, and no
others. Without one, it SHALL count the sessions that report to nobody, and no
others: the live and the starting ones in Orca and every labelled Rex pane. The
refusal SHALL say which of the two it counted. A session Orca gives no answer
about SHALL count, and when Rex gives no answer, every session whose lock names a
Rex block.

For a new session `FLOW_MAX_SESSIONS` SHALL be one to four digits, read as a
decimal number; unset or empty means the default. `flow-start`
SHALL refuse any other value with exit 2 and a message that names the variable and
the value, before it creates anything.

`--here` SHALL NOT be limited, nor a start outside Orca without `rex`, which
starts no session. The count is taken once, at the call: starts that overlap do
not see each other and MAY together exceed the limit.

`flow-panes` SHALL print the `reports_to` of each session as its fourth column,
and `-` when there is none or it is not a plain word. When Rex gives no answer
within ten seconds, for all its sessions together, `flow-panes` SHALL list the Rex
sessions from their locks. An answer without an id for each session and pane is no
answer. A live Rex pane without a `flow:` label that a lock names SHALL be listed
from that lock.

#### Scenario: Another orchestrator is busy

- **WHEN** three sessions report to orchestrator A and orchestrator B runs
  `flow-start --new-session`
- **THEN** the session SHALL be started

#### Scenario: The orchestrator has three sessions in several repositories

- **WHEN** three sessions in two repositories report to the caller, one of them
  still starting
- **THEN** `flow-start --new-session` SHALL exit 3 and create no worktree

#### Scenario: Sessions without an orchestrator

- **WHEN** three sessions run that report to nobody
- **THEN** an orchestrator without sessions of its own SHALL be able to start one
- **AND** a start from a plain shell SHALL be refused with exit 3

#### Scenario: A plain shell while orchestrators are busy

- **WHEN** three sessions report to an orchestrator and none runs without one
- **THEN** a start from a plain shell SHALL be started

#### Scenario: A session is gone

- **WHEN** one of the caller's three sessions is no longer live
- **THEN** it SHALL NOT be counted

#### Scenario: Orca does not answer

- **WHEN** three locks name the caller and Orca does not answer
- **THEN** `flow-start --new-session` SHALL exit 3

#### Scenario: A session taken here

- **WHEN** the caller has three sessions and runs `flow-start --here`
- **THEN** it SHALL take the change

#### Scenario: Another limit

- **WHEN** the caller has three sessions and `FLOW_MAX_SESSIONS` is 4
- **THEN** `flow-start --new-session` SHALL start the session

#### Scenario: flow-panes lists the orchestrator

- **WHEN** a session reports to `orca:C1` and a Rex pane is labelled `flow:c`
- **THEN** the line of the first SHALL end in `orca:C1` and that of the second in
  `-`

#### Scenario: Rex fails or hangs

- **WHEN** three locks without an orchestrator name Rex blocks and Rex fails or
  hangs
- **THEN** `flow-panes` SHALL list the three
- **AND** a start from a plain shell in Orca SHALL be refused with exit 3

#### Scenario: Rex answers only in part

- **WHEN** Rex lists its sessions but fails or hangs when asked for the panes of one
- **THEN** `flow-panes` SHALL list the sessions of all locks that name a Rex block
- **AND** all questions together SHALL take ten seconds at most

#### Scenario: A Rex pane never got its label

- **WHEN** a lock names a live Rex pane that has no `flow:` label
- **THEN** `flow-panes` SHALL list it with the change of the lock

#### Scenario: The limit is no number

- **WHEN** `FLOW_MAX_SESSIONS` is `abc` and `flow-start --new-session` runs
- **THEN** it SHALL exit 2, name the variable and create nothing
