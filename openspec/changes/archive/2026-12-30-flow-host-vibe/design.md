# Design: flow-host-vibe

Measured with Vibe 3.2.9 in a scratch HOME with a local stand-in for the model and
without a sign-in, 2026-12-30.

## D1. A plugin of our own, not `hooks.toml`

Vibe reads hooks from `~/.vibe/hooks.toml` and from plugins under `~/.vibe/plugins/`.
`hooks.toml` belongs to the user and is edited by Vibe's `/hooks`; bash has no TOML
parser to change it safely. A `~/.vibe` or `~/.vibe/plugins` that is itself a symlink is
followed, as for the other hosts: that is where the user keeps it. A plugin is a directory that is ours alone: `plugin.json` and
`ai.mistral.vibe/hooks.toml`. Vibe loads it without a further setting.

| Vibe hook | Calls |
|---|---|
| `session_start` | `flow-session-start` |
| `pre_agent`, main agent only | `flow-session-prompt` |
| `session_end` | `flow-session-end`, only for the reason `exit` |

`session_start` ran when the session opened, before the first message, and again after
`/clear`. Its text reached the model with the next message. `session_end` ran for `/exit`
and when the terminal was closed.

## D2. `flow-vibe-hook` between Vibe and the scripts

The payload has the fields the scripts read (`cwd`, `session_id`, `source`, `reason`).
Three things differ, and one small script handles them, as the OpenCode plugin does there:

- Vibe takes JSON, not text: the output becomes `hook_specific_output.additional_context`.
- Vibe kills whatever a hook leaves in its process group. The scripts run in a process
  session of their own, or the lock would never be released.
- Below another agent it does nothing. A Vibe that Claude Code starts inherits the
  pane's id and would take over its lock. A worker is not affected: Orca and Rex start a
  terminal from their own daemon, so no agent is above it (measured in Orca).

`session_end` with `other` means that another session replaced this one in the same
Vibe (`/resume`, a rewind). The pane goes on, and the next `session_start` writes the new
id into the lock. So only `exit` releases it.

Vibe gives its commands no session id. After `flow-start --here` the lock has none, and
`exit` then releases it, as it does for Claude Code.

## D3. A reviewer below Vibe leaves the lock alone

A Vibe worker always runs in a terminal, where the end of a session releases the lock (in
an Orca chat it does not). Every change runs `codex exec` as a reviewer; its hooks would
take the lock and release it. So `flow-session-start` and `-end` leave a lock whose host
is `vibe` alone when they run for another host. The same gap under Claude Code and Codex
in Rex stays as it is and is recorded separately.

## D4. Variables

Vibe has no file for variables, but its commands get the environment Vibe was started
with (measured). So `flow-start` starts it with `BEADS_DIR` and, when there is one,
`DATABASE_URL`. A session that lacks one of them, because the user started it or took the
change with `--here`, is told the prefix by `flow-session-start`. The URL holds no
password. A rewrite of each command by a `pre_tool` hook was rejected: it changes what the
approval check and the user see.

## D5. Start in Orca

`worker-start --agent mistral-vibe` passes neither `--trust` nor a model (ADR-0039). So:

1. `orca terminal create` in the worktree with
   `env BEADS_DIR=… [DATABASE_URL=…] vibe --trust --smart-approve --model <id>`.
2. Wait up to 60 seconds until the session has taken the change's lock. It does that when
   it opens. A Vibe that is not signed in shows its welcome screen and opens no session;
   an unknown model ends Vibe. Then nothing is sent.
3. `worker-start --terminal <handle>` with the task.
4. Wait up to 30 seconds for a `pre_agent` after the task was sent. `flow-vibe-hook` notes
   it under the pane with the token of the lock; an earlier note is removed before step 3. A dialog, such as an expired sign-in, can swallow the text although Orca
   reports it as delivered.

A lock is removed only under the mutex and only while it carries the token this start
wrote, so a later owner keeps his.

When 2 or 4 fails, `flow-start` exits 1, names the terminal and the command that
reads it, and says what to do: sign in there, close the terminal, start again. The terminal stays, because
the sign-in happens in it. Its screen is not printed: a sign-in code may be on it. When Orca refuses 3, no task was given, and `flow-start` closes
the terminal it opened.

Orca refuses `--terminal` to a session that is itself a worker. A flow worker is known by
`reports_to` in its lock, so `flow-start` refuses at once, before it creates anything, and
says that the orchestrator has to start it. For any other worker Orca's own refusal is
shown.

From a plain shell in Orca nobody waits for a report: the task goes on Vibe's command line
instead of step 3, and any message since the start counts for step 4.

Vibe did not carry out a task sent later as a message but asked at its terminal
(ADR-0039). Answers of the orchestrator arrive that way. The task therefore says that
messages of the orchestrator about this change are part of it. Whether Vibe follows that
is only shown by a real run.

## D6. The model

Vibe must be given one, like OpenCode, but any id is accepted. Without `--model` it takes
`active_model`, which `/model` in any session changes, and it cannot name its own model
afterwards. The epic's note then would not say which model did the work, which is what
Donald wants to compare. All models are on the one subscription, so there is no list to
enforce; Vibe itself refuses an id it does not know. The ordered ones are
`mistral-5-0-flash`, `deepseek-v4-1-flash-1017` and `zai-glm-5-3`.

## D7. `--smart-approve`

The probe ran with it. Vibe's default asks before commands, and a question nobody answers
counts as denied after five minutes. `--auto-approve` would drop every check.

## Not shown by this change

A real worker per model, the answer to a message, and whether `--smart-approve` lets a
whole change through. That needs a signed-in Vibe with the installed hooks, so it is the run
through the throwaway repository after the installation, as the plan orders it. The refused
and then accepted commit is shown here (task 1.5).
