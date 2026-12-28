## ADDED Requirements

### Requirement: `flow-mail-ui` answers in JSON for a program

`flow-mail-ui --json <what>` SHALL print exactly one JSON object on stdout and
exit 0, where `<what>` is one of:

- `inbox [--all]`: `threads` and `more`; unread threads, or every thread
- `channels`: `channels`, each with `name` and `threads` (a count), and `more`
- `channel <name>`: `channel`, `threads` and `more`
- `thread <id>`: `thread`, `channel`, `messages` and `left_out` (a count)

A thread SHALL have `id`, `channel`, `subject`, `from`, `at`, `unread`, `replies`
and `labels`; a count the board does not give SHALL be `null`. `subject` is the first
line of the thread's first message and `labels` are that message's; `from` and `at`
are those of its latest message. A message SHALL have `id`, `from`, `at`, `text`,
`cut`, `deleted` and `labels`; a deleted one has an empty `text`. Ids SHALL be
strings. `labels` SHALL be an object that holds only `repo`, `change` and `bead`,
each only when it matches `[A-Za-z0-9_.-]{1,63}`. `from` SHALL be the author's
profile, else the name in the principal (`tailscale:user:<name>@…`) without its
domain, reduced to `[A-Za-z0-9_.-]`, else `?`. `at` SHALL be an ISO time in UTC,
else `null`. A field of another type than expected SHALL be treated as missing. A
thread whose root is not the one asked for SHALL be a failure. Entries without a valid id or channel name SHALL be
dropped and not counted. `more` is a boolean: the board has further entries, or
the bound below dropped some. `left_out` is the number of valid messages the
bounds dropped. Threads are sorted by their latest message, newest first;
channels keep the board's order. The bound takes the first ones.

It SHALL call the board without `--as` and SHALL NOT mark anything as read. A
thread id SHALL match `^[0-9]{1,12}$`. A channel name SHALL match
`^[A-Za-z0-9_][A-Za-z0-9_./-]{0,99}$`, SHALL have no empty, `.` or `..` path
segment, and SHALL NOT consist of digits only, since the CLI would read that as a
thread. Anything else SHALL exit 2 before any request.

Text SHALL have its control characters except newline and tab removed, and the
Unicode characters that change text direction; a subject is one line. A mention
`@[tailscale:user:<name>@…]` or `@[tailscale:user:<name>]` SHALL become `@<name>`,
and one of a profile (`…+<profile>]`) `@<profile>`. A list SHALL hold at most 50 threads or 200 channels, a
sender at most 64 characters, a subject at most 200, ending in `...` when it was
longer, and a message at most 12,000, with `cut` true when it was longer. A thread
SHALL hold its first message and the newest ones without a gap between them, at
most 50 messages whose texts have at most 200,000 bytes of UTF-8 together, in the
order they were written.

The URL SHALL match `^https?://[^[:space:]]+$`; a bad URL and a missing `jq`,
`curl` or `perl` SHALL exit 1. Before a CLI call it SHALL probe the URL for at most
1 s, without reading `~/.curlrc`; any HTTP answer counts. When the probe fails, or
the CLI has not finished within 8 s, it SHALL exit 3 and leave no process behind.
When the CLI fails otherwise, prints more than 1 MiB, leaves a process that holds its output, or prints something else than
the expected object, it SHALL exit 1. Every failure SHALL print one line of at most
300 characters without control characters on stderr, and nothing on stdout.

#### Scenario: The inbox

- **WHEN** `flow-mail-ui --json inbox` runs and thread 7 from `codex-app` is unread
- **THEN** stdout is one object whose `threads` holds 7 with its sender, channel,
  subject and unread count
- **AND** the CLI was called with `--unread` and without `--as`
- **AND** with `--all` the CLI was called without `--unread`

#### Scenario: Donald's own message

- **WHEN** a message has no profile and the principal `tailscale:user:don@example.com`
- **THEN** its `from` is `don` and the address is not in the output

#### Scenario: Reading a thread leaves it unread

- **WHEN** `flow-mail-ui --json thread 7` runs
- **THEN** `messages` holds the root and its replies in order
- **AND** no `inbox mark` call is made

#### Scenario: Channels and one channel

- **WHEN** `flow-mail-ui --json channels` and `--json channel core` run
- **THEN** the first lists the board's channels, the second the threads of `core`

#### Scenario: Hostile arguments

- **WHEN** the id is `7; touch x`, or the channel is `--help`, `../x`, `a/../b`, `18` or empty
- **THEN** it exits 2 and neither the board nor the CLI is called

