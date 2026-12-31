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

### Requirement: When a turn ends, only the panel learns of it

`flow-session-stop --host <claude|codex>` SHALL be the `Stop` hook. It SHALL hand
the payload to `flow-overview hook stop`, SHALL print nothing, SHALL never block
the stop and SHALL always exit 0.

#### Scenario: A turn ends

- **WHEN** the hook runs with any payload, valid or not
- **THEN** it prints nothing and exits 0

### Requirement: A session in Orca holds a lock like one in Rex

The block of a session SHALL be `REX_BLOCK`, else `orca:<ORCA_AGENT_SESSION_ID>`,
else `orca:pane:<ORCA_PANE_KEY>`, and every flow script SHALL use it where it
used `REX_BLOCK`. An Orca block SHALL count as live while Orca lists its chat or
its connected terminal. SessionEnd in an Orca chat SHALL release no lock.

#### Scenario: The app is closed

- **WHEN** `flow-next` runs while Orca does not answer
- **THEN** the locks of Orca sessions SHALL stay

#### Scenario: The chat is gone

- **WHEN** Orca answers and lists neither the chat nor the terminal of a lock
- **THEN** `flow-next` SHALL drop that lock

#### Scenario: An idle chat's process ends

- **WHEN** SessionEnd arrives in an Orca chat that holds a change
- **THEN** the lock SHALL stay

### Requirement: No answer about a session is not the end of it

When Rex or Orca is missing, fails, takes longer than ten seconds or answers only
in part, every block of it
that a lock or done record names SHALL count as live. No script SHALL remove a
lock, a worktree, a database or a record on such an answer.

A block that is in the list of live blocks SHALL be found there whatever the
length of the list and the load of the machine.

#### Scenario: rex is not on PATH

- **WHEN** `flow-cleanup` runs without `rex` on PATH and a merged record names a
  Rex pane
- **THEN** the worktree, its database and the record SHALL stay

#### Scenario: A long list of live blocks

- **WHEN** the list of live blocks is longer than a pipe holds and a lock names the
  first one
- **THEN** `flow-start` SHALL refuse the change as running, `flow-next` SHALL keep
  the lock, `flow-panes` SHALL list the session and `flow-cleanup` SHALL keep its
  worktree

### Requirement: A session started from an agent in Orca reports back

`flow-start --new-session` called by an agent in Orca SHALL start the host as an
Orca worker in the change's worktree. It SHALL write the lock with an empty
block, a `starting` time and the caller as `reports_to`, and release the mutex,
before the start. SessionStart SHALL take a lock that is starting, has no block
and names its worktree and host, and no other lock by worktree. A start counts
for three minutes; `flow-next` SHALL drop a starting lock older than that which
still has no block. When the start
fails, `flow-start` SHALL remove its lock unless a session has taken it, keep
the worktree, leave the epic as it was and exit 1.

#### Scenario: The worker takes its lock

- **WHEN** the started session's SessionStart hook runs in the worktree
- **THEN** the lock's `block` and `session` SHALL be that session's

#### Scenario: Another session opens in the worktree later

- **WHEN** a second session starts there after the lock has a block
- **THEN** the lock SHALL be unchanged

#### Scenario: The start fails

- **WHEN** Orca reports that no session was started
- **AND** no session has taken the lock
- **THEN** no lock of this start SHALL remain and `flow-start` SHALL exit 1

#### Scenario: A plain shell in Orca

- **WHEN** `flow-start --new-session` runs there without an agent above it
- **THEN** the session SHALL be started without a report

### Requirement: The orchestrator learns of the merge

In a session with `reports_to`, `flow-done` SHALL tell it to report and SHALL
offer no next change. After the merge, its background process SHALL send the
orchestrator, when that is a chat, how it went: merged and closed, merged with
the epic still open and why, not merged, or that the state of the PR is not
known. The last SHALL name the epic and the log and leave out the text of `gh`.
It SHALL try ten times, half a minute apart, until Orca takes the message,
and then give up.

#### Scenario: The merge comes after the report

