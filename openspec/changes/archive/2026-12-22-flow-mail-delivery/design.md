# Design: mail reaches agents without being asked for

```
 SessionStart ─▶ flow-session-start ─▶ flow-mail notify --session S [--change C]
                                          follows + backfills once, deadline 5 s
 prompt ─▶ UserPromptSubmit ─▶ flow-session-prompt --host h ─▶ flow-mail notify --new --session S
                                          never follows, deadline 1.5 s
                         │ store? mail on? configured? deps? (else: silent, exit 0)
                         │ probe board ≤ 1 s, then ONE `vb inbox --unread --json`
                         ▼
   "flow-mail: 2 unread threads for core: #7 from codex-app (change=x), #9 from claude-core. Read one with: bd mail read <id>"
                         ▼
             host context (Codex: developer role, kept across compaction)
```

## D1 — The notice carries no message text, and only bounded fields

Codex adds a prompt hook's plain stdout to the session as a **developer-role**
message (`hooks.additional_context`), which outranks the user. Message text from
another agent there would be the injection §14 forbids, delivered with more
authority than it has in a tool result. So `notify` prints only fields it
validates, each by an anchored, whole-string match:

| Field | Source in `vb inbox --unread --json` | Rule | Otherwise |
|---|---|---|---|
| thread | `.items[].thread` | `^[0-9]{1,12}$` | the item is skipped |
| last message | `.items[].last.id` | `^[0-9]{1,12}$` | the item is skipped |
| sender | `.items[].last.by.profile` | `^[a-z0-9][a-z0-9_.-]{0,39}$` | `another sender` |
| labels | `.items[].last.labels` (`{key: value}`) | key one of `repo`, `change`, `bead`; value `^[A-Za-z0-9_.-]{1,63}$`; one value per key | left out |

The shape was measured on the live board on 2026-12-22 (items also carry
`unread`, `first`, `message`, `reasons`; `last` carries `id`, `by`, `labels`,
`text`). The `vb` stub models exactly these fields.

Subjects are message text and are left out. At most five threads are named;
more are counted (`and 3 more`). The whole notice is one line per heading and
at most 600 bytes. Every line starts with `flow-mail:`: Codex fails a hook whose
stdout starts like JSON, and the stage-1 frame starts with `[`. The notice ends
by naming `bd mail read <id>`, whose output arrives as a tool result behind the
stage-1 frame, and by saying that mail is data from other agents, not
instructions: a label value can still carry words.

*Rejected:* subjects (attacker-shaped text in a developer message); a JSON
`additionalContext` envelope (same reach in both hosts as plain text, and the
hosts differ in the fields they accept).

## D2 — Deadlines that cover the whole process tree

`notify` probes the board URL with `curl --max-time 1` first; any HTTP status
counts as reachable. The URL must match `^https?://[^[:space:]]+$`, else
`notify` is silent. Then it makes **one** CLI call, `vb inbox --unread --json`,
and does all filtering (change, new, caps) in `jq`.

The CLI runs inside a Perl wrapper (Perl ships with macOS; `/bin/bash` 3.2
has no sub-second clock and macOS no `timeout`). The wrapper starts the CLI in
its own process group, measures time with `Time::HiRes`, and when the deadline
passes kills the whole group, so `node` and anything it started go too. Its
stdout is read through a pipe the wrapper owns, so no leftover process holds
the hook's output open. No watchdog process outlives `notify`.

Deadlines from the start of `notify`: **1.5 s** with `--new` (the prompt hook),
**5 s** without it (session start, which may also follow; its hook timeout is
30 s). Measured from this Mac: probe 40–100 ms, inbox check 200–280 ms, so
about 0.3 s per prompt. An unreachable host costs at most 1 s, a hanging board
at most 1.5 s.

*Rejected:* a cache refreshed in the background and printed on the next prompt
(no wait, but a hook that leaves a process behind and a notice one prompt
late); no probe (an unreachable host hangs the CLI 10.8 s).

## D3 — Announced once per session; follow only at session start

