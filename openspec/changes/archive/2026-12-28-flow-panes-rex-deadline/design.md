# Design: flow-panes-rex-deadline

## D1. The list is searched in bash

`is_live` in `flow-lib` compares strings in the shell: no writer that could be
killed and nothing that can fail. A here-string for `grep` was the first idea, but
bash writes a long one to a temporary file, and on a full disk a live session would
count as gone again. Dropping `-q` (grep reads to the end) also works, but the next
edit would put it back. Dropping `pipefail` would hide real failures. Only the four
places that search the list of live blocks change: the other `| grep -q` in these
scripts check one short value written in one piece.

The test makes the case certain instead of likely: the searched block comes first
and 400 KB follow, more than a pipe (64 KB) and one read of grep (96 KB at most)
hold together. The writer is still writing when grep leaves, so the old code
always fails. The tests assert the result, not a time.

## D2. One reader for Rex panes

`flow-lib` gets `rex_panes`, "<session> <block> <label>" per pane under one
deadline for all calls together, and fails when any answer is missing.
`rex_blocks` and `flow-panes` both read it. `flow-panes` no longer asks Rex twice,
once for the live blocks and once for the labels.

Without an answer `flow-panes` prints a line for each lock that names a Rex block,
as `live_blocks` does, also when `rex` is not on PATH. A lock of a pane that is
gone counts until Rex answers again: too many is the safe side.

When Rex answers, a live pane whose `rex block rename` failed is listed from its
lock, so the deadline on renaming does not make the limit count too few.

## D3. flow-start and a hanging Rex

`flow-start` asks for the panes once for the first look and the limit, and again
under the mutex. With a hanging Rex that is about twenty seconds, after which a
start in Orca goes on. `rex focus`, `rex block ls` and `rex block rename` get the
deadline too.

`rex new` does not: `by_deadline` kills the whole process group when the command
ends, and that could take a server down which `rex new` had to start. Instead a start in Rex
first needs an answer from Rex, before the worktree is made; without one it exits
1. A Rex that hangs between that answer and `rex new` can still block.

## D4. FLOW_MAX_SESSIONS

One to four digits, read as decimal (0008 is 8). 0 stays allowed and refuses every new session. The value is
checked only for a new session, since `--here` has no limit, and before anything
is created.