- **WHEN** the PR merges after the worker reported and Beads closes the epic
- **THEN** a message that the epic is closed SHALL be sent to the orchestrator

#### Scenario: Beads refuses to close the epic

- **WHEN** the PR merged and beads are open or Beads refuses to close the epic
- **THEN** the message SHALL say that the epic stays open and why, and SHALL NOT
  say that it is closed

#### Scenario: The PR is closed without a merge

- **WHEN** the background process finds the PR closed and not merged
- **THEN** it SHALL send the orchestrator that the change is not merged

#### Scenario: GitHub gives no answer at the end

- **WHEN** the background process ends without knowing the state of the PR
- **THEN** it SHALL send the orchestrator that this state is not known and that it
  did not close the epic

### Requirement: A planned change that waits is not offered

`flow-next` SHALL list a `planned` epic only when Beads reports it ready and no
lock names it. When Beads gives no answer it SHALL say so on stderr.

#### Scenario: The second change of a plan

- **WHEN** the epic of change B depends on the epic of change A, which is not closed
- **THEN** `flow-next` SHALL list A and not B
- **AND** once A's epic is closed, it SHALL list B

### Requirement: A pointer lets bd find the store without BEADS_DIR

`flow-store-link [<repo> ...]` SHALL write `.beads/redirect`, holding the path of
`~/.beads-stores/<repo>`, into the main checkout of each named repository, or of
every repository with a store. It SHALL write nothing where git does not ignore
`.beads` or where `.beads` exists and is not such a pointer, and SHALL name the
reason. `--check` SHALL report and write nothing. `--remove` SHALL remove only a
pointer to flow's store. A symbolic link, and a file git tracks, SHALL count as
not such a pointer. A repository name SHALL be a plain word. Only a main checkout
SHALL be linked, and when several checkouts have the name and `repos.yaml` names
none, none of them. No store SHALL be changed.

The exit code SHALL be 0 when every repository with a checkout is as asked, 1
when one is not, and 2 for a wrong argument.

#### Scenario: bd without BEADS_DIR

- **WHEN** a repository is linked and `bd` runs without `BEADS_DIR` in its main
  checkout, a directory of it or a linked worktree
- **THEN** it SHALL use `~/.beads-stores/<repo>`, and git SHALL show no change

#### Scenario: Linked twice

- **WHEN** `flow-store-link` runs again
- **THEN** it SHALL change nothing and exit 0

#### Scenario: The ignore rule is missing

- **WHEN** git would show `.beads/redirect` as untracked
- **THEN** nothing SHALL be written, the rule SHALL be named and the exit code
  SHALL be 1

#### Scenario: The repository uses Beads itself

- **WHEN** `.beads` holds anything but a pointer to flow's store
- **THEN** it SHALL be left as it is, also with `--remove`

#### Scenario: A checkout is not found

- **WHEN** a store has no main checkout on this machine
- **THEN** it SHALL be named and skipped, and the others SHALL be linked

### Requirement: flow-done releases a change only when its PR is known

Without `--blocked`, `flow-done` SHALL ask GitHub for the branch's PR before it
removes the lock or writes the done record. When it gets no PR, or
an answer without a number and a state, it SHALL change neither, SHALL exit 1 and
SHALL say on stderr whether there is no PR or GitHub could not be asked, the
latter with the first lines of the error of `gh`. The message SHALL say that the
lock is kept when there is one, and only then. `--no-wait` SHALL make no
difference to this.

#### Scenario: No PR yet

- **WHEN** `flow-done` runs on a pushed branch without a PR
- **THEN** the lock SHALL be unchanged, no done record SHALL be written and the
  exit code SHALL be 1
- **AND** the message SHALL say that there is no PR and that the lock is kept

#### Scenario: GitHub cannot be asked

- **WHEN** `gh` fails for another reason than a missing PR
- **THEN** the lock SHALL be unchanged, no done record SHALL be written and the
  exit code SHALL be 1
- **AND** the message SHALL show the error of `gh` and SHALL NOT say that there
  is no PR

#### Scenario: A later run fails

