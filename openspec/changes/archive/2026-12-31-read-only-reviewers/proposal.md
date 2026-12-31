# Codex and Claude review read-only

Linear issue: none. Donald's order of 2026-12-31.

## Why

A review prompt carries text from the change, so it can carry instructions. Gemini, Vibe
and OpenCode run read-only since PR #152. Codex, the first reviewer in the order, runs on
the user's own settings, which on this machine allow everything without asking. Claude
runs on the user's settings too.

## What changes

- **Codex** gets a sandbox of its own: no writes, no network, and in the home directory
  only the repository and the skill store can be read. Its user config, hooks, plugins,
  connectors, MCP servers and web search are off. It keeps the user's model and effort.
- **Claude** gets two tools, `Read` and `Glob`, for the repository and the skill store.
  Settings, hooks, plugins, MCP servers and `CLAUDE.md` are not loaded.
- The spec stops saying that reviewers can write and run commands, and says what is left.

`git` does not work for Codex in this sandbox. The review input already holds the diff.

Not in this change: the order and number of reviewers, the other three arms, the `flow-*`
scripts, and the files in `~/.codex` and `~/.claude`.
