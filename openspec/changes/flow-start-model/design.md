# Design: flow-start-model

One script, `flow-start`, about fifteen lines, plus tests and text.

## D1. One option, passed on per host

| Where | Call |
|---|---|
| Orca, with a caller to report to | `worker-start --agent <host> --model <id>` |
| Orca, from a plain shell | `agent launch --agent <host> --model <id>` |
| Rex, or the command printed without Rex | `claude`, `codex` or `opencode` with `--model <id>` |

All three hosts call the option `--model`. ADR-0039 saw `worker-start --model` accepted
with OpenCode, with a free model; the other calls come from the help text of Orca and
the hosts. No run here proves that a worker in Orca answers with the named model: this
change starts no workers of its own. The run through the throwaway repository that
follows `flow-host-vibe` has to show it, per model.

The id stays one literal argument everywhere, also `opus[1m]` next to a file of a
matching name.

Vibe takes no model from Orca and needs its own `--model` in a terminal. `flow-host-vibe`
builds that start. It finds the checked id in `$model` and adds its own start; nothing
here assumes that Orca gets the model.

## D2. The id is checked for its form, not for its existence

Letters, digits and `. _ : / @ [ ] -`, starting with a letter or digit. That fits
`opus[1m]`, `opencode-go/qwen4-max` and `mistral-5-0-flash`, and a value can never be
read as an option. Whether the model exists only the host or Orca knows. When Orca
refuses it, the existing path for a failed start applies: the lock goes, the worktree
stays, Orca's message is shown. An empty value is refused, because a caller with an
unset variable would otherwise get another model than it meant.

## D3. OpenCode without a model is refused

ADR-0039 allows only DeepSeek, Qwen, Kimi and GLM models of `opencode-go`. The provider
also sells others (Claude, GPT, Gemini), so the provider's name alone is not enough. The
check is on the id's prefix: `opencode-go/deepseek`, `/qwen`, `/kimi`, `/glm`. It comes
before anything is created. It covers a start by `--host opencode` and one where OpenCode
is the caller.

Rejected:

- **A default model in the script.** It would choose for Donald, silently, and go stale
  with each new version. He wants to compare models, so naming one is the point.
- **As today, OpenCode's own choice.** That is the model used last, which can be one
  ADR-0039 forbids.

## D4. `--here` with `--model` is refused

This includes a call without `--new-session` from an agent, which means `--here`. The
message names `--new-session`. The session exists and has its model. Ignoring the option would look like it worked.
