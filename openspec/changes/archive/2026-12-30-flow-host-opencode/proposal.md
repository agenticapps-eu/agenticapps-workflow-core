# OpenCode is a flow host

Linear issue: none. Donald's order of 2026-12-28.

## Why

Donald wants to use DeepSeek, Qwen, Kimi and GLM as workers in Orca, inside the
same workflow. OpenCode already has the skills and the commit gate. What is missing is
flow: `flow-start` refuses `--host opencode`, and an OpenCode session does not see its
change's epic, does not take its lock and gets no `BEADS_DIR` or `DATABASE_URL`.

## What changes

- `bind-flow.sh --host opencode` installs one plugin file,
  `~/.config/opencode/plugins/agenticapps-flow.js`. It runs the same flow hook
  scripts as Claude Code and Codex do and contains no flow logic of its own.
- `flow-start` accepts `opencode` as a host and as the caller, with `--here`, in Orca
  and in Rex.
- `BEADS_DIR` and, in Orca, `DATABASE_URL` reach OpenCode's shell commands through
  the plugin.
- `install.sh --check` reports the plugin.

Not changed: Claude Code and Codex. No gate hook: the gate runs at `git commit` and in
CI. Mail needs no change to its binder, only the profile `opencode-<repo>`. The Rex
overview panel does not show OpenCode sessions. Choosing a model in `flow-start` is the
change `flow-start-model`; until then OpenCode uses its own default.
