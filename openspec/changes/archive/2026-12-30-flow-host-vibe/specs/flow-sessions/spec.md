## MODIFIED Requirements

### Requirement: The flow scripts are core artifacts published to the shared bin

`flow-start`, `flow-done`, `flow-next`, `flow-cleanup`, `flow-panes`,
`flow-session-start`, `flow-session-end`, `flow-session-prompt`,
`flow-session-stop`, `flow-vibe-hook` and the sourced `flow-lib` SHALL live in `reference-implementations/flow/`, SHALL carry a `flow-version` marker, and
SHALL be published to `~/.agenticapps/bin` through the shared installer. Each
SHALL call the others from `~/.agenticapps/bin`. No core file SHALL name
`~/.beads-stores/bin`. Apart from what this specification changes, each SHALL
keep the behaviour of the personal version measured on 2026-12-18.

#### Scenario: One script calls another

- **WHEN** `flow-done` lists the next ready changes
- **THEN** it SHALL run `~/.agenticapps/bin/flow-next`

### Requirement: The calling host is found from the process tree

`flow_host` SHALL walk the parent processes of the calling script and SHALL
return the first of `codex`, `claude`, `opencode`, `vibe` or `raycast` it meets, or none; `raycast`
is a process named `Raycast Agents`. No environment variable SHALL decide the
host. A `--host` argument SHALL override the walk. `flow-start` SHALL accept
only `claude`, `codex`, `opencode` and `vibe` as hosts and SHALL treat any other host the walk finds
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

- **WHEN** `flow-start --new-session --host opencode --model <id> <change>` runs with an
  allowed `<id>`, such as `opencode-go/qwen4-max`
- **THEN** in Orca the session SHALL be started with `--agent opencode --model <id>`
- **AND** in Rex the started command SHALL be `opencode <worktree> --model <id> --prompt <task>`

#### Scenario: No host and no Rex

- **WHEN** `flow-start` runs with no host found and `rex` absent
- **THEN** it SHALL create the worktree and the lock, print the command that
  would start the session, and start nothing

#### Scenario: flow-start --here from Vibe

- **WHEN** a Vibe session runs `flow-start --here <change>`
- **THEN** the lock SHALL name host `vibe` and no session id
- **AND** the printed next step SHALL be the one Codex gets

#### Scenario: flow-start --new-session with Vibe in Rex

- **WHEN** `flow-start --new-session --host vibe --model <id> <change>` runs in Rex
- **THEN** the started command SHALL be
  `vibe --trust --smart-approve --model <id> <task>` in the worktree, with `BEADS_DIR`
  and the change's `DATABASE_URL`, if any, in its environment

### Requirement: A lock belongs to one pane and one session

A lock SHALL record `block`, `host`, `session` and a random `token` that is new
on every acquisition. `flow-start` SHALL take it under a per-repository mutex
and SHALL record the caller's session id. `flow-session-start` SHALL find the
lock by its block, never by working directory except for a session Orca was just
asked to start, and SHALL replace
`session` with its own id. A lock whose host is `vibe` SHALL be found only by a
session of that host. `flow-start` SHALL refuse a change whose lock names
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

#### Scenario: A reviewer below a Vibe session

- **WHEN** a Vibe session that holds a lock runs `codex exec`, and the hooks of that run
  start and end in its pane
- **THEN** the lock SHALL be unchanged during that run and after it

### Requirement: SessionEnd returns at once and releases only its own lock

`flow-session-end` SHALL exit 0 within one second. Its work SHALL run in a
worker detached with every standard stream redirected. It SHALL act only when
the lock of its block records the ending `session_id`, or records none
and the host is `claude` or `vibe`. It SHALL NOT act on a lock whose host is `vibe` when
it runs for another host. A SessionEnd with `reason: clear` SHALL do nothing.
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
prefix rule, unless the host is `vibe` and `BEADS_DIR` already names the store. For
`vibe` it SHALL also print the `DATABASE_URL` of the lock when the environment does not
hold it. It SHALL mark the pane fresh on `source` `startup` or `clear`.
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

