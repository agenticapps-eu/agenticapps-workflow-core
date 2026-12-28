# ADR-0039: What Mistral Vibe and OpenCode need to run as Orca workers

**Status:** Proposed (the report back of both hosts is not tested yet)
**Date:** 2026-12-28
**Linear:** -
**Change:** `flow-host-probe`

## Context

`flow-start` starts only Claude Code and Codex. Before it learns two more hosts,
both were started in a throwaway repository on Orca, with no change to flow, the
gate or any hook. Versions: Vibe 3.2.9, OpenCode 1.19.6.

| Check | Vibe (`mistral-vibe`) | OpenCode (`opencode`) |
|---|---|---|
| `worker-start --agent` in the right worktree | yes, as a terminal | yes, as a chat |
| Task reaches the agent | no, stops at "Trust this folder?" | yes |
| Model chosen at the start | not with `--model` of Orca; yes with `vibe --model` | `--model` accepted; no answer from the model |
| Model answers | open | no, the API key has expired |
| `AGENTS.md` loaded in a new worktree | open | open |
| `worker_done` reaches the caller | open | open |

- Vibe asks for trust in each new worktree, and Orca does not type the task while
  the question is open. "Trust folder" saves to `~/.vibe/trusted_folders.toml`.
  `vibe --trust` shows no question and is not saved. According to its
  documentation, Vibe ignores the project's `AGENTS.md` without trust.
- The expired key affects both OpenCode entries, "OpenCode" and "OpenCode Go".
  Without a key, `opencode/deepseek-v4.1-flash-free` answered in `opencode run`.
- Orca refuses `worker-start --terminal` to a session that is itself a worker.

## Decision

Open until both hosts have reported back. What the results so far require: Vibe
is started with `--trust` and `--model` on its own command line, because
`worker-start --agent mistral-vibe` passes neither.

## Rejected alternatives

- **Save the trust for each worktree.** It changes the user's own Vibe file for
  every change, and someone has to answer the question.
- **Orca's `--model` for Vibe.** Orca refuses it: "does not support --model at
  launch".

## Consequences

- `flow-host-vibe` needs a start that carries Vibe's own flags.
- `flow-start-model` cannot pass one option to Orca for every host.
- `flow-host-opencode` can use `worker-start --model`, and needs a valid key.
