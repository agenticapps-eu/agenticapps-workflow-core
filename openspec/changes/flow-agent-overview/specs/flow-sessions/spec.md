## MODIFIED Requirements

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

## ADDED Requirements

### Requirement: When a turn ends, only the panel learns of it

`flow-session-stop --host <claude|codex>` SHALL be the `Stop` hook. It SHALL hand
the payload to `flow-overview hook stop`, SHALL print nothing, SHALL never block
the stop and SHALL always exit 0.

#### Scenario: A turn ends

- **WHEN** the hook runs with any payload, valid or not
- **THEN** it prints nothing and exits 0
