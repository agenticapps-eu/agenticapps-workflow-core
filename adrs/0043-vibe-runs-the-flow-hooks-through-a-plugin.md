# ADR-0043: Vibe runs the flow hooks through a plugin and gets its task in its own terminal

**Status:** Accepted
**Date:** 2026-12-30
**Linear:** -
**Change:** `flow-host-vibe`
**Amends:** ADR-0034 (hosts with a flow adapter, and what the binder may write),
ADR-0039 (how a Vibe worker is started)

## Context

Mistral Vibe is to carry a flow change like Claude Code, Codex and OpenCode. It has hooks
of its own, but takes JSON from them and kills what they leave running. ADR-0039 found
that Orca starts Vibe without `--trust` and without a model, and that a task sent to a
Vibe that is not signed in is lost while Orca reports it as delivered.

## Decision

`bind-flow.sh` installs one plugin directory, `~/.vibe/plugins/agenticapps-flow/`. Its
hooks call `flow-vibe-hook`, which hands the payload to the `flow-session-*` scripts and
their text back as JSON. The binder owns the directory by the `flow-version` marker and
only when no part of it is a symlink. Nothing else under `~/.vibe` is touched.

In Orca `flow-start` opens Vibe in a terminal with `--trust --smart-approve --model`,
waits until its session holds the change's lock, gives the task with
`worker-start --terminal`, and waits until the session got a message. If one of the two
does not happen, it fails and names the terminal. It does not print the terminal's
screen, because a sign-in code may be on it.

A new Vibe session needs `--model`, with any id. Vibe cannot name its own model, and the
default changes with every `/model`.

`BEADS_DIR` and `DATABASE_URL` are given to Vibe when it starts, because it has no file
for a session's variables. A session started by hand is told the prefix.

A lock of a Vibe session is only its own. What Codex or Claude Code start and end in its
pane is a reviewer and leaves the lock alone.

## Rejected alternatives

- **Entries in `~/.vibe/hooks.toml`.** The user and Vibe's `/hooks` write that file, and
  bash cannot change TOML safely.
- **`worker-start --agent mistral-vibe`.** No `--trust`, no model, and a lost task goes
  unnoticed.
- **A `pre_tool` hook that puts the variables in front of each command.** It changes what
  the approval check and the user see.
- **`--auto-approve`.** It drops every check.
- **A list of allowed models**, as for OpenCode. All of Vibe's models are on the one
  subscription, and Vibe refuses an id it does not know.

## Consequences

- Orca lets no worker use `--terminal`, so only an orchestrator can start Vibe there.
  `flow-start` refuses a worker at once.
- The overview panel does not show Vibe sessions. The mail provider needs no change.
- Tested with Vibe 3.2.9 in a scratch HOME with a stand-in for the model. Still open: a
  real worker per model, whether Vibe acts on a later message of the orchestrator, and
  whether `--smart-approve` lets a whole change through.
