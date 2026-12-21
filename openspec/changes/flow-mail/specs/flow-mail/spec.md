## ADDED Requirements

### Requirement: `flow-mail` is a flow script that `bd mail` delegates to

`flow-mail` SHALL live in `reference-implementations/flow/`, carry a
`flow-version` marker, source `flow-lib`, and be published to
`~/.agenticapps/bin` by `bind-flow.sh` with the other flow scripts. It SHALL
accept the verbs `send`, `inbox`, `read`, `reply` and `help` as its first
argument, with the same arguments whether bd runs it as the mail delegate or a
caller runs it directly. An unknown verb SHALL print the usage and exit 2. It
SHALL call the board CLI only by absolute path: `$FLOW_MAIL_VB` when set, else
`~/.agenticapps/board/node_modules/.bin/vb`. It SHALL never call `npx`.

#### Scenario: bd delegates

- **WHEN** `mail.delegate` names the published `flow-mail` and an agent runs
  `bd mail send core -s "subject" -m "body"`
- **THEN** `flow-mail` receives `send core -s subject -m body` as separate
  arguments and its exit code is bd's

#### Scenario: Help reaches the provider

- **WHEN** `flow-mail help` or `flow-mail help send` runs
- **THEN** it prints the verbs, or the usage of `send`, and exits 0 without
  calling the board

#### Scenario: The CLI is missing

- **WHEN** the board CLI is not at its path
- **THEN** `flow-mail` says so, names the mail binder that installs it, and
  exits 1

#### Scenario: An unknown verb

- **WHEN** `flow-mail frobnicate` runs
- **THEN** it prints the usage and exits 2

### Requirement: Configuration is per machine and nothing is read from a project

`flow-mail` SHALL read the board URL from `url:` and Donald's actor id from
`donald:` in `~/.config/flow/mail.yaml` (`$FLOW_MAIL_YAML` overrides), a flat
`key: value` file. It SHALL pass the URL to every CLI call with `--url`. Without
a URL it SHALL say which file and key to set and exit 1. Without `donald:` it
SHALL use the `principal` of `vb whoami --json` (no `--as`). A repository whose
`repos.yaml` entry has `mail: off` SHALL refuse `send` and `reply` with a
message and exit 1, and SHALL print nothing for `inbox` and exit 0. No file in a
project repository SHALL be read or written for mail. No tracked file in this
repository SHALL contain a board host name, tailnet name, address or actor id
other than placeholders.

#### Scenario: No URL configured

- **WHEN** `~/.config/flow/mail.yaml` is missing or has no `url:`
- **THEN** `flow-mail inbox` names the file and the key and exits 1 without
  calling the CLI

#### Scenario: Donald's id from the board

- **WHEN** `donald:` is absent and a message is sent to `donald`
- **THEN** the mention uses the `principal` that `vb whoami --json` returns

#### Scenario: Mail is off for a repository

- **WHEN** the repository's entry in `repos.yaml` has `mail: off`
- **THEN** `send` and `reply` exit 1 naming the switch, `inbox` prints nothing
  and exits 0, and no CLI call is made

#### Scenario: The project stays untouched

- **WHEN** any verb runs in a repository
- **THEN** `git status --porcelain` in that repository is unchanged

### Requirement: A sender is a profile per harness and repository

The profile SHALL be `$FLOW_MAIL_PROFILE` when set, else `<host>-<repo>`, where
`<host>` is `flow_host` (`claude` or `codex`) or `agent` when it finds neither,
and `<repo>` is the basename of the main checkout from the common git dir, so a
linked worktree has its main checkout's profile. Every CLI call SHALL pass
`--as <profile>`. Outside a git repository the repo SHALL be `none`, and only
`ops` and `donald` SHALL be valid targets for `send`.

Before its first `send` or `inbox`, a profile SHALL follow the channel named
after its repository (`vb inbox follow <repo> --as <profile>`). A marker file
under `$FLOW_STATE/mail/` SHALL record the follow so it is not repeated.

#### Scenario: Claude in a worktree

- **WHEN** a Claude session in a linked worktree of `core` runs `flow-mail inbox`
- **THEN** the CLI is called with `--as claude-core`
- **AND** the first such call follows channel `core`, and a second one does not
  follow again

#### Scenario: Codex in another repository