#### Scenario: Vibe was started with the variables

- **WHEN** a Vibe session starts with `BEADS_DIR` naming the store and the lock's
  `DATABASE_URL`
- **THEN** the output SHALL say that `BEADS_DIR` is set and SHALL print no prefix rule

#### Scenario: Vibe was started by hand

- **WHEN** a Vibe session that holds a lock with a database starts without them
- **THEN** the output SHALL give the prefix rule for both

### Requirement: Before each prompt, new mail is announced

`flow-session-prompt --host <claude|codex|opencode|vibe>` SHALL be the `UserPromptSubmit`
hook; for OpenCode and Vibe their plugin calls it. For mail it SHALL read `cwd` and `session_id` from the payload on stdin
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
`claude`, `codex`, `opencode` or `vibe` agent in Orca, a chat or a terminal; `--host` makes no caller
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

### Requirement: flow-start names the model of a new session

`flow-start --model <id>` SHALL start the new session with that model: in Orca by
Orca's `--model`, for `vibe` by the `--model` of Vibe, in Rex and in the command printed without Rex by the `--model` of the
host. Without `--model`, `claude` and `codex` SHALL be started exactly as before. The
note on the epic SHALL name the model that was given.

The id SHALL begin with a letter or digit and hold only letters, digits and
`. _ : / @ [ ] -`. Any other value, an empty or a missing one included, SHALL be refused with
exit 2, and so SHALL `--model` when the session that runs `flow-start` takes the change
itself, with `--here` or by default; that message SHALL name `--new-session`. The id
SHALL reach Orca and the host unchanged as one argument.

A new `opencode` session SHALL be started only with a model whose id begins with
`opencode-go/deepseek`, `opencode-go/qwen`, `opencode-go/kimi` or `opencode-go/glm`.
Without one, `flow-start` SHALL exit 2 and say which models it takes. A new `vibe`
session SHALL be started only with `--model`, whatever the id; without it `flow-start`
SHALL exit 2 and say so. Each of these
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

- **WHEN** the value of `--model` is missing, empty, begins with `-` or holds a space
- **THEN** `flow-start` SHALL exit 2 and create no worktree

#### Scenario: The session takes the change itself

- **WHEN** an agent runs `flow-start --model <id> <change>`, with `--here` or without a mode
- **THEN** it SHALL exit 2, name `--new-session` and create no worktree and no lock

#### Scenario: Orca does not know the model

- **WHEN** Orca refuses the start because of the model
- **THEN** `flow-start` SHALL show Orca's message, remove its lock, keep the worktree and
  exit 1

#### Scenario: Without Rex

- **WHEN** `flow-start --new-session --model <id> <change>` runs outside Orca without `rex`
- **THEN** the printed command SHALL carry `--model <id>` and the note SHALL name it

#### Scenario: A file name matches the id

- **WHEN** `--model opus[1m]` is given in a directory with a file `opus1`
- **THEN** the session SHALL be started with `opus[1m]`

#### Scenario: Vibe without a model

- **WHEN** a new Vibe session is to be started without `--model`
- **THEN** `flow-start` SHALL exit 2, name `--model` and create no worktree

## ADDED Requirements

### Requirement: A Vibe session runs the flow hooks through its plugin

`flow-vibe-hook <start|prompt|end>` SHALL read Vibe's payload on stdin and hand it
unchanged to `flow-session-start`, `flow-session-prompt` or `flow-session-end` with
`--host vibe`. The text the first two print SHALL go to Vibe as
`hook_specific_output.additional_context` in one JSON object, and nothing SHALL be printed
when there is none. It SHALL call `flow-session-end` only for the reason `exit`. What the
scripts leave running SHALL survive the end of the hook. It SHALL always exit 0, and SHALL
do nothing when `claude`, `codex`, `opencode` or another `vibe` is above the Vibe process
it runs in. On `prompt` it SHALL note in the flow state, for this block, the token of the
lock the block holds.

