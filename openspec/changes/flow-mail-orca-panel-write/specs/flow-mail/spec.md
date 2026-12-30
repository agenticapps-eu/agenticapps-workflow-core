## RENAMED Requirements

- FROM: `### Requirement: An Orca panel shows Donald's mail and only reads`
- TO: `### Requirement: An Orca panel shows Donald's mail and writes for him`

## ADDED Requirements

### Requirement: `flow-mail-ui --json` writes for Donald

`flow-mail-ui --json` SHALL write with these words, each as Donald (without `--as`):

- `reply <id> <key>`: a reply in that thread; prints `{"id": …}`, the new message
- `post <channel> <key>`: a new thread in that channel; prints `{"id": …, "channel": …}`
- `post-to <profile> <key>`: a new thread for one profile; prints the same
- `mark <id>`: reads the inbox thread up to that message, or all of it when it is the
  thread's first; prints `{"id": …}`

The text of `reply`, `post` and `post-to` SHALL come from stdin and SHALL reach the CLI
only through a temporary file with mode 600 (`--file`), which is removed on every exit.
It SHALL be sent as it was given. Empty text, only whitespace, and more than 65,536
bytes SHALL exit 2 before any request. Ids and channels follow the rules above. A key
SHALL match `^[A-Za-z0-9][A-Za-z0-9-]{7,63}$` and a profile
`^[a-z0-9][a-z0-9_.-]{0,63}$`; anything else SHALL exit 2 before any request. The key
SHALL be passed on as `--idempotency-key`, so that the same call twice posts once.

`post-to` SHALL look the profile's actor id up on the board and SHALL send nothing
unless exactly one agent has that name. It SHALL post to channel `donald`, with the
mention `@[<actor id>] ` in front of the text. This names the profile, it does not hide
the message: whoever reads or follows `donald` sees it too.

Probe, deadline and failures follow "`flow-mail-ui` answers in JSON for a program",
with one difference: when a sending CLI call has not finished within the deadline, or
ends without an error but its answer names no message, it SHALL exit 4 and say that the
message may have been sent. The deadline covers the look-up and the write together.

#### Scenario: A reply

- **WHEN** `flow-mail-ui --json reply 7 <key>` gets "--as x; $(touch y)" and a second
  line on stdin
- **THEN** the CLI is called with `reply 7`, `--file`, the key and no `--as`, and the
  file holds exactly that text
- **AND** the file had mode 600 and is gone, and stdout names the new message

#### Scenario: To a channel

- **WHEN** `flow-mail-ui --json post core <key>` gets "hello"
- **THEN** the CLI posts "hello" to `core`

#### Scenario: To a profile

- **WHEN** `flow-mail-ui --json post-to codex-app <key>` gets "hello"
- **THEN** the CLI posts to `donald` a text that begins with the mention of that
  agent's actor id and ends with "hello"
- **AND** when no agent or two agents have that name, it exits 1 and posts nothing

#### Scenario: Marking

- **WHEN** `flow-mail-ui --json mark 9` runs
- **THEN** the CLI is called with `inbox mark 9` and nothing else

#### Scenario: Nothing to send

- **WHEN** the text is empty, only whitespace or larger than 65,536 bytes, or the id,
  channel, profile or key is hostile
- **THEN** it exits 2 and neither the board nor the CLI is called

#### Scenario: No answer to a send

- **WHEN** the board answers the probe and the CLI hangs while sending
- **THEN** it exits 4 with a message that the text may have been sent
- **AND** the same when the CLI exits 0 and prints something unreadable
- **AND** when the probe already fails, it exits 3 and starts no CLI

## MODIFIED Requirements

### Requirement: `flow-mail-ui` answers in JSON for a program

`flow-mail-ui --json <what>` SHALL print exactly one JSON object on stdout and
exit 0, where `<what>` is one of:

- `inbox [--all]`: `threads` and `more`; unread threads, or every thread
- `channels`: `channels`, each with `name` and `threads` (a count), and `more`
- `channel <name>`: `channel`, `threads` and `more`
- `thread <id>`: `thread`, `channel`, `messages` and `left_out` (a count)
- `profiles`: `profiles`, each with `name`, and `more`
- `reply`, `post`, `post-to` and `mark`: see "`flow-mail-ui --json` writes for Donald"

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

