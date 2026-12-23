# Design: flow-agent-overview

## D1 - One script, one owner

`flow-overview`, the plugin's `init.lua` and `bind-flow-overview.sh` live in
`reference-implementations/flow-overview/`. That binder alone publishes and
removes both; `bind-flow.sh` does not touch them.

```
flow-overview hook <start|prompt|stop> --host <claude|codex>   payload on stdin
flow-overview statusline                                       status JSON on stdin
flow-overview toggle                                           open or close
```

It prints nothing and always exits 0. Without `rex`, `jq` or `perl` it does
nothing. The session hooks call it through `overview` in `flow-lib`, which does
nothing when the script is not published, and call it before they leave a
repository without a store. Outside a git repository the panel shows agent,
directory and state.

## D2 - Nothing waits for it

In the foreground it reads the needed fields from the payload in one `jq` call,
notes the time, finds the agent (D3) and starts a detached worker with every
stream on `/dev/null`. The prompt text never leaves that `jq` call: no file, no
argument, no environment variable holds it. The worker gets its few fields in
its environment, not in arguments other accounts can list.

The whole worker runs under one `by_deadline` of 8 s, which kills its process
group. The function moves from `flow-mail` to `flow-lib` unchanged. Each Rex
call also has `--timeout 2s`, and the first one that fails ends the worker,
except the one retry of D4. It writes twice: what git knows at once, then the rest.

Rejected: running inside the hook with a time limit, like `flow-mail`. That hook
waits because its output goes into the session. This one has none, and would add
up to a second to each prompt.

## D3 - Which pane

The agent is the nearest `claude` or `codex` ancestor. It counts when it has a
terminal (`ps -o tty=` prints `??` or `?` without one) and no other agent is
above it. So a reviewer changes nothing, with or without a terminal of its own.
Its pane is `REX_BLOCK`.

When that ancestor is Codex's background daemon, `REX_BLOCK` is wrong. Then the
worker looks for the client: a `codex` process with a terminal, no agent above
it, and the payload's `cwd` as its directory. `REX_BLOCK` and `REX_SERVER` come
from its environment (`ps -E`, own processes only) and must match
`block:<uuid>`. With no such client or more than one, nothing happens: a silent
panel is better than another session's data. `REX_SESSION` is always removed: it
overrides the pane, and the daemon has a foreign one. A thread whose transcript names an
originator other than `codex-tui`, or a subagent, is ignored.

Rejected: asking Donald to start Codex with `--no-daemon`, which changes how he
works for a panel; and remembering which session belongs to which pane, more
state for the one case of two Codex sessions in one directory.

## D4 - When it opens

Only a `start` event opens a panel, and not one with source `compact`. The
others fill an existing one, so a panel Donald closes stays closed until the
next session or the key. Codex fires `start` and `prompt` almost together, so
an event that finds no panel tries once more after a second.

`rex block new -b <pane> --split=right --ratio 30 --focus=false`, label
`overview-<last 6 characters of the pane id>`, option `agent_block`. Looking for
the panel and opening it happen under one `flock`, so two starts open one. Unlike
`flow_mutex` it ends with its holder, which the deadline may kill.

## D5 - The newest event wins

Workers overtake each other: a slow prompt worker can end after the stop
worker, or an old session's worker after `/clear`. So each `set` carries `at`,
the time its event happened. The plugin keeps, per agent pane and field, the
value and its `at`, and ignores a field older than the one it holds. A start
sends every field, empty where it has no value, so anything older is dropped.

The values are plugin variables, so they survive closing the panel. An entry
goes when Rex reports `block_closed` for its agent pane.

## D6 - Where each field comes from

