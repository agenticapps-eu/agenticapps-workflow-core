# ADR-0041: flow-start names the model, and OpenCode must have one

**Status:** Accepted
**Date:** 2026-12-30
**Linear:** -
**Change:** `flow-start-model`
**Amends:** ADR-0040 (OpenCode started without naming a model)

## Context

ADR-0039 allows OpenCode only DeepSeek, Qwen, Kimi and GLM models of `opencode-go`.
`flow-start` could not name a model, so OpenCode took the one used last. The provider
also offers Claude, GPT and others, so its name alone does not keep to that decision.

## Decision

`flow-start --new-session --model <id>` passes the id on: to Orca as its `--model`, in
Rex to the host's own `--model`. Only its form is checked; whether the model exists,
Orca or the host says. A new OpenCode session is refused without a model that begins
with `opencode-go/` and `deepseek`, `qwen`, `kimi` or `glm`. Claude Code and Codex
start as before when none is given.

## Rejected alternatives

- **A default model for OpenCode.** It would choose silently and go stale with each new
  version, and comparing models is why OpenCode is a host at all.
- **Leave the choice to OpenCode.** It can be a model ADR-0039 forbids.

## Consequences

- An OpenCode session that starts another one has to name a model or another host.
- Another model family needs a change to `flow-start`.
- Vibe takes no model from Orca. `flow-host-vibe` uses the checked id in its own start.
- That a worker in Orca answers with the named model is not shown yet. The run through
  the throwaway repository has to show it, per model.