#### Scenario: A worker starts in Orca

- **WHEN** `flow-start` opened Vibe in a terminal and its session starts
- **THEN** the starting lock SHALL carry the block of that terminal and the session id
- **AND** the epic SHALL be in the context of the first message

#### Scenario: Vibe ends

- **WHEN** Vibe quits or its terminal is closed
- **THEN** the lock SHALL be released

#### Scenario: Another session in the same Vibe

- **WHEN** a session is replaced by `/clear`, `/resume` or a rewind
- **THEN** the lock SHALL stay and SHALL carry the new session id

#### Scenario: Vibe below another agent

- **WHEN** a Claude Code session that holds a lock runs `vibe -p`
- **THEN** the lock SHALL be unchanged during that run and after it

#### Scenario: A repository without a store

- **WHEN** a session runs in a repository without a store
- **THEN** the hook SHALL print nothing

### Requirement: flow-start gives Vibe its task in a terminal it opened

In Orca, `flow-start --new-session` with host `vibe` SHALL create a terminal in the
worktree that runs `vibe --trust --smart-approve --model <id>`, with `BEADS_DIR` and the
change's `DATABASE_URL`, if any, in its environment. It SHALL wait up to 60 seconds until
the lock, still with the token this start wrote, carries the block of that terminal, and only then give the task with
`orchestration worker-start --terminal`. When the caller is no agent, the task SHALL be on
Vibe's command line instead. It SHALL then wait up to 30 seconds until the session has got
a message after the task was given, known by a note with the token of this start's lock; with the task on the
command line, any message since the start counts. The task for a worker SHALL say that messages of the orchestrator about the
change are part of it.

When the time for the lock is over, `flow-start` SHALL look once more under the mutex: if a
session has taken it by then, it SHALL go on, otherwise it SHALL remove its lock, give no
task and exit 1. When no message arrives in time, it SHALL exit
1 and leave the lock to the session. In both cases it SHALL leave the terminal open, name
it and the command that reads it, print nothing of its screen, say that Vibe may be waiting for a sign-in, and leave the
epic as it was. When Orca refuses the terminal or the task, `flow-start` SHALL show Orca's
message, close the terminal it opened, remove its lock and exit 1. It SHALL remove a lock
only under the mutex and only while the lock carries the token this start wrote.

In Orca a caller whose own lock has a `reports_to` is a worker, and Orca refuses it
`--terminal`. There `flow-start` SHALL refuse it a new Vibe session with exit 2 before it
creates anything, and say that the orchestrator has to run the command.

#### Scenario: The orchestrator starts a Vibe worker

- **WHEN** an agent in Orca runs `flow-start --new-session --host vibe --model <id> <change>`
- **THEN** the terminal SHALL be created in the worktree with that model and `--trust`
- **AND** the task SHALL be given with `--terminal` and that terminal's handle after the
  lock has a block

#### Scenario: Vibe is not signed in

- **WHEN** no session has taken the lock when the time is over
- **THEN** no task SHALL be given, no lock of this start SHALL remain, and the message
  SHALL name the terminal and the sign-in

#### Scenario: The task is lost behind a dialog

- **WHEN** Orca reports the task as delivered and the session gets no message
- **THEN** `flow-start` SHALL exit 1 and say that Vibe has not taken up the task

#### Scenario: Somebody typed before the task came

- **WHEN** the session got a message before the task was given and none after it
- **THEN** `flow-start` SHALL exit 1 as when the task is lost

#### Scenario: The lock has a new owner when the start fails

- **WHEN** another start took the change while this one waited
- **THEN** that lock SHALL be unchanged

#### Scenario: A worker calls

- **WHEN** in Orca a session whose lock has a `reports_to` runs
  `flow-start --new-session --host vibe --model <id> <change>`
- **THEN** it SHALL exit 2 and create no worktree, terminal or lock

#### Scenario: A plain shell in Orca

- **WHEN** the same command runs there without an agent above it
- **THEN** Vibe SHALL be started with the task on its command line and without a report