| Field | Source | When |
|---|---|---|
| `agent` | `--host` | all hooks |
| `repo`, `branch`, `dir`, `remote` | git | all hooks |
| `dirty` | `git status --porcelain`, a count | all hooks |
| `state`, `since` | `idle` at start and stop, `working` at prompt; a compaction changes neither | those |
| `flow` | the session's change, then how many others are open: epics with a store, else directories in `openspec/changes` without `archive` | all hooks |
| `beads` | with a store: `N ready, M done`, for the change's epic, else the whole store | all hooks |
| `plan` | `tasks.md` of the change in the worktree's root: `<change> <done>/<total>`, then the first open task | all hooks |
| `decisions` | Claude: the mod's store, the session's last 8 not replaced | all hooks |
| `live` | Claude: `mods-status/<session>/*.txt` under 3 h old, without `session-panel` | all hooks, status line |
| `ctx`, `week` | Claude: the status line. Codex: the last `token_count` with `info` in the last 256 KiB of the transcript | status line; all hooks |

The change is the branch without `feature/`, `bugfix/` or `fix/` and without the
repository's ticket prefix, when an open change or epic has that name.
`flow-session-start` has that rule; it moves to `flow-lib` and both use it.

Codex: `ctx` is `last_token_usage.total_tokens` of `model_context_window`,
`week` the window of `rate_limits` with 10080 minutes.

Repository fields never keep an old value: what git, bd or `tasks.md` does not
give is sent empty, so a branch switch cannot leave the previous change's plan.
The private formats (mod store, transcript, status JSON) are the other way
round: what does not have the known shape is not sent.

`remote` is the last two path segments of the URL when both are plain names, else
empty; nothing else of the URL is used, because it can hold a credential.
`session_id` must match `[A-Za-z0-9_-]{1,80}` before it becomes part of a path,
and the transcript must be a regular file.

Every value loses C0 and C1 control characters, except newlines in `plan`,
`decisions` and `live`, and is then cut to 2000 characters, both in `jq` on code
points. Task text and decisions can hold text a model wrote, and none of it may
reach the terminal as an escape sequence.

## D7 - The status line entry

Donald adds one widget to `~/.config/ccstatusline/settings.json`:

```json
{ "id": "flow-overview", "type": "custom-command",
  "commandPath": "~/.agenticapps/bin/flow-overview statusline", "timeout": 1000 }
```

It prints nothing, so the status line does not change. It reads `session_id`,
`context_window` and `rate_limits.seven_day`. Without the entry both fields stay
empty for Claude Code. Rejected (Donald, 2026-12-23): estimating from the
transcript, which lacks the window size and the weekly limit.

## D8 - State needs a Stop hook

ADR-0037 adds a fourth group, `Stop`, running `flow-session-stop --host <h>`
with a 3-second timeout. It prints nothing and never blocks the stop. Neither
host fires Stop when Donald interrupts a turn, so the panel then says `working`
until the next event; `since` shows how old that is.

## D9 - The key

`toggle` runs with `REX_BLOCK` set to the focused block. If that block is a panel
(its flavor says so) or has one, it closes the panel; else it opens one, filled
from the plugin's values, or empty until the next event. Proposed for
`init.lua`, inside the existing `agent-overview` markers:

```lua
rex.action{
  name  = "flow_overview_toggle",
  title = "Agent overview: open or close",
  run   = function(ctx)
    if not ctx.block_id then return end
    rex.exec({ os.getenv("HOME") .. "/.agenticapps/bin/flow-overview", "toggle" },
             { env = { REX_BLOCK = ctx.block_id }, timeout = 8 })
  end,
}
rex.bind("ctrl+b>o", "flow_overview_toggle")
```

## D10 - The binder

`bind-flow-overview.sh [--check | --remove]`, called by `install.sh` after the
mail binder. It publishes `flow-overview` through the shared installer and
copies `init.lua` to `~/.config/rex/plugins/agent-overview/`, atomically,
through a symlink if there is one, after a backup to `init.lua.pre-flow.<n>` when
the file there differs. Without `rex` on PATH it leaves the plugin out, says so
and exits 0. It never writes Rex's own `init.lua`; when the declaration is
missing it prints the line. `--check` reports script, plugin and declaration.
`--remove` deletes the script, and the plugin when it has our marker line, and
names the lines to take out of `init.lua`, because Rex reports a declared plugin
whose file is gone. The prototype's helper in that directory is left alone.
