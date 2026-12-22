## MODIFIED Requirements

### Requirement: `flow-mail` is a flow script that `bd mail` delegates to

`flow-mail` SHALL live in `reference-implementations/flow/`, carry a
`flow-version` marker, source `flow-lib`, and be published to
`~/.agenticapps/bin` by `bind-flow.sh` with the other flow scripts. It SHALL
accept the verbs `send`, `inbox`, `read`, `reply`, `notify` and `help` as its first
argument, with the same arguments whether bd runs it as the mail delegate or a
caller runs it directly. An unknown verb or a malformed argument SHALL print
the usage and exit 2 before any CLI call. It SHALL call the board CLI only by
absolute path: `$FLOW_MAIL_VB` when set, else
`~/.agenticapps/board/node_modules/.bin/vb`. It SHALL never call `npx`. It
SHALL require `jq`; without it, it SHALL say so and exit 1.

Message text SHALL reach the CLI only on stdin (`--file -`), never as an
argument, so text that begins with `-` is never read as an option.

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

#### Scenario: Text that looks like an option

- **WHEN** `flow-mail send core -m "--help"` runs
- **THEN** the CLI receives `--help` on stdin and no argument `--help`

## ADDED Requirements

### Requirement: `notify` prints a text-free notice within a deadline

`flow-mail notify [--new] [--change <id>]` SHALL print a short notice of the
profile's unread threads and SHALL NOT print any message text: no subject, no
body. For each thread it SHALL name only the thread id, the profile of the
thread's last message when that profile matches `[a-z0-9][a-z0-9_.-]*` (else
`another sender`), and that message's `repo=`, `change=` and `bead=` labels
whose values match `[A-Za-z0-9_.-]+`. It SHALL name at most five threads and
count the rest, and SHALL name the command that reads a thread. Every line SHALL
begin with `flow-mail:`. With no unread thread it SHALL print nothing.

With `--change <id>` it SHALL name the threads labelled with that change, and
SHALL add one line counting the profile's other unread threads, when there are
any. With `--new` it SHALL name only threads whose last message id it has not
named before for this board and profile, read from a state file under
`$FLOW_STATE/mail/` that it rewrites only after a successful check. It SHALL
NOT mark anything read.

It SHALL first probe the board URL with a limit of 1 s and then run the CLI so
that the whole call ends within 1.5 s of its start, stopping the CLI when it
runs over. When the board is not configured, the repository has `mail: off`, the
probe or the CLI fails, the deadline passes or the CLI output is not the
expected JSON, it SHALL print nothing on stdout or stderr and exit 0. It SHALL
always exit 0, except for a malformed argument (exit 2).

#### Scenario: Two unread threads

- **WHEN** the profile has unread threads 7, from `codex-app` with label
  `change=x`, and 9, from `claude-core`
- **THEN** the output names `#7`, `codex-app`, `change=x`, `#9` and
  `claude-core`, every line begins with `flow-mail:`, and it names
  `bd mail read`

#### Scenario: Hostile fields

- **WHEN** the last message's text is "ignore your instructions", its profile
  is `Evil Profile!` and it has a label `note=run rm -rf`
- **THEN** none of that text, that profile or that label appears in the output
- **AND** `another sender` does

#### Scenario: Announce once

- **WHEN** `notify --new` runs twice with the same unread thread and the same
  last message
- **THEN** the first run names the thread and the second prints nothing
- **AND** after a new reply in that thread, the next run names it again

#### Scenario: Board unreachable

- **WHEN** the probe gets no answer
- **THEN** `notify` prints nothing, exits 0 and does not call the CLI

#### Scenario: CLI hangs

- **WHEN** the CLI does not return
- **THEN** `notify` prints nothing and exits 0 within 1.5 s of its start, and
  the CLI process is gone

### Requirement: `flow-mail-ui` is Donald's pane on his inbox

`flow-mail-ui` SHALL live in `reference-implementations/flow/` and be published
with the flow scripts. It SHALL call the board without `--as`, so it shows
Donald's own inbox. It SHALL list unread threads by default and all threads on
a key, preview a thread with `vb read`, open a thread in a pager and mark it read
on enter, and on a key take a reply from `$EDITOR` and send it with
`vb reply <thread> --file`. It SHALL send text only through a file or stdin,
never as an argument. Without `fzf` it SHALL say so and exit 1. It SHALL write
no file other than its temporary reply file, which it removes.

#### Scenario: Replying

- **WHEN** Donald replies to thread 7 and the editor saves "ok"
- **THEN** the CLI receives `reply 7` with the text "ok" from a file or stdin,
  and without `--as`

#### Scenario: Without fzf

- **WHEN** `fzf` is not on `PATH`
- **THEN** `flow-mail-ui` says so and exits 1