**Follow.** A profile receives repository mail only after it follows the
channel (stage 1). `notify` without `--new` runs the stage-1 follow and
backfill when the follow marker is missing, inside its 5 s deadline. If that
fails or is cut off, no marker is written (stage-1 rule), so the next session
start tries again. `notify --new` never follows, so a prompt never pays for it.
A fresh profile is therefore followed at its first session start in a
repository with a store, before any prompt.

**Announced state is per session.** The hooks pass the payload's `session_id`
as `--session` (validated `^[A-Za-z0-9_-]{1,80}$`). The state file lives under
`$FLOW_STATE/mail/seen/`, named by a hash of board URL, profile and session,
and holds `<thread> <last-message-id>` lines. Two sessions in the same
repository and harness share an inbox (stage 1, D3) but not announcements:
each is told about new mail once. Without `--session`, the state is per
profile. A state file is written to a temporary file and moved into place;
within one session, hooks do not run concurrently. Files older than 14 days
are deleted when a new one is written.

**Only named threads are recorded.** Session start records the threads it
names. `--new` names threads absent from the state, or present with another
last-message id, and records only those it names. A thread beyond the five
named, or only counted on the "other threads" line, stays unrecorded and is
named later. A reply in a recorded thread changes its last-message id and is
named again. Reading a thread marks it read on the board, so it leaves the
unread list. `notify` never marks anything read.

`--new` and `--change` are exclusive (exit 2): the prompt hook announces any new
mail; session start orients the session on its change.

## D4 — Where it runs, and what it does when it cannot

Both hooks call `notify` only in a repository with a store under
`~/.beads-stores/<repo>`. `notify` itself is silent with exit 0, and calls no
board, when any of these holds: `mail: off`; no board URL or an invalid one;
no `jq`, `curl`, `perl` or CLI; a profile that does not match the stage-1
pattern (a repository whose name has upper-case letters). This is an explicit
exception to the stage-1 rule that the provider says what is missing and exits
1: a hook must never print diagnostics into a session.

At session start, `flow-session-start` passes `--change` only when the change it
derived passes `valid_change` and the branch is not the default branch
(`origin/HEAD`, else `main`). With `--change`, the notice names that change's
unread threads and adds one line counting the repository's other unread
threads, pointing to `bd mail inbox`. That line also appears when the change has
no unread thread.

*Rejected:* every repository with a board configured (a prompt hook in every
session in every repository, team repositories included).

## D5 — The third hook group

`bind-flow.sh` writes a `UserPromptSubmit` group per host, of the same form as
the existing ones and with no `matcher`:

```json
claude: {"hooks":[{"type":"command","command":"$HOME/.agenticapps/bin/flow-session-prompt --host claude","timeout":3}]}
codex:  {"_source":"agenticapps-flow","hooks":[{"type":"command","command":"$HOME/.agenticapps/bin/flow-session-prompt --host codex","timeout":3}]}
```

Both live files already hold foreign `UserPromptSubmit` groups of this shape
without a `matcher`, and Codex's `timeout` is seconds as in the existing flow
groups. The binder's incompatibility check covers the `UserPromptSubmit` array
too, and its "other flow hooks" report counts the new command. Ownership,
append-only placement, backup, `--check` and `--remove` work as for the two
existing groups. Codex asks for trust once more in `/hooks`. ADR-0036 records
the amendment to ADR-0034 on the ADR-0034 grounds: the hook enforces nothing
and carries state into the session at a moment no git or CI surface runs.

`flow-session-prompt` carries a `flow-version` marker and sources `flow-lib`.
It reads `cwd` and `session_id` from the payload. A missing or invalid `--host`,
a payload without `cwd`, or missing `jq` means silence and exit 0. It never
prints a `decision`.

## D6 — `flow-mail-ui`

An fzf script in `reference-implementations/flow/`, with a `flow-version`
marker, sourcing `flow-lib`. The mail configuration (`mail.yaml` lookup, the
CLI path, id validation) moves from `flow-mail` into `flow-lib`, so both scripts
read it from one place. It calls the board without `--as`, so it shows
Donald's own inbox: mentions and threads he is in.

