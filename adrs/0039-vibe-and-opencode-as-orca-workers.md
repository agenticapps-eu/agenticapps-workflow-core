# ADR-0039: What Mistral Vibe and OpenCode need to run as Orca workers

**Status:** Accepted
**Date:** 2026-12-29
**Linear:** -
**Change:** `flow-host-probe`

## Context

Vibe and OpenCode are to go through the whole workflow as Claude Code and Codex
do. `flow-start` starts only the latter two. Before any change to the workflow,
both new hosts were started in a throwaway repository on Orca. Versions: Vibe
3.2.9, OpenCode 1.19.6.

| Check | Vibe (`mistral-vibe`) | OpenCode (`opencode`) |
|---|---|---|
| `worker-start --agent` in the right worktree | yes, as a terminal | yes, as a chat |
| Task reaches the agent | yes, when signed in and started with `--trust` | yes |
| Model chosen at the start | not with `--model` of Orca; yes with `vibe --model` | yes, with `--model` |
| Model answers | yes, after the sign-in | not with the key stored at the time, which had expired; yes with a free model and no key |
| `AGENTS.md` loaded in a new worktree | yes with `--trust`, the marker line was in context | yes, the marker line was in context without a file read |
| `worker_done` reaches the caller | yes | yes |

- Vibe asks for trust in each new worktree, and Orca does not type the task while
  the question is open. "Trust folder" saves to `~/.vibe/trusted_folders.toml`.
  `vibe --trust` shows no question and is not saved. According to its
  documentation, Vibe ignores the project's `AGENTS.md` without trust.
- The passed OpenCode run used the free model `opencode/deepseek-v4.1-flash-free`
  in a terminal with its own `XDG_DATA_HOME`, so without a key. A full worker run
  through `opencode-go` is not tested. Single short requests to five
  `opencode-go` models (DeepSeek, Qwen, Kimi, GLM) were answered, in a check
  outside this change.
- Vibe asked for a sign-in ("Legacy Vibe API keys are retiring") only after it had
  started. Orca already reported `ready` and `input_accepted`, but the task was
  gone after the sign-in. A ready worker is not proof that Vibe works on the
  task.
- A second start in a fresh, signed-in terminal passed: the task arrived, Vibe
  reported back in under 30 seconds and no approval prompt appeared. Vibe could
  not name its own model; its screen shows Mistral 5 Flash.
- After the first start the coordinator sent the task as a message to the same
  dispatch. Vibe read it but did not carry it out on its own: it asked at the
  terminal whether to follow a message from another session. Before that, an
  approval prompt nobody answered counted as denied after 5 minutes, with
  `--smart-approve` set.
- Not tested: Vibe with DeepSeek or GLM, and `worker-start --agent mistral-vibe`
  past the trust question without `--trust`.
- With the sign-in, Vibe removed the API key it had stored locally ("Removed your
  local stored API key").
- Orca refuses `worker-start --terminal` to a session that is itself a worker. The
  coordinator started all terminal runs.

## Decision

Both hosts can run as Orca workers. Vibe takes a detour: it is started in a
terminal with `--trust` and `--model` on its own command line, because
`worker-start --agent mistral-vibe` passes neither, and then gets its task with
`worker-start --terminal`. The task goes in at the start, not as a later
message. Vibe must be signed in before that. OpenCode is started with
`worker-start --model` and only with models of the provider `opencode-go`
(DeepSeek, Qwen, Kimi, GLM), none under `opencode/`.

## Rejected alternatives

- **Save the trust for each worktree.** It changes the user's own Vibe file for
  every change, and someone has to answer the question.
- **Orca's `--model` for Vibe.** Orca refuses it: "does not support --model at
  launch".

## Consequences

- Neither host gets a gate hook. The gate runs at `git commit` and in CI, for
  every host alike.
- `workflow-host-vibe` does not depend on how Orca starts Vibe.
- `flow-host-vibe` needs a start that carries Vibe's own flags. `flow-start`
  run by a worker cannot do it, because Orca refuses `--terminal` there.
- `flow-start-model` cannot pass one option to Orca for every host.
- `flow-host-opencode` can use `worker-start --model`. It must first show a full
  worker run through `opencode-go`.
