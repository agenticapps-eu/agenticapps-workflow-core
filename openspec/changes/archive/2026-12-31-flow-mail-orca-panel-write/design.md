# Design: flow-mail-orca-panel-write

## Context

Read on 2026-12-30: Orca 1.4.327, board CLI 0.87.1 and its docs. Stage 1 is
`archive/2026-12-28-flow-mail-orca-panel`; its D3 (one data source), D8 (foreign text)
and D9 (reading does not mark) still hold.

## D1 - Writing goes through `flow-mail-ui` too

A working decision, and nothing speaks against it: address, id rules, deadline and
errors are already there, and the worker keeps starting one program. Rejected: the
board's HTTP API from the worker, for the reasons of stage 1's D3.

## D2 - Text on stdin, then a private file

The worker writes the text to the script's stdin. `by_deadline` gives the CLI
`/dev/null` as stdin, so the script puts the text into a temporary file with mode 600
and passes `--file <tmp>`, as `--reply` does; the file is removed on every exit. Text
is never an argument, so `--as x` in a message is text. Ids, names and keys are
arguments; each has a pattern that no option matches. Rejected: teaching
`by_deadline` to pass stdin on, because every flow script uses it.

## D3 - A key for every send

A send can reach the board while its answer is lost: deadline, network, panel closed.
Donald then presses Send again. The board keeps an idempotency key for good and
answers a second post under it with the first one. So each draft gets
a random id with its first character, and the key is that id plus a hash of target and
text. The same text to the same target is sent again under the same key. Changed text or another target gets a new key, because under
the old one the board would drop the change without a word. The price: if the lost
first send did arrive, the changed text is a second message. The panel says that the
message may have been sent. Orca stores an atom 400 ms after a change or when the
panel closes (read in its runtime), so a key made on Send could be lost in a crash; one
that follows from the draft is not. What stays open is a crash within 400 ms of a
draft's first character: then the text is lost too and Donald writes it anew. An
acknowledged store would need the capability `storage:own`, which this change must not
ask for. Every failed send says that sending it
unchanged does not send it twice; the panel need not know whether the failure was before
or after the board. Rejected: `--after <newest>`, which refuses a reply when
something newer arrived; the thread is loaded after sending and shows it anyway.

## D4 - A profile is addressed by a mention in channel `donald`

The board has no mailbox for a profile; a mention puts a thread into that profile's
inbox, whatever the channel. The message goes to channel `donald`, where agents already
write to him. That is addressing, not privacy: whoever follows `donald` sees it, but
`flow-mail` lets an agent follow only its own repository's channel. The script looks the actor id up with
`vb actors` and needs exactly one agent of that name. The mention stands in front of
the text, because inside a code block that was not closed it would not count.
Rejected: the profile's repository channel. Every agent of the repository follows it
and would get the message too, and the channel would have to be guessed from the name.

Only profiles that have written on the board are known to it. The panel offers only
channels and profiles the board lists, since a post to an unknown channel would create it.

## D5 - Marking marks what was shown

`vb inbox mark <id>` reads a thread up to that message, or all of it for the first one.
The panel passes the newest message it shows, so one that arrived meanwhile stays
unread. In a thread of one message that is not possible; the panel loads the thread
again after marking, so a new reply is at least seen. The button is shown for threads
opened from the inbox: the board refuses to mark a thread that is not in it.

The board itself reads a thread up to one's own reply. That is the board's rule for
every client and follows from Donald's press on Send; the panel adds no marking.

## D6 - Drafts are stored

Orca closes a components panel as soon as another sidebar tab is picked. A draft in
memory would be lost, so drafts are kept in an atom with `persist: 'plugin'`, one per
thread and one for the new message, and removed once sent or emptied. The text lies in
Orca's plugin data in the user's profile until then. One send at a time. Its answer
belongs to its draft, not to the visit: if Donald moved on, the draft is still removed
or its error is there when he comes back.

## D7 - No unread counter

Checked in Orca 1.4.327: a panel's manifest entry is a strict object of `id`, `title`,
`icon`, `entry`, `ui` and `whenHidden`, and neither the panel's nor the worker's API can
change a title or set a badge. Orca has status bar items a worker can update, but that
is another place and the panel is closed while hidden, so the worker would have to poll
the board. Left out and reported.

## Limits

A message has at most 9,500 characters in the panel; the board takes 10,000 and the
mention needs some. The script refuses more than 64 KiB and leaves the exact limit to
the board, whose words the panel shows.

## Risks

- The panel needs `flow-mail-ui` 1.2.0. With 1.1.0 reading works and a send shows
  `bad arguments for --json`; the draft stays.
- A changed plugin has to be approved again in Orca. That is Donald's step.