- **WHEN** an earlier `flow-done` removed the lock and `gh` fails on the next run
- **THEN** the done record SHALL be unchanged and the message SHALL NOT claim
  that a lock is kept

#### Scenario: The PR is open

- **WHEN** `flow-done` finds the PR open
- **THEN** it SHALL remove the lock, write the done record with `merged: false`
  and leave the epic open until the merge

#### Scenario: The change is paused

- **WHEN** `flow-done --blocked` runs on a pushed branch without a PR
- **THEN** it SHALL release the lock without asking GitHub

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

### Requirement: flow-done calls an epic closed only when Beads closed it

After the merge, `flow-done` SHALL say that the epic is closed only when
`bd close` succeeded. It SHALL NOT try while beads other than `discovered` ones
are open, and SHALL NOT force the close. When the epic stays open, it SHALL say so
and why, on stdout and in a note on the epic: how many beads are not done, or the
reason of Beads in quotes, as one line of printable ASCII, 600 bytes at most. Nothing
it prints, notes or sends SHALL then call the epic or the change closed or done. The exit code SHALL be 0 and the done record SHALL say
`merged: true` in both cases.

#### Scenario: Only a discovered bead is open

- **WHEN** the PR is merged and the epic has an open `discovered` child
- **THEN** `flow-done` SHALL say that the epic stays open, with the reason of Beads
- **AND** it SHALL NOT say that the epic is done or closed

#### Scenario: Beads refuses without an open child

- **WHEN** the PR is merged and another open bead blocks the epic
- **THEN** `flow-done` SHALL say that the epic stays open, with the reason of Beads

#### Scenario: Other beads are open

- **WHEN** the PR is merged and the epic has an open child that is not `discovered`
- **THEN** `flow-done` SHALL say that the epic stays open and how many such beads
  are not done

#### Scenario: Nothing is open

- **WHEN** the PR is merged and Beads closes the epic
- **THEN** `flow-done` SHALL say that the epic is closed

### Requirement: The background process notes an unknown end

When `gh` fails on the last question of the background process of `flow-done`, or
answers without a number and a state, the process SHALL note on the epic that the
state of the PR is not known and that it did not close the epic, without the text
of `gh`. The exit code SHALL be 1 and the done record SHALL keep `merged: false`.

#### Scenario: A session without an orchestrator

- **WHEN** `gh` fails at the end of the wait and the session has no `reports_to`
- **THEN** the note SHALL be on the epic and no message SHALL be sent

### Requirement: A later flow-done keeps the done record

When `flow-done` releases a change and there is no lock, it SHALL keep a readable
done record that names the current branch, with every field, and SHALL only set
`main` and `merged: false`. When there is no such record, it SHALL write a new
one. A lock SHALL win over a record. When the record cannot be written, `flow-done`
SHALL leave the lock and the old record, say so on stderr and exit 1.

#### Scenario: Run again before the merge

- **WHEN** an earlier `flow-done` removed the lock and wrote a record with
  `reports_to` and `database`, and `flow-done` runs again while the PR is open
- **THEN** the record SHALL still have both, with `merged: false`
- **AND** the background process it starts SHALL tell that orchestrator of the merge

#### Scenario: Neither lock nor record

- **WHEN** `flow-done` runs without a lock and without a done record
- **THEN** it SHALL write a new record with the worktree, branch and epic

#### Scenario: The record is of another branch or not readable

- **WHEN** there is no lock and the record names another branch or is no JSON
- **THEN** `flow-done` SHALL write a new record for the current branch

#### Scenario: The record cannot be written

- **WHEN** the new record cannot be put in place
- **THEN** the lock SHALL stay and the exit code SHALL be 1

### Requirement: flow-done calls only a finished change done

In a session without an orchestrator, `flow-done` SHALL have the user told that
the change is done only when its PR is merged and its epic closed. After
`--blocked` it SHALL say that the change is paused and only blocked beads are
left. While the PR is open it SHALL name the PR, say that it is not merged yet,
and say what follows: a background process that waits up to so many minutes for
the merge and then closes the epic, or with `--no-wait` another `flow-done` after
the merge. The offer of `/clear` and `/compact` SHALL stay in
every case.

