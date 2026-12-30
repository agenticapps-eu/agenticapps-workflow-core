# ADR-0040: OpenCode runs the flow hooks through a plugin

**Status:** Accepted
**Date:** 2026-12-30
**Linear:** -
**Change:** `flow-host-opencode`
**Amends:** ADR-0034 (hosts with a flow adapter, and what the binder may write)

## Context

A flow change could be worked on only from Claude Code and Codex. OpenCode is to do
the same work, but it has no hook file: it loads JavaScript plugins. ADR-0034 rejected
a plugin per host because each would carry a copy of the hook logic.

## Decision

`bind-flow.sh` installs one file, `~/.config/opencode/plugins/agenticapps-flow.js`. It
holds no flow logic. It builds the hook payload, runs `flow-session-start`, `-prompt`
and `-end` with `--host opencode`, and hands their output on: text into the system
prompt, variables into every shell command. So the reason behind ADR-0034's rejection
does not apply. Claude Code and Codex keep their entries unchanged.

The binder owns the file by its `flow-version` marker. A file of that name without the
marker is left alone and the run fails. Nothing else under `~/.config/opencode` is
touched. The plugin enforces nothing, and OpenCode gets no gate hook: a commit from its
session is refused by the same git hook as any other.

The plugin does nothing below another agent's process. A reviewer inherits the pane's id
and would otherwise take over the lock and release it.

## Rejected alternatives

- **Flow logic in JavaScript.** A second copy to keep in step with the scripts.
- **A symlink to the checkout.** A branch switch there would change running sessions.
- **The start text as a message instead of in the system prompt.** It is lost when a
  long session is compacted. The hook used instead is marked experimental in OpenCode
  1.19.6; without it a session keeps its lock and variables and loses only the list.

## Consequences

- `flow-start` starts OpenCode without naming a model, so OpenCode uses its configured
  or last used one. ADR-0039 allows only models of `opencode-go`. Until
  `flow-start-model` can name one, that is up to the machine's configuration.
- The overview panel does not show OpenCode sessions. The mail provider needs no change.
- Tested in real sessions with `opencode-go/deepseek-v4.1-flash`, with stand-ins for Rex
  and Orca. The full worker run through Orca that ADR-0039 asks for is still open.
