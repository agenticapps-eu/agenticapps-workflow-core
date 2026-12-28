# Design: flow-mail-orca-panel

## Context

Measured 2026-12-28 on Orca 1.4.324 and board CLI 0.87.1: a raw request to the
board takes 60 ms, a CLI call 350 ms. When the host does not answer, the CLI hangs
for about 10.8 s (measured 2026-12-21). An Orca worker is a separate Node process
with the user's rights, so it can start local programs.

## D1 - The plugin lives in core

In `reference-implementations/flow-mail/orca-panel/`, beside the mail binder. It
reads one script's JSON, and both change together; in a repository of its own every
change of that JSON would need two pull requests and a version check. There is a
precedent: `flow-overview` carries a Rex plugin in Lua. Rejected: an own repository.
It would be right once someone else should install the panel from a Git URL; moving
the folder then is cheap, so no decision record.

## D2 - Tests without Orca in CI

The part that can break unseen is the data: ids, bounds, errors. It is in
`flow-mail-ui` and tested in bash against the existing stubs, in CI. The panel's own
tests need Orca's runtime (`orca plugin test`, `orca plugin check`).
`tools/flow-mail-panel.test.sh` always checks the manifest and the sources (only
`workspace:read`, no events, no hooks, no component that renders markup or opens
links) and runs Orca's two commands when `orca` is on PATH. Without it, it prints
SKIP, so CI never looks as if it had tested the panel. Timing, late answers and
kept data are therefore proven only by the run on a machine with Orca: it is a task
of its own and its output goes into the pull request. Rejected: a copy of Orca's
runtime for CI, which would drift.

## D3 - One data source

The worker calls `flow-mail-ui --json …` with an argument list, no shell. Address, id
rule, CLI path and error handling stay in one place. The path is `$FLOW_BIN`, else
`~/.agenticapps/bin`, as in `flow-lib`. Rejected: calling the board's HTTP API from
the worker. It would be faster (60 ms against 350 ms) but repeats all of that, and
the API is the CLI's private matter.

## D4 - Small JSON, cut in the script

The board returns some 40 fields per message. The script passes on only what is
shown. Orca refuses a drawing above 512 KiB, 16 KiB per text or 1 KiB per label, so
the script bounds: 50 threads, subjects of 200 characters, messages of 12,000, a
thread of its first message plus the newest ones, together at most 50 messages and
200,000 bytes. Bytes, because Orca counts bytes; the names, labels and times of 50
messages add some 20 KiB, which leaves half of the limit free. What was left out is reported as a count or a flag and shown. The
panel draws a message in pieces of at most 4,000 characters.

## D5 - An unreachable board

Before each call, `curl` with 1 s. Any HTTP answer counts as reachable. If that
fails, or the CLI does not finish within 8 s, the script exits 3. `by_deadline`
returns 124 for a timeout and for more than 1 MiB alike; a 124 before the deadline
is the second case and exits 1. The panel says that
the board does not answer and keeps showing what it had. Every other failure exits 1
or 2 with a message, which the panel shows.

## D6 - Refresh

Every 30 s while the panel is visible, when it becomes visible, and on a button. One
request at a time per visit. Each visit gets a number, and an answer or error with
an older number is dropped: comparing the view alone would accept the abandoned
request of thread 7 after 7, back, 7. A request that runs while the panel is hidden
may finish; it belongs to the visit still open.

A request that was left is not stopped. The board CLI runs in a process group of its
own, which `by_deadline` ends; killing the script from outside would orphan it. Each
script ends by itself within some 9 s, and equal requests share one, so quick
clicking cannot pile them up. No setting
for the interval: nobody asked for one, and it would need another capability.

## D7 - The active workspace's channel first

The panel gives no repository, only a workspace id. The worker looks it up with
`workspace.list` and takes the project's name; Donald's Orca projects are named like
the repositories, and so are the channels. If a project is named differently, only
the order is affected.

## D8 - Messages are foreign text

Drawn with `Text`, one per line, because Orca's `Text` joins lines (seen in the first
PNG). Orca refuses more than 5,000 nodes and a line takes two of them, so a thread of
more than 2,000 lines, or of more than 20,000 columns of indentation, is drawn with
`CodeView`, which is plain text in a box. No
`Markdown`, no `Link`, no HTML panel, no `shell.openExternal`. The script removes
control characters except newline and tab, and the characters that reverse text
direction. Names, times and labels pass a pattern. A mention
(`@[tailscale:user:name@…]`) is shown as `@name`: subjects stay readable and no mail
address is on the screen.

## D9 - Reading does not mark

Opening a thread leaves it unread. `flow-mail-ui --open` marks it, but this change
only reads; marking comes with the next one.

## Risks

- The panel needs the new `flow-mail-ui`. With an older one installed it shows that
  script's own message, `unknown argument --json`. Order: merge, `./install.sh --host
  claude --host codex` (without `--host` the flow scripts are left out), load.
- No paging: beyond 50 threads or 200 channels the panel only says that there is more.
  The board has 15 messages today; the fzf pane and the web page show the rest.
- A development folder that is approved runs later edits without asking again. The
  report recommends loading it from the main checkout after the merge.