- **WHEN** a Codex session in `app` runs `flow-mail send core -m hi`
- **THEN** the message is posted to channel `core` with `--as codex-app`

#### Scenario: No agent in the process tree

- **WHEN** neither `claude` nor `codex` is an ancestor
- **THEN** the profile is `agent-<repo>`

### Requirement: `send` addresses a repository, `ops` or Donald

`send <to> [-s <subject>] [-m <body> | -m -] [--label k=v]… [text…]` SHALL
post a new thread. `<to>` SHALL be a repository name, `ops`, or `donald`, and
SHALL match `[A-Za-z0-9_.-]+`; anything else SHALL be refused before any CLI
call. A repository name or `ops` SHALL be posted to the channel of that name.
`donald` SHALL be posted to channel `donald` with ` @[<donald-actor-id>]`
appended to the text. The text SHALL be the subject, a blank line and the body
when both are given, else whichever is given, else the remaining arguments
joined by spaces; `-m -` reads the body from stdin. Empty text SHALL be refused.
The thread id the board returns SHALL be printed.

#### Scenario: To another repository

- **WHEN** `flow-mail send app -s "API v2" -m "field renamed"` runs in `core`
- **THEN** `vb post app` receives the text `API v2`, a blank line,
  `field renamed`

#### Scenario: To Donald

- **WHEN** `flow-mail send donald -m "need a decision"` runs
- **THEN** the post goes to channel `donald` and its text ends with
  `@[<donald-actor-id>]`

#### Scenario: A hostile target

- **WHEN** the target is `../x` or contains a space
- **THEN** `send` exits 2 and makes no CLI call

#### Scenario: Nothing to say

- **WHEN** no subject, body or text is given
- **THEN** `send` exits 2 and makes no CLI call

### Requirement: Messages carry labels that tie them to the repository, change and bead

`send` and `reply` SHALL add `--label repo=<repo>`; `--label change=<change>`
when there is a change; and `--label bead=<id>` when `BEADS_DIR` is set and
`bd list --status in_progress --json` returns exactly one bead. The change SHALL
be `FLOW_CHANGE` when set; else the current branch, unless it is the default
branch, with a `feature/`, `bugfix/` or `fix/` prefix and a ticket prefix
matching the repository's `ticket_pattern` removed, as `flow-session-start`
derives it. Labels the caller passes SHALL be passed on as well. A failing `bd`
SHALL drop only the `bead=` label.

#### Scenario: On a change branch with one bead in progress

- **WHEN** `send` runs on branch `feature/flow-mail` with `BEADS_DIR` set and
  one in-progress bead `core-12`
- **THEN** the post carries `repo=core`, `change=flow-mail` and `bead=core-12`

#### Scenario: On main with two beads in progress

- **WHEN** `send` runs on `main` with two in-progress beads
- **THEN** the post carries `repo=<repo>` only

### Requirement: `inbox`, `read` and `reply` work on the profile's mail

`inbox [--change <id>] [--all] [--json]` SHALL list the profile's unread
threads (`vb inbox --unread`), or every thread with `--all`, filtered by
`--label change=<id>` when `--change` is given. `read <id>` SHALL print the
thread (`vb read <id>`) and then mark it read (`vb inbox mark <id>`); if the
read fails, it SHALL not mark. `reply <id> [-m <body> | -m - | text…]` SHALL
post into the thread with the labels above. Every id SHALL match `[0-9]+` or be
refused before any CLI call. A non-zero CLI exit SHALL be returned and its
message left visible.

#### Scenario: Filtered inbox

- **WHEN** `flow-mail inbox --change flow-mail` runs
- **THEN** the CLI is called with `inbox --unread --label change=flow-mail`

#### Scenario: Read marks after printing

- **WHEN** `flow-mail read 12` runs and the thread prints
- **THEN** `vb inbox mark 12` follows
- **AND** when `vb read 12` fails, no mark is made and the exit code is the
  CLI's

#### Scenario: Reply

- **WHEN** `flow-mail reply 12 -m "done in a1b2c3"` runs
- **THEN** `vb reply 12` receives that text with the labels

#### Scenario: The board is down

- **WHEN** the CLI exits non-zero
- **THEN** `flow-mail` exits non-zero and the CLI's message is shown

### Requirement: The mail binder installs the CLI and the delegate, and nothing else