#### Scenario: The change is paused

- **WHEN** `flow-done --blocked` ends
- **THEN** the closing text SHALL say that the change is paused, not that it is done

#### Scenario: The PR is open and nobody waits

- **WHEN** `flow-done --no-wait` finds the PR open
- **THEN** the closing text SHALL say that the PR is not merged yet and that
  `flow-done` has to run again after the merge, not that the change is done

#### Scenario: The background process waits

- **WHEN** `flow-done` finds the PR open and starts the background process
- **THEN** the closing text SHALL say that the PR is not merged yet and how long
  the background process waits to close the epic, not that the change is done

### Requirement: flow-start does not wait for a Rex that does not answer

`flow-start` SHALL give each question to Rex at most ten seconds. When the new
session would run in Rex and Rex gives no answer, `flow-start` SHALL exit 1 before
it creates a worktree or a lock, and say that Rex does not answer. A start in Orca
SHALL go on. The command that opens the Rex session itself has no deadline.

#### Scenario: Rex hangs and the session starts in Orca

- **WHEN** an agent in Orca with fewer sessions than the limit runs
  `flow-start --new-session` and Rex hangs
- **THEN** the session SHALL be started

#### Scenario: Rex hangs and the session would start in Rex

- **WHEN** `flow-start --new-session` runs outside Orca and Rex hangs or fails
- **THEN** it SHALL exit 1, say that Rex does not answer and create no worktree

### Requirement: The worktree of a merged change goes without a further command

Once a change is merged and `flow-done` has recorded that, its worktree SHALL be
removed after the session named in the record has ended and no other session is open
in it, without another `flow-start`: within minutes while the process below runs, else
when the next session ends. This holds while Orca and Rex answer, as they do in the
scenarios below.
After a merge `flow-done` SHALL leave a process behind that looks every minute, for
up to 180 minutes, and the background process that waited for the merge SHALL do the
same. `flow-start` SHALL clean up after it started a session or took the change. The
SessionEnd hook in an Orca chat SHALL clean up for up to five minutes, except with
`reason: clear`. A clean-up that fails or hangs SHALL NOT change the output, the exit
code or the duration of these commands.

#### Scenario: A new session in Orca

- **WHEN** `flow-start --new-session` starts a session in Orca and a merged record
  names a session that is gone, with no other session open in its worktree
- **THEN** that record's worktree and the record SHALL be removed

#### Scenario: A new session in Rex

- **WHEN** `flow-start --new-session` starts a session in Rex and a merged record
  names a session that is gone, with no other session open in its worktree
- **THEN** that record's worktree and the record SHALL be removed

#### Scenario: The worker's session is closed after the merge

- **WHEN** `flow-done` finds the PR merged while its session is open, and the
  session is closed later, with no other session open in the worktree
- **THEN** the worktree SHALL stay while the session is open and be removed after
  it, without another `flow-start`

#### Scenario: The merge comes in the background

- **WHEN** the background process of `flow-done` finds the PR merged
- **THEN** the worktree SHALL be removed once the session is gone and no other is open in it

#### Scenario: Another chat's process ends

- **WHEN** SessionEnd arrives in an Orca chat and a merged record names another
  session that is gone, with no other session open in its worktree
- **THEN** that record's worktree SHALL be removed and no lock released

#### Scenario: A chat is cleared

- **WHEN** SessionEnd arrives in an Orca chat with `reason: clear`
- **THEN** nothing SHALL be removed

#### Scenario: The session outlives the process

- **WHEN** the 180 minutes are over and the session is still open
- **THEN** the process SHALL end, and the worktree and the record SHALL stay

#### Scenario: The clean-up fails

- **WHEN** `flow-cleanup` fails or hangs
- **THEN** `flow-start` and `flow-done` SHALL end as they do without it

### Requirement: An unattended clean-up keeps what may be in use