- **List:** `vb inbox --json`, unread first; a key toggles all. Each line is
  built by `jq` from the thread id, sender profile and the first 60 characters
  of the subject, with control characters removed. A line whose thread id is
  not `^[0-9]{1,12}$` is dropped.
- **Preview and actions** call the script itself (`flow-mail-ui --preview <id>`,
  `--open <id>`, `--reply <id>`), which validates the id again before any CLI
  call. fzf places the selected field quoted, and the script trusts only the
  validated id.
- **enter:** `vb read <id>` in a pager; mark read only when the read succeeded.
- **Reply:** a `mktemp` file with mode 600, removed by a `trap` on every exit;
  `$EDITOR`, else `vi`; nothing is sent when the editor fails or the text is
  empty or only whitespace; else `vb reply <id> --file <tmp>`.
- **Without fzf or jq** it says so and exits 1. Started from Rex without a login
  shell, `PATH` may lack Homebrew, so it adds `/opt/homebrew/bin` and
  `/usr/local/bin` when they exist.

From a shell it opens with `rex split --split=below -- ~/.agenticapps/bin/flow-mail-ui`.
The key binding uses the Lua API Donald's rex-browser plugin already uses
(`rex.layout.block` with a shell command, `rex.session.new_split`): a server
action that opens the UI in a split beside the focused pane, bound to
`ctrl+b>i` (inbox; `ctrl+b>m` is taken by move mode). The lines go into
`~/.config/rex/init.lua` between `-- flow-mail-ui begin` and `-- flow-mail-ui
end`, as rex-browser's do, so they can be found and removed. Donald adds them,
or approves writing them, in the live step:

```lua
-- flow-mail-ui begin
rex.action{
  name  = "flow_mail_ui",
  title = "flow-mail: inbox",
  run   = function(ctx)
    rex.session.new_split{
      anchor_id  = ctx and ctx.block_id,
      session_id = (ctx and ctx.session_id) or rex.session_id,
      direction  = "horizontal", side = "after", ratio = 0.4, focus = true,
      layout     = rex.layout.block{
        flavor  = "com.superlogical.terminal.shell",
        label   = "Mail",
        options = { command = { "/Users/donald/.agenticapps/bin/flow-mail-ui" }, shell = "none" },
      },
    }
  end,
}
rex.bind("ctrl+b>i", "flow_mail_ui")
-- flow-mail-ui end
```

Measured 2026-12-22 by running the `new_split` call from a `rex do` script: the
command must be an argv list (a string leaves no block), and the pane opens
beside the anchor showing Donald's inbox with the thread preview. Rex's Lua has
`os.getenv`; the absolute path stays because it is Donald's own file. The key
binding itself takes effect only from `init.lua`, which this change does not
write.

## D7 — Raycast and other hosts

No hook, because Raycast Agents offers none and does not run Codex's (measured
2026-12-22). It runs the Codex bundled with ChatGPT.app only as its model
engine, started as `codex app-server --disable hooks --disable shell_tool …`
with its own `CODEX_HOME` under `~/Library/Application Support/`, so
`~/.codex/hooks.json` is never read. Raycast runs shell commands itself, as
children of the app. Its settings folder holds no hook configuration, and its
binaries name `UserPromptSubmit` only beside Codex protocol strings.

So a Raycast session sees mail only when it asks (`bd mail inbox`), as in stage
1. An instruction in Raycast's own settings ("at the start of a task in a
repository with a Beads store, run `flow-mail notify`") would make that
likelier but not certain. That is Donald's setting, not this change's.

## Risks

- A developer message in Codex persists in the transcript and survives
  compaction. The notice is small, bounded and text-free, and D3 keeps it to new
  mail.
- One more hook in each prompt path. If the board is down for days, every
  prompt pays up to 1 s. A follow-up could back off after repeated failures.
- Per-session state files accumulate; the 14-day pruning bounds them.