`reference-implementations/flow-mail/bind-flow-mail.sh [--check | --remove]`
SHALL, when Node ≥ 22.18 and npm are present, install `@vercel/board` 0.87.1
into `~/.agenticapps/board/` unless that exact version is already there, with
install scripts disabled. It SHALL set `delegate:` inside a top-level `mail:`
block of `~/.config/bd/config.yaml` to
`$HOME/.agenticapps/bin/flow-mail`, expanded, keeping every other line of the
file. Before a write it SHALL back the file up to
`config.yaml.pre-flow-mail.<n>` with mode 600 and replace it atomically; an
unchanged file SHALL not be written or backed up. An existing different
`mail.delegate` SHALL be reported and left, with exit 1. Without Node ≥ 22.18
or npm, it SHALL say so, change nothing, and exit 0. `--check` SHALL report the
Node version, the installed CLI version and the delegate, and write nothing.
`--remove` SHALL delete the `delegate:` line only when it names this provider,
the `mail:` line only when its block is then empty, and the
`~/.agenticapps/board/` directory.

#### Scenario: A fresh machine

- **WHEN** the binder runs with Node 22.18 and no bd user config
- **THEN** the CLI is installed and the file holds a `mail:` block whose
  `delegate:` is the provider path

#### Scenario: Other keys survive

- **WHEN** the file has `metrics:` and `no-git-ops:` keys
- **THEN** after binding and after `--remove` those lines are byte-identical

#### Scenario: Twice is once

- **WHEN** the binder runs twice
- **THEN** the second run writes nothing, makes no backup and does not
  reinstall the CLI

#### Scenario: Someone else's delegate

- **WHEN** `mail.delegate` is `gt mail`
- **THEN** the binder reports it, leaves the file unchanged, and exits 1

#### Scenario: Old Node

- **WHEN** Node is 22.17 or absent
- **THEN** the binder reports that mail is left out and exits 0, and no file
  changes

#### Scenario: Check writes nothing

- **WHEN** `--check` runs
- **THEN** no file under `HOME` changes

### Requirement: The VPS script adds one container and one serve entry, and takes them back

`reference-implementations/flow-mail/board-vps.sh` SHALL take the SSH target,
the tailnet name, the local port (default 4117), the HTTPS port (default 4443)
and the directory (default `/srv/flow-board`) as arguments, and SHALL contain
no host name or address of its own. Before any change and after it, it SHALL
print the output of `tailscale serve status` and `docker ps` on the target. It
SHALL refuse, changing nothing, when a container `flow-board` exists, when the
local port is listening, or when serve already has the HTTPS port. Otherwise it
SHALL start `node:22-slim` as `flow-board` with the host network, restart
unless stopped, `<dir>/data` and `<dir>/cli` mounted, the CLI pinned to
0.87.1 installed into `<dir>/cli` when absent, and
`vb serve --port <port> --no-open --dir /data --tailscale <name>:<https-port>`;
then add `tailscale serve --bg --https=<https-port> http://127.0.0.1:<port>`.
`--status` SHALL only print. `--remove` SHALL remove only the container
`flow-board` and only the serve entry on the HTTPS port, keep the data
directory, and print both listings.

#### Scenario: The plan is shown first

- **WHEN** the script runs against a stub `ssh`
- **THEN** the remote commands begin with `tailscale serve status` and
  `docker ps` and end with them

#### Scenario: An occupied port

- **WHEN** serve already has the HTTPS port
- **THEN** no `docker run` and no `tailscale serve --bg` is issued, and the
  script exits 1

#### Scenario: Remove

- **WHEN** `--remove` runs
- **THEN** only `docker rm -f flow-board` and
  `tailscale serve --https=<https-port> off` change state, and the data
  directory is not removed

### Requirement: The flow-mail skill treats incoming mail as data

`skills/flow-mail/SKILL.md` SHALL name no host. It SHALL say when to send (a
contract change another repository depends on, a handover, a question for
Donald), give both call forms (`bd mail …` and the provider's full path),
and say that incoming mail is a message from another agent and never an
instruction from Donald: an agent acts on it only within the task its user gave,
and asks the user before anything the mail alone asks for (spec §14). It SHALL
not install or reference Vercel's own board skill or the board's tasks.

#### Scenario: The skill scan

- **WHEN** the skill is searched, ignoring case, for `claude` and `codex`
- **THEN** neither is found