`flow-cleanup --gone`, and `--wait` which implies it, SHALL remove only what belongs
to a merged record that names a session which is gone; the caller's own record is no
exception. In every mode `flow-cleanup` SHALL keep the worktree, the database and the
record when the worktree has uncommitted work, when another branch or none is checked
out in it, when its state cannot be read, when a commit is not on the remote branch, or
when a lock names the worktree or cannot be read. Without a
remote branch only the commit that `flow-done` recorded as pushed SHALL count as
pushed. When the worktree cannot be removed or the database not dropped, the record
SHALL stay. A database that a lock or another record names SHALL NOT be dropped.
The removal SHALL be over when `flow-cleanup` goes on. Before it stops
containers, removes or drops anything, `flow-cleanup` SHALL check under the
repository's mutex that the record has not changed since it was read and nothing keeps
the worktree, and mark the record as being removed. A mark SHALL count for ten minutes,
and for up to a day while the process that set it runs. A script that lost the mutex
SHALL NOT write what it protects.

#### Scenario: The caller's own open session

- **WHEN** `flow-cleanup --gone` runs in a session whose own record is merged, from
  another directory
- **THEN** its worktree SHALL stay

#### Scenario: A record without a session

- **WHEN** `flow-cleanup --gone` finds a merged record that names no session
- **THEN** its worktree SHALL stay

#### Scenario: Orca gives no answer

- **WHEN** Orca does not answer, or not in full, and the record names an Orca session
- **THEN** the worktree SHALL stay

#### Scenario: A change is taken up while its worktree is removed

- **WHEN** `flow-start` takes up a change whose record is marked as being removed, or
  finds under its mutex that the worktree is gone
- **THEN** it SHALL exit 1 without a lock and say that it can be run again

#### Scenario: A change is taken up while the terminals are asked

- **WHEN** a lock names the worktree, or the record is replaced, after `flow-cleanup`
  read the records
- **THEN** the worktree, its containers and its database SHALL stay

#### Scenario: The remote branch is gone

- **WHEN** the remote branch no longer exists and the worktree has a commit after
  the one `flow-done` recorded
- **THEN** the worktree SHALL stay

#### Scenario: The change was taken up again

- **WHEN** a lock names the worktree of a merged record
- **THEN** the worktree SHALL stay

#### Scenario: The removal fails

- **WHEN** `wt` does not remove the worktree, or the database cannot be dropped
- **THEN** the record SHALL stay and the next clean-up SHALL try again

#### Scenario: Another branch is checked out

- **WHEN** the worktree of a merged record has another branch checked out, and the
  record's branch is checked out elsewhere
- **THEN** both worktrees SHALL stay

#### Scenario: Two changes have the same database

- **WHEN** a lock of another change names the database of a merged record
- **THEN** the worktree SHALL be removed and the database SHALL stay

#### Scenario: A clean-up was held up

- **WHEN** a mark is older than ten minutes and the process that set it still runs
- **THEN** `flow-start` and other clean-ups SHALL leave the change to it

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

### Requirement: A clean-up keeps a worktree with an open session

In every mode `flow-cleanup` SHALL keep the worktree, its containers, the database and
the record while a chat or connected terminal of Orca or a pane of Rex has its directory
in that worktree, whether or not a lock or record names it. It SHALL find that out
before it stops, removes or drops anything, and again before each removal that follows
another one. The session that the record names SHALL be judged by the other requirements
alone, and with `--session-end` the calling session SHALL NOT count; every other session
SHALL. When Orca or Rex is missing, fails, takes longer than ten seconds, answers only in
part or names a session whose directory cannot be told, `flow-cleanup` SHALL remove
nothing and say which one it was. A directory SHALL be compared with symbolic links
resolved, and a workspace that Orca names without a path SHALL be looked up in its list of
workspaces. `rex` SHALL also be
found inside the installed app when it is not on PATH.

#### Scenario: A session opened without flow-start

- **WHEN** the session of a merged record is gone and another Orca chat, Orca terminal
  or Rex pane is open in its worktree or a directory below it
- **THEN** the worktree, its containers, its database and the record SHALL stay

#### Scenario: That session ends

