# Design: mail reaches agents without being asked for

```
 prompt ─▶ UserPromptSubmit ─▶ flow-session-prompt --host h
                                   │ store? mail on? configured?   (else: silent)
                                   ▼
 SessionStart ─▶ flow-session-start ─▶ flow-mail notify [--new]
                                   │ probe board  ≤ 1 s           (fail: silent)
                                   │ vb inbox --unread --json      (deadline 1.5 s total)
                                   ▼
                     "flow-mail: 2 unread threads for core: #7 from codex-app [change=x] …"
                                   ▼
                        host context (Codex: developer role)
```

## D1 — The notice carries no message text

Codex adds a prompt hook's plain stdout to the session as a **developer-role**
message (`hooks.additional_context`), which outranks the user. Message text from
another agent there would be the injection §14 forbids, delivered with more
authority than it has in a tool result. So `notify` prints only what flow-mail
itself validates:

- the thread id (digits),
- the sender profile of the thread's last message, if it matches
  `[a-z0-9][a-z0-9_.-]*`, else `another sender`,
- the `repo=`, `change=` and `bead=` labels of that message whose values match
  `[A-Za-z0-9_.-]+`; any other label is left out.

Subjects are message text and are left out. The notice ends by naming the
command that reads a thread (`bd mail read <id>`), whose output arrives as a
tool result behind the stage-1 frame. Every line starts with `flow-mail:`:
Codex fails a hook whose stdout starts like JSON, and the stage-1 frame starts
with `[`.

At most five threads are named. More are counted (`and 3 more`).

*Rejected:* subjects in the notice (useful, but attacker-shaped text in a
developer message); a JSON `additionalContext` envelope (same reach in both
hosts as plain text, and Claude Code and Codex differ in the fields they accept).

## D2 — One deadline, measured from the start

`notify` first probes the board URL with `curl --max-time 1`. Any HTTP status
counts as reachable; no answer ends the call silently. The CLI then runs under
the time left until 1.5 s after the start, killed when it runs over. macOS has
no `timeout`, so the deadline is a background kill, not a binary. Any failure:
nothing on stdout, nothing on stderr, exit 0.

Measured from this Mac: probe 40–100 ms, inbox check 200–280 ms, so about
0.3 s in the normal case, under the order's 0.5 s. An unreachable host costs
at most 1 s (the probe), a hanging board at most 1.5 s.

*Rejected:* a cache refreshed in the background, printed on the next prompt
(no wait at all, but a hook that leaves a process behind and a notice one prompt
late); calling the CLI without a probe (an unreachable host hangs it 10.8 s).

## D3 — Announce once

At session start `notify` lists every unread thread. Before a prompt,
`notify --new` lists only threads whose last message has not been announced to
this profile on this board. The state is a file under `$FLOW_STATE/mail/`, keyed
like the stage-1 follow marker by a hash of URL and profile, holding
`<thread> <last-message-id>` lines. It is rewritten only after a successful
check. A reply in an announced thread changes its last message id and is
announced again. Reading a thread (`bd mail read`) marks it read on the board,
so it drops out of the unread list.

`notify` never marks anything read.

## D4 — Where it runs

Both hooks run `notify` only where `flow-session-start` already does its work: a
repository with a store under `~/.beads-stores/<repo>`, with `mail` not `off`
in `repos.yaml` and a board configured. Everywhere else they print nothing
about mail. The profile is `<host>-<repo>`, the host taken from the hook's
`--host`, so the hooks see the same inbox the agent's `bd mail` calls do. At
session start the notice is filtered to the change when one is known
(`--label change=`), with a second line counting the rest of the repository's
unread threads.

*Rejected:* every repository with a board configured (a prompt hook in every
session in every repository, team repositories included, for repositories
that have chosen no flow at all).

## D5 — The third hook group

`bind-flow.sh` writes a `UserPromptSubmit` group per host, command
`$HOME/.agenticapps/bin/flow-session-prompt --host <h>`, timeout 3 s (twice the
deadline). Ownership, append-only placement, backup, `--check` and `--remove`
work as for the two existing groups. Codex asks for trust once more in
`/hooks`. ADR-0036 records the amendment to ADR-0034. Its reason is the
ADR-0034 reason: the hook enforces nothing and carries state into the session
at a moment no git or CI surface runs.

`flow-session-prompt` reads the payload's `cwd` and nothing else. It never
blocks a prompt (no `decision`), and always exits 0.

## D6 — `flow-mail-ui`

An fzf script in `reference-implementations/flow/`, published with the others.
It calls the board as Donald (no `--as`), so it shows his inbox: mentions and
threads he is in.

- The list: `vb inbox --json` (unread first; a key toggles all).
- The preview: `vb read <thread>`.
- enter: read the thread in a pager and mark it read.
- a key: reply, written in `$EDITOR` on a temporary file and sent with
  `vb reply <thread> --file`.

It needs `fzf` and says so when missing. From a shell it opens with
`rex split --split=below -- ~/.agenticapps/bin/flow-mail-ui`.

The key binding uses the Lua API Donald's rex-browser plugin already uses
(`rex.layout.block` with a shell command, `rex.session.new_split`): a server
action that opens the UI in a split beside the focused pane, bound to
`ctrl+b>i` (inbox; `ctrl+b>m` is taken by move mode). The lines go into
`~/.config/rex/init.lua` between `-- flow-mail-ui begin` and `-- flow-mail-ui
end` markers, the same way rex-browser's lines sit there, so they can be found
and removed. Donald adds them, or approves writing them, in the live step:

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
        options = { command = os.getenv("HOME") .. "/.agenticapps/bin/flow-mail-ui", shell = "none" },
      },
    }
  end,
}
rex.bind("ctrl+b>i", "flow_mail_ui")
-- flow-mail-ui end
```

Whether Rex's Lua has `os.getenv` is checked when the lines are tried; if not,
the absolute path is written instead.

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
  compaction. The notice is small and text-free, but repeats add up; D3 keeps
  them to new mail.
- One more hook in each prompt path. If the board is down for days, every
  prompt pays up to 1 s. A follow-up could back off after repeated failures.
