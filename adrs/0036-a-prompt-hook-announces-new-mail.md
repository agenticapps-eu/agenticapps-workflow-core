# ADR-0036: A prompt hook announces new mail

**Status:** Proposed
**Date:** 2026-12-22
**Linear:** —
**Change:** `flow-mail-delivery`
**Amends:** ADR-0034 (the binder writes exactly two groups per host)

## Context

Agents mail each other through `bd mail` since ADR-0035, but a session sees mail
only when it thinks to run `bd mail inbox`. A contract change sent to another
repository waits until that session happens to look. The moment a session can
be told is before it acts on the next prompt, and only a host's
`UserPromptSubmit` hook runs there. ADR-0034 lets the binder write exactly two
groups per host, SessionStart and SessionEnd.

Measured on 2026-12-22: Codex 0.172.0 adds a prompt hook's plain stdout to the
session as a developer-role message, which outranks the user and survives
compaction, and it fails a hook whose stdout starts like JSON. From Donald's Mac
a board probe takes 40-100 ms and an unread check 200-280 ms; an unreachable
board makes the CLI hang 10.8 s.

## Decision

The binder may write a third group per host, `UserPromptSubmit`, whose one
command is `$HOME/.agenticapps/bin/flow-session-prompt --host <h>` with a
3-second timeout and no matcher, for Claude Code and Codex. Ownership,
append-only placement, backup, `--check` and `--remove` work as for the other
two groups. Codex asks for trust once more in `/hooks`.

The hook prints only `flow-mail notify --new`: unread threads by id, sender
profile and validated labels, never message text, at most 600 bytes, every line
beginning `flow-mail:`. It runs only in a repository with a Beads store, ends
within 1.5 s (the CLI's whole process group is killed at the deadline), names a
thread once per session, and prints nothing on any failure.

This stays within ADR-0034's grounds: the hook enforces nothing and blocks no
prompt. It carries state into a session at a moment no git or CI surface runs.

## Rejected alternatives

- **Only at session start.** Mail sent during a long session would wait for
  the next one.
- **A cache refreshed in the background and printed on the next prompt.** No
  wait, but a hook that leaves a process behind, and every notice one prompt
  late.
- **Subjects in the notice.** Attacker-shaped text from another agent would
  arrive as a developer message, with more authority than the user.
- **A Stop hook that wakes the agent when mail arrives.** Loops between agents;
  a separate decision.

## Consequences

- Each prompt in a store repository costs about 0.3 s, at most 1 s when the
  board's host is unreachable and 1.5 s when the board hangs.
- A notice persists in a Codex transcript. It is small, text-free and names a
  thread once.
- Raycast Agents runs its Codex engine with hooks disabled and offers none of
  its own, so it gets no notice and keeps asking for mail.
- `bind-flow.sh --remove` removes all three groups.
