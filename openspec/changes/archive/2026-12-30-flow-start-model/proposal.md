# flow-start names the model

Linear issue: none. Donald's order of 2026-12-28.

## Why

Donald wants to run changes with DeepSeek, Qwen, Kimi and GLM through OpenCode, and to
compare them. `flow-start` cannot say which model a new session uses. OpenCode then takes
whatever was used last, although ADR-0039 allows it only certain models.

## What changes

- `flow-start --new-session --model <id>` starts the session with that model, in Orca
  and in Rex.
- OpenCode is started only with a DeepSeek, Qwen, Kimi or GLM model of `opencode-go`.
  Without one `flow-start` refuses and says what to pass.
- The model stands in the epic's note, so a later report can name it.

Not changed: Claude Code and Codex without `--model`, and `--here`, whose session already
has a model. Not in this change: starting Vibe (`flow-host-vibe`), reasoning effort, a
default model per repository.