It SHALL call the board without `--as`, and no word but `mark` SHALL ask it to mark
anything as read. (The board itself reads a thread up to one's own reply.) `profiles` SHALL hold the names of the board's agent actors that match
`^[a-z0-9][a-z0-9_.-]{0,63}$` and end their actor id after a `+`, each name once, at
most 200. A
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

#### Scenario: Profiles

- **WHEN** the board lists the agents `codex-app` and `claude-core`, a person and an
  agent with a space in its name, and `flow-mail-ui --json profiles` runs
- **THEN** `profiles` holds `codex-app` and `claude-core` only, without an address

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

### Requirement: An Orca panel shows Donald's mail and writes for him

`reference-implementations/flow-mail/orca-panel/` SHALL be an Orca plugin with one
components panel and a worker. The worker SHALL start no program but
`flow-mail-ui --json` (from `$FLOW_BIN`, else `~/.agenticapps/bin`), with an
argument list and no shell. It SHALL give up on the script after 12 s, and two
reading requests with the same arguments SHALL share one running script. Text to send
SHALL go to the script's stdin. The manifest SHALL ask for `workspace:read` and no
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

A thread SHALL have a reply field with a Send button. A thread opened from the inbox
SHALL have a "Mark as read" button, which marks up to the newest message shown. The
board reads the whole thread when that is its first message, so a reply that arrived
since is marked too; the panel SHALL load the thread again after marking, so that it is
seen. "New
message" SHALL offer the board's channels and profiles as targets, and no other; in a
channel, that channel is chosen, unless a draft with text is waiting: it keeps its
target. The panel SHALL write only when Donald presses Send
(or its key) or "Mark as read"; opening, refreshing, closing and typing write nothing.

A draft SHALL be stored per thread, and one for the new message, until it is sent or
emptied, also when the panel is closed. Send SHALL be off while the draft is blank, no
listed target is chosen, or another send runs. The key SHALL follow from the stored
draft, so that it is the same when the panel closed or crashed after Send. After a send the draft SHALL be gone, unless it was changed
meanwhile, and the thread SHALL be shown with the new message; when Donald has moved to
another view, that view SHALL stay. When a send fails, for whatever reason, the draft
and its key SHALL stay, and the panel SHALL show why and that sending it unchanged does
not send it twice. Sending the same
text to the same target again SHALL use the same key; changed text or another target
SHALL use a new one.

#### Scenario: Reading mail

- **WHEN** Donald opens the panel, picks a thread and goes back
- **THEN** he sees the unread threads, the thread's messages with sender, time and
  labels, and the list again
- **AND** nothing on the board has changed

#### Scenario: Answering

- **WHEN** he types "ok" in thread 7 and presses Send
- **THEN** one reply "ok" goes to thread 7, the field is empty and the thread is loaded
  again

#### Scenario: Marking as read

- **WHEN** he opens thread 7 from the inbox, whose newest shown message is 9, and
  presses "Mark as read"
- **THEN** the thread is marked up to 9
- **AND** a thread opened from a channel has no such button

#### Scenario: A new message

- **WHEN** he presses "New message", picks a channel or a profile, types and sends
- **THEN** one message goes to that target and its new thread is shown

#### Scenario: A send without an answer

- **WHEN** a send fails and he presses Send again without a change
- **THEN** both requests have the same key
- **AND** when he changes the text first, the second has another key

#### Scenario: Moved on while sending

- **WHEN** he sends a reply in thread 7 and opens thread 8 before the answer
- **THEN** thread 8 stays open with its own draft, and 7's draft is gone
- **AND** when the send fails instead, 7 shows its text and the reason when he returns

#### Scenario: Closed while sending

- **WHEN** the panel closes after Send and before the answer, and he opens the thread
  again and presses Send
- **THEN** the request has the same key as the first

#### Scenario: A reply arrives while he marks

- **WHEN** a thread of one message gets a reply before he presses "Mark as read"
- **THEN** the reply is shown after marking

#### Scenario: Closed while writing

- **WHEN** he types a reply, the panel closes and he opens the thread again
- **THEN** his text is still there and nothing was sent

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
