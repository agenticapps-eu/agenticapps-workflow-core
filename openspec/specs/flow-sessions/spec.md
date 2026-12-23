# flow-sessions Specification

## Purpose
Governs flow: one change per session, tracked in a private Beads store and
driven by the scripts in the shared bin. It applies only to a repository with a
store. The calling host is found from the process tree. A lock belongs to one
pane and one session, and only that session's end releases it. Repository
specifics come from repos.yaml, validated before use. The skill names no host,
and personal scripts are optional.
## Requirements
### Requirement: Flow applies only to a repository with a store

Every flow script and the `flow-beads` skill SHALL resolve the repository name
from the common git directory and SHALL do nothing visible when
`~/.beads-stores/<repo>` does not exist. A hook SHALL exit 0 and print nothing
in that case. The one exception is the overview panel (`flow-overview`), which
shows any repository's session and never prints.

#### Scenario: A session starts in a repository without a store

- **WHEN** `flow-session-start` runs for a working directory whose repository
  has no store
- **THEN** it SHALL print nothing and exit 0

#### Scenario: A worktree resolves to its main checkout's store

- **WHEN** it runs in a linked worktree of a repository that has a store
- **THEN** it SHALL use that store

### Requirement: The flow scripts are core artifacts published to the shared bin

`flow-start`, `flow-done`, `flow-next`, `flow-cleanup`, `flow-panes`,
`flow-session-start`, `flow-session-end`, `flow-session-prompt`,
`flow-session-stop` and the sourced `flow-lib` SHALL live in `reference-implementations/flow/`, SHALL carry a `flow-version` marker, and
SHALL be published to `~/.agenticapps/bin` through the shared installer. Each
SHALL call the others from `~/.agenticapps/bin`. No core file SHALL name
`~/.beads-stores/bin`. Apart from what this specification changes, each SHALL
keep the behaviour of the personal version measured on 2026-12-18.

#### Scenario: One script calls another

- **WHEN** `flow-done` lists the next ready changes
- **THEN** it SHALL run `~/.agenticapps/bin/flow-next`

### Requirement: The calling host is found from the process tree

`flow_host` SHALL walk the parent processes of the calling script and SHALL
return the first of `codex`, `claude` or `raycast` it meets, or none; `raycast`
is a process named `Raycast Agents`. No environment variable SHALL decide the
host. A `--host` argument SHALL override the walk. `flow-start` SHALL accept
only `claude` and `codex` as hosts and SHALL treat any other host the walk finds
as none. The step that `flow-start --here` prints and the session that
`--new-session` starts SHALL follow the host. A started session SHALL NOT
inherit the caller's `CLAUDECODE`, `CODEX_THREAD_ID`, `CODEX_SESSION_ID`,
`FLOW_CHANGE` or `FLOW_EPIC`.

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

#### Scenario: No host and no Rex

- **WHEN** `flow-start` runs with no host found and `rex` absent
- **THEN** it SHALL create the worktree and the lock, print the command that
  would start the session, and start nothing

### Requirement: A lock belongs to one pane and one session

A lock SHALL record `block`, `host`, `session` and a random `token` that is new
on every acquisition. `flow-start` SHALL take it under a per-repository mutex
and SHALL record the caller's session id. `flow-session-start` SHALL find the
lock by `block == REX_BLOCK`, never by working directory, and SHALL replace
`session` with its own id. `flow-start` SHALL refuse a change whose lock names
a live pane other than the caller's, whichever host holds it.

#### Scenario: Claude asks for a change Codex holds

- **WHEN** a Codex pane holds the lock of change X and a Claude session in
  another pane runs `flow-start X`
- **THEN** `flow-start` SHALL refuse and SHALL focus the holding pane

#### Scenario: A second session opens in the held worktree

- **WHEN** a session in another pane starts with its working directory in the
  worktree of a held change
- **THEN** the lock's `session` SHALL be unchanged

#### Scenario: /clear in the holding pane

- **WHEN** SessionStart with `source: clear` arrives in the holding pane
- **THEN** the lock's `session` SHALL become the new `session_id`

### Requirement: SessionEnd returns at once and releases only its own lock

`flow-session-end` SHALL exit 0 within one second. Its work SHALL run in a
worker detached with every standard stream redirected. It SHALL act only when
the lock of its `REX_BLOCK` records the ending `session_id`, or records none
and the host is `claude`. A SessionEnd with `reason: clear` SHALL do nothing.
The worker SHALL take the mutex, SHALL release the lock only if its token is
still the one captured by the hook, SHALL stop the repository's shared database
only while it holds the mutex and no lock of that repository remains, and
SHALL delete its payload file on every path.

#### Scenario: A thread replaced by /clear ends later

- **WHEN** SessionEnd arrives for a `session_id` that is not the lock's
  `session`
- **THEN** the lock SHALL stay

#### Scenario: The process exits with two threads

- **WHEN** two SessionEnd events arrive for the same pane, one for the lock's
  `session`
- **THEN** the lock SHALL be released once, and the other event SHALL change
  nothing

#### Scenario: A new lock replaces the one the worker captured

- **WHEN** the worker runs after `flow-start` has taken the change again with a
  new token
- **THEN** the worker SHALL leave the new lock and the database alone

#### Scenario: Timing

