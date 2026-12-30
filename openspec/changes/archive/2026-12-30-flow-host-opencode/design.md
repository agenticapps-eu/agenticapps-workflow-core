# Design: flow-host-opencode

Measured with OpenCode 1.19.6 in a scratch HOME, 2026-12-30.

## D1. A plugin that only calls the scripts

OpenCode has no hook configuration. It loads JavaScript from
`~/.config/opencode/plugins/`. ADR-0034 rejected a plugin per host because it would
copy the hook logic. This one copies none: it builds the payload, runs
`flow-session-start`, `-prompt` or `-end` with `--host opencode`, and hands the output
on.

| Moment | OpenCode hook | What happens |
|---|---|---|
| first message of a session in this process | `chat.message` | `flow-session-start`, waited for |
| each model call | `experimental.chat.system.transform` | its output is part of the system prompt |
| each message | `chat.message` | `flow-session-prompt`; a mail notice becomes a text part of the message |
| each shell command | `shell.env` | the variables `flow-session-start` exported |
| the process ends | `dispose` | `flow-session-end`, detached |

The start text goes into the system prompt because it then survives a compaction in the
middle of a long worker turn. The hook is marked experimental. If it goes away, the
session still has its lock and its variables but not the list.

`flow-session-stop` only feeds the Rex panel, which does not know OpenCode. It is not
called.

## D2. Start on the first message, not on `session.created`

A chat that Orca stopped and resumed creates no session, and a plugin cannot delay the
first answer from an event. The payload says `startup` when the session was created
after the process started, else `resume`. `/new` in the same process is a new session
and so a fresh context.

## D3. Variables

`flow-session-start` appends `export` lines to the file `CLAUDE_ENV_FILE` names. The
plugin gives it an empty temporary file, lets bash read it, keeps the variables that
the file exports and deletes it. The script stays as it is, and says correctly that
`BEADS_DIR` is exported. The session id goes along as `FLOW_OPENCODE_SESSION`, because
`flow-start --here` has to write it into the lock and OpenCode has no variable for it.

The file lies in a directory of its own with mode 0700, and its values are quoted by the
script (`%q`). OpenCode loads the plugin once per directory, so another repository in the
same process has its own variables. Sessions in one directory share them: there is one
pane, so one lock and one database. A subagent gets the id of its parent for the same
reason: the lock is the pane's.

## D4. Whose session it is

The plugin does nothing when `claude`, `codex` or another `opencode` is above its
process. A reviewer or helper that an agent starts inherits the pane's id. It would
otherwise write itself into that agent's lock and release it when it ends.

The other direction, a Claude Code or Codex reviewer below another agent in a Rex pane,
exists today and is not part of this change.

It also does nothing for a subagent's session (one with a parent). When OpenCode gives
no answer about a session, that message goes without flow and the next one asks again.

`dispose` also runs when OpenCode reloads its configuration while the session goes on.
So the detached process first waits for OpenCode to be gone, up to ten seconds, and
does nothing if it is not. The process remembers which session started last, so that the
plugin loaded after a reload still ends it. A lock that stays after a crash goes as today: `flow-next`
drops it once the pane is gone.

## D5. The binder

The file is copied with the shared installer and its `flow-version`. A file of that name
without the marker is not ours: it is left alone and the run exits 1. `--remove`
deletes only ours. Nothing else under `~/.config/opencode` is read or written.

## D6. The step after `flow-start --here`

OpenCode has no tool that moves the session, so it gets the text Codex gets: run every
command with the worktree as its working directory. OpenCode asks for permission for
files outside its directory; a new session in the worktree does not have that problem.

## D7. The model

ADR-0039 allows only models of `opencode-go`. `flow-start` cannot name one before
`flow-start-model`. OpenCode then takes `model` from its configuration, else the model
used last, which is one of `opencode-go` on Donald's machine today. ADR-0040 says so, and
that a worker for real work waits for `flow-start-model`.

## Rejected

- Hook entries in `opencode.json`: OpenCode has none.
- Flow logic in JavaScript: a second copy to keep in step.
- A symlink to the checkout: the scripts are copies too, and a branch switch in the
  checkout would change running sessions.
