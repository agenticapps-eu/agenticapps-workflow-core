# ADR-0037: A Stop hook reports the end of a turn

**Status:** Accepted
**Date:** 2026-12-23
**Linear:** -
**Change:** `flow-agent-overview`
**Amends:** ADR-0034 (the binder writes exactly two groups per host; ADR-0036 made it three)

## Context

The overview panel beside an agent's pane shows whether the agent works or
waits. The prompt hook knows when a turn begins. Only a host's `Stop` hook runs
when it ends. Claude Code and Codex both have one.

## Decision

The binder may write a fourth group per host, `Stop`, whose one command is
`$HOME/.agenticapps/bin/flow-session-stop --host <h>` with a 3-second timeout and
no matcher. Ownership, append-only placement, backup, `--check` and `--remove`
work as for the other three. Codex asks for trust once more in `/hooks`.

The hook hands the event to `flow-overview`, which returns at once and leaves the
work to a detached process that is killed after 8 s. The hook prints nothing and
never blocks the stop, so it cannot keep an agent running. This stays within
ADR-0034's grounds: it enforces nothing.

## Rejected alternatives

- **No state in the panel.** Then Donald still has to look into each pane to see
  which agent waits for him, the main thing the panel is for.
- **Guess the state from the transcript's age.** A long tool call looks the same
  as a finished turn, and something would have to poll.
- **Read the terminal's screen.** Breaks with every change of a host's interface.

## Consequences

- Neither host fires `Stop` when a turn is interrupted. The panel then says
  `working` until the next event; the time beside it shows how old that is.
- A further use of the Stop hook, such as waking an agent for mail, is a decision
  of its own (ADR-0036 rejected that one).