- **WHEN** `flow-session-end` runs with any payload
- **THEN** it SHALL exit 0 in under one second and SHALL leave no file in the
  working directory

### Requirement: SessionStart prints the change state as plain text

`flow-session-start` SHALL print plain text on stdout: the store, the current
change's epic, in-progress, ready and waiting beads, open needs-decision beads
and the memories. It SHALL tell the session how `BEADS_DIR` is set. With
`CLAUDE_ENV_FILE` set it SHALL export it there; otherwise it SHALL print the
prefix rule. It SHALL mark the pane fresh on `source` `startup` or `clear`.
It SHALL then append the output of `flow-mail notify --session <session_id>`
for the profile `<host>-<repo>`, with `--change <change>` only when the change
it derived passes `valid_change` and the branch is not the default branch
(`origin/HEAD`, else `main`).
Before all of this, in any directory and with or without a store, it SHALL hand
the payload to `flow-overview hook start`, which returns at once.

#### Scenario: A host with an environment file

- **WHEN** `CLAUDE_ENV_FILE` is set
- **THEN** `BEADS_DIR` SHALL be appended to it as an export line

#### Scenario: A host without one

- **WHEN** it is not set
- **THEN** the output SHALL tell the session to prefix every `bd` call with
  `BEADS_DIR=<store>`

#### Scenario: Unread mail at session start

- **WHEN** a session starts in a repository with a store and the profile has
  an unread thread for the current change
- **THEN** the output ends with lines beginning `flow-mail:` that name it

#### Scenario: A branch that is not a change id

- **WHEN** the branch name fails `valid_change`
- **THEN** `notify` runs without `--change`

### Requirement: Repository specifics come from repos.yaml, validated

The ticket label, ticket id pattern, ticket URL and database service, port,
user and name prefix SHALL be read from the repository's entry in
`~/.config/flow/repos.yaml`. A missing file or field SHALL take the default
in the design. `id_pattern` SHALL be read when `ticket_pattern` is absent. No
flow script or the skill SHALL contain a tracker name, a ticket id pattern, a
database user or a team name. Every value SHALL be validated before use and
passed as an argument, never evaluated. An invalid value SHALL be refused,
naming the field, before anything is created. Core SHALL ship
`repos.example.yaml` as documentation and SHALL NOT ship or publish a real
`repos.yaml`.

#### Scenario: A repository without a ticket tracker

- **WHEN** an epic carries `change:panel-x` and no ticket label, and there is
  no `repos.yaml`
- **THEN** `flow-start panel-x` SHALL create the branch `panel-x`

#### Scenario: A repository with a ticket label

- **WHEN** the entry sets `ticket_label: clickup` and the epic carries
  `clickup:1240npabcde`
- **THEN** the branch SHALL be `1240npabcde-<change>`

#### Scenario: A ticket label set but the epic has none

- **WHEN** the entry sets `ticket_label` and the epic carries no such label
- **THEN** the branch SHALL be `<change>`

#### Scenario: Only the old field name

- **WHEN** the entry has `id_pattern` and no `ticket_pattern`
- **THEN** `id_pattern` SHALL be used as the ticket pattern

#### Scenario: A hostile change id

- **WHEN** `flow-start 'x;rm -rf ~'` runs
- **THEN** it SHALL refuse naming the change id, and SHALL create no branch,
  worktree or lock

#### Scenario: A repository without a database

- **WHEN** the entry has no `db_service`
- **THEN** `flow-start` SHALL start no container and SHALL set no
  `DATABASE_URL`

### Requirement: Personal scripts are optional and Todoist is not called

The core scripts SHALL call `flow-status` only when
`$FLOW_PERSONAL_BIN/flow-status` (default `~/.config/flow/bin`) is
executable, and SHALL NOT fail when it is absent. They SHALL NOT call
`needs-me-sync` or any Todoist interface.

#### Scenario: No personal scripts

- **WHEN** the personal bin directory does not exist
- **THEN** `flow-session-start` and `flow-done` SHALL complete with exit 0

### Requirement: The skill names no host

`skills/flow-beads/SKILL.md` SHALL name no host, tracker or team, and no
host-specific tool or variable. Where hosts differ, it SHALL describe the
capability (a tool that moves the session into a worktree, an environment file
a hook can export to) and SHALL tell the session what to do without it.

#### Scenario: The skill is scanned

- **WHEN** the skill is searched case-insensitively, by word, for `claude`,
  `codex`, `opencode`, `pi`, `omp`, `clickup`, `todoist`, `neuroflash`,
  `EnterWorktree` and `CLAUDE_ENV_FILE`
- **THEN** none SHALL be found

### Requirement: Before each prompt, new mail is announced

`flow-session-prompt --host <claude|codex>` SHALL be the `UserPromptSubmit`
hook. For mail it SHALL read `cwd` and `session_id` from the payload on stdin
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

### Requirement: When a turn ends, only the panel learns of it

`flow-session-stop --host <claude|codex>` SHALL be the `Stop` hook. It SHALL hand
the payload to `flow-overview hook stop`, SHALL print nothing, SHALL never block
the stop and SHALL always exit 0.

#### Scenario: A turn ends

- **WHEN** the hook runs with any payload, valid or not
- **THEN** it prints nothing and exits 0