#### Scenario: Hostile text

- **WHEN** a message holds escape sequences, a direction override and a label
  value with a space
- **THEN** the output has none of them and the line breaks remain

#### Scenario: A long thread

- **WHEN** a thread has 80 replies, or 20 messages of 12,000 four-byte
  characters, or a message has 20,000 characters
- **THEN** the first and the newest messages within the bounds are printed,
  `left_out` counts the rest, and the long message is cut with `cut` true

#### Scenario: The board does not answer

- **WHEN** the probe fails
- **THEN** it exits 3 within 2 s, prints nothing on stdout and starts no CLI

#### Scenario: The CLI hangs

- **WHEN** the probe succeeds and the CLI never returns
- **THEN** it exits 3 after the deadline and the CLI's processes are gone

#### Scenario: The CLI fails or prints rubbish

- **WHEN** the CLI exits non-zero, prints no JSON object, prints more than 1 MiB, or
  answers with another thread
- **THEN** it exits 1 with a message and an empty stdout

### Requirement: An Orca panel shows Donald's mail and only reads

`reference-implementations/flow-mail/orca-panel/` SHALL be an Orca plugin with one
components panel and a worker. The worker SHALL start no program but
`flow-mail-ui --json` (from `$FLOW_BIN`, else `~/.agenticapps/bin`), with an
argument list and no shell. It SHALL give up on the script after 12 s, and two
requests with the same arguments SHALL share one running script. The manifest SHALL ask for `workspace:read` and no
other capability, and SHALL list no events and no hooks. `install.sh` SHALL NOT
install or load the plugin.

The panel SHALL show the inbox (unread, or all), the channels with their threads,
and one thread with its messages and their `repo`, `change` and `bead` labels.
When a workspace is active and a channel has its project's name, that channel
SHALL be first and marked; when the workspace or its project is not known, the
board's order stays. Whatever was cut or left out SHALL be said, and a deleted
message SHALL be shown as deleted.

The panel SHALL load when it is opened, every 30 s while it is visible, when it
becomes visible again, and on a button; never while it is hidden. It SHALL NOT
start a second request for a visit to a view while one is running. Each visit to a
view counts on its own: an answer or an error that belongs to an earlier visit, also
to the same view, SHALL be dropped. A failed refresh SHALL keep what is shown and add a
message: that the board does not answer for exit code 3, else the script's own
message.

Text from the board SHALL be drawn as plain text: no Markdown, no HTML, no links.
Line breaks and indentation of a message SHALL be kept, a tab as four columns.
A single text SHALL have at most 4,000 characters; a longer message is drawn in
pieces, never split inside a character. The largest thread the script can print
SHALL stay within Orca's drawing limits. When the panel closes, its timer SHALL end.

#### Scenario: Reading mail

- **WHEN** Donald opens the panel, picks a thread and goes back
- **THEN** he sees the unread threads, the thread's messages with sender, time and
  labels, and the list again
- **AND** nothing on the board has changed

#### Scenario: All threads, and a channel's threads

- **WHEN** he switches the inbox to all, or picks a channel and then a thread in it
- **THEN** he sees every thread of the inbox, or that thread, and going back leads
  to the list he came from

#### Scenario: The largest thread

- **WHEN** a thread has 50 messages with 200,000 bytes of text, some cut and
  some left out
- **THEN** the panel draws it and says what is missing

#### Scenario: The repository's channel

- **WHEN** the active workspace belongs to project `app` and that channel exists
- **THEN** `app` is first in the channel list and marked
- **AND** when Orca cannot name the workspace, the channels are shown in the board's
  order

#### Scenario: The board goes away

- **WHEN** a refresh ends with exit code 3
- **THEN** the panel says that the board does not answer and still shows the
  threads it had

#### Scenario: Hidden

- **WHEN** the panel is hidden for 60 s
- **THEN** no request is made, and one is made when it is shown again

#### Scenario: A late answer

- **WHEN** Donald opens thread 7, goes back and opens thread 8 before 7 has arrived
- **THEN** thread 8 is shown
- **AND** when he opens thread 7 again instead, the abandoned request's answer or
  error is dropped and the new request's is shown

#### Scenario: Markup in a message

- **WHEN** a message holds `<img src=x>` and `[click](https://example.com)`
- **THEN** the panel shows those characters as they are

#### Scenario: Several lines

- **WHEN** a message has a blank line and an indented line
- **THEN** the panel shows both

#### Scenario: An older script

- **WHEN** the installed `flow-mail-ui` does not know `--json`
- **THEN** the panel shows its message instead of an empty list
