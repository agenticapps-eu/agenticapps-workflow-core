# A panel beside each agent pane shows the session's state

Linear issue: none. The order came as a Notion page (2026-12-23).

## Why

Donald sees what a Claude Code session is doing in the panel of his mod
`session-panel`. A Codex session shows nothing comparable, and neither can be
read from outside its own interface. A prototype on his Mac (2026-12-22) proves
that a Rex block written in Lua can show the same data for any agent: the block
type `dev.factiv.overview.panel` with one method, `set`. Nothing fills it yet.

Measured 2026-12-23 on Rex Server 1.1.0-preview.2, on an isolated test server
and in the live files:

- Opening the panel takes 0.2-0.35 s, one `set` 0.05 s. The panel closes with
  its agent pane.
- `bd list` takes 0.35 s, `bd ready` 0.18 s, `git status` in this repository
  0.02 s. Together too slow to run in front of a prompt.
- The mod's sources: `plan` is the change's `tasks.md`; `live` is
  `~/.claude/mods-status/<session>/*.txt`; `decisions` is the mod's store,
  `~/.claude/plugins/store/session-panel_*.json`. Context and weekly limit come
  from the mod API, which nothing outside Claude Code can call. Hook payloads do
  not carry them. Claude Code gives them only to the status line command.
- Codex writes context and weekly limit into the transcript its hooks name
  (`token_count` events).
- A reviewer CLI that a session starts inherits `REX_BLOCK`, and its own hooks
  run. It has no controlling terminal; the agent in the pane has one.
- Codex 0.179 runs an interactive session's hooks in one background daemon. They
  carry the `REX_BLOCK` of the pane that once started the daemon, not of the
  session's pane. The Codex client in the pane has the right one in its
  environment.
- A plugin's Lua variables survive closing and reopening a panel.

## What changes

- **`flow-overview`**, a script in the shared bin, opens and fills the panel. The flow hooks
  call it at session start, before each prompt and when a turn ends. It hands
  the work to a detached worker, so no hook waits for Rex, git or bd.
- **A binder** of its own publishes the script and installs the plugin to
  `~/.config/rex/plugins/agent-overview/`, and can remove both again. Without Rex
  the plugin is left out.
- **State.** `working` from the prompt hook, `idle` from a new Stop hook: a
  fourth hook group per host (ADR-0037).
- **Context and weekly limit.** For Claude Code from the status line: Donald
  adds one custom command to ccstatusline (his decision, 2026-12-23). For Codex
  from the transcript.
- **A key.** `flow-overview toggle` opens or closes the panel of the focused
  pane. The lines for `init.lua` are proposed, not written.

## Not in this change

- The mail pane as a block, open PRs, other agents, a graphical interface, and
  any change to the Claude mod.
- Clearing the panel when an agent exits to its shell and the pane stays open.
- The wrong `REX_BLOCK` in the existing Codex hooks: `flow-session-start` and
  `flow-session-end` use it for pane marks and locks. Found here, reported, its
  own change.
- A version check of Rex: a call that fails is silent (Donald's decision).

## Impact

- New capability `flow-overview`. Amended: `flow-hook-binding`,
  `flow-sessions`, `workflow-installation`.
- `install.sh` grows by two lines (budget 221 to 223).
- Codex asks for trust once more in `/hooks`, for the Stop hook.