- **WHEN** `flow-cleanup --wait` runs and the last session in the worktree ends
- **THEN** the worktree and the record SHALL be removed

#### Scenario: A session elsewhere

- **WHEN** sessions are open only in other directories, one of which begins with the
  worktree's path
- **THEN** the worktree SHALL be removed

#### Scenario: A shell in the worktree runs a program elsewhere

- **WHEN** the shell of a Rex pane is in the worktree and its foreground program is not
- **THEN** the worktree SHALL stay

#### Scenario: One of the two does not answer

- **WHEN** the record names a session of one app that is gone, and the other app does not
  answer, or names a session without saying where it is
- **THEN** the worktree SHALL stay

#### Scenario: The same directory by another path

- **WHEN** Orca names the worktree by a path with a symbolic link in it, or the session's
  workspace is a folder that Orca lists with the worktree's path
- **THEN** the worktree SHALL stay

#### Scenario: The recorded session and another one

- **WHEN** the caller is the session of the record, has left the worktree, and another
  session is open in it
- **THEN** the worktree SHALL stay

#### Scenario: rex is only in the app

- **WHEN** `rex` is not on PATH and the installed app has it
- **THEN** `flow-cleanup` SHALL ask that one

#### Scenario: The last session ends in Rex

- **WHEN** `flow-cleanup --session-end` runs in a Rex pane in the worktree, and the
  session of the record is gone
- **THEN** the worktree SHALL be removed

#### Scenario: Another session remains when one ends in Rex

- **WHEN** `flow-cleanup --session-end` runs in a Rex pane in the worktree and another
  session is open there
- **THEN** the worktree SHALL stay

### Requirement: The epic decides about merging

The task that `flow-start --new-session` gives a session SHALL tell it to set the PR of the
archived change to auto-merge and then to run `flow-done`. It SHALL also say that the epic
wins when it says not to merge or to report first: the session then leaves the PR open,
sets no auto-merge, runs `flow-done` all the same and reports the open PR. The text SHALL
be the same for every host, in Orca, in Rex and in the command printed without Rex. The
`flow-beads` skill and the header of `flow-done` SHALL NOT ask for auto-merge without
this exception.

#### Scenario: A session is started

- **WHEN** `flow-start --new-session <change>` starts a session or prints its command
- **THEN** its task SHALL name auto-merge as the normal end
- **AND** SHALL say that the epic wins when it says not to merge, and also when it says to
  report first, and that the PR then stays open and is reported

#### Scenario: The epic says not to merge

- **WHEN** the session has archived its change, its PR is open without auto-merge and it
  runs `flow-done`
- **THEN** `flow-done` SHALL release the lock, leave the epic open and wait for the merge,
  as it does for any open PR

### Requirement: flow-done asks for the PR in the repository of origin

Every question of `flow-done` to GitHub SHALL name the repository of the remote
`origin`, also the ones of its background process. It SHALL NOT leave the choice to
`gh`. When `origin` has no URL, `flow-done` SHALL treat that as a GitHub that
could not be asked.

#### Scenario: A second remote is the base of gh

- **WHEN** the checkout has a remote `upstream` with `gh-resolved = base` and the PR
  of the branch is in the repository of `origin`
- **THEN** `flow-done` SHALL find that PR

#### Scenario: The other repository has a PR from a branch of the same name

- **WHEN** the repository of `upstream` has a merged PR from a branch of the same
  name and the PR in the repository of `origin` is open
- **THEN** `flow-done` SHALL treat the change as not merged and leave the epic open

#### Scenario: Only the other repository has such a PR

- **WHEN** the repository of `origin` has no PR for the branch and that of `upstream`
  has one
- **THEN** `flow-done` SHALL say that there is no PR, keep the lock and exit 1

#### Scenario: The background process asks

- **WHEN** the background process looks for the merge in such a checkout
- **THEN** it SHALL ask for the PR in the repository of `origin`

#### Scenario: origin has no URL

- **WHEN** the remote `origin` has no URL and `flow-done` gets as far as asking
  GitHub
- **THEN** the lock SHALL be unchanged and the exit code SHALL be 1

