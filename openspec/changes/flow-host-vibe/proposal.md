# Vibe is a flow host

Linear issue: none. Donald's order of 2026-12-28.

## Why

Donald wants Mistral, DeepSeek and GLM as workers in Orca, inside the same workflow, on
his Vibe subscription. Vibe already has the skills and the commit gate
(`workflow-host-vibe`). What is missing is flow: `flow-start` refuses `--host vibe`, and
a Vibe session does not see its change's epic, does not take its lock and does not know
its `BEADS_DIR` or `DATABASE_URL`.

## What changes

- `bind-flow.sh --host vibe` installs one Vibe plugin of its own,
  `~/.vibe/plugins/agenticapps-flow/`. It runs the same flow scripts as the other hosts
  do. No existing file under `~/.vibe` is written.
- `flow-start` accepts `vibe` as host and as caller. In Orca it opens a terminal with
  Vibe's own flags and gives it the task there, because Orca cannot pass them.
- `flow-start` says so when the task did not reach Vibe, which Orca reports as a success.
- A new Vibe session needs `--model`.
- `BEADS_DIR` and `DATABASE_URL` reach Vibe through the environment it is started with.
- `install.sh --check` reports the plugin.

Not changed: how Claude Code, Codex and OpenCode start and what they are told. No gate
hook: the gate runs at `git commit` and in CI. The mail binder needs no change, only the
profile `vibe-<repo>`. The Rex overview panel does not show Vibe sessions. The real run
per model in Orca follows after the installation.
