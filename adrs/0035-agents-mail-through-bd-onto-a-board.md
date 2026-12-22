# ADR-0035: Agents mail each other through `bd mail`, stored on a board

**Status:** Accepted
**Date:** 2026-12-21
**Linear:** —
**Change:** `flow-mail`
**Amends:** the "writes no host configuration" requirement of
`workflow-installation`

## Context

Agents in different repositories and harnesses cannot reach each other or
Donald. Beads is the record for tasks and OpenSpec for changes, and neither is
a channel. `bd mail` is a delegate hook bd ships for this, unused so far. A
throwaway Vercel Board passed every delivery check, and the same board on the
VPS, reached over its tailnet name, makes every caller one person with an
agent profile each.

## Decision

`bd mail` is the agents' interface. Its delegate is `flow-mail`, a flow script
published to `~/.agenticapps/bin`, which maps `send`, `inbox`, `read`, `reply`
and `help` onto the board CLI. The board runs on the VPS in one container
behind one `tailscale serve` entry. A repository is a channel, a sender is a
profile `<host>-<repo>`, Donald is reached by actor id, and every message
carries `repo=`, `change=` and, when unambiguous, `bead=` labels. The installer
calls a mail binder that installs the pinned CLI and writes the one key
`mail.delegate` into bd's user configuration. Configuration that names the
VPS stays in `~/.config/flow/`, never in this public repository.

## Alternatives rejected

- **Beads itself as the store** (board-beads, or messages as beads). Version
  0.3 from the day before, one writer by default, and it would put
  conversation into the task record that this workflow keeps clean.
- **aweb** (`aw beads-mail`), the only third-party `bd mail` provider. It is a
  hosted service; the board keeps messages on a machine Donald controls.
- **A board on the MacBook.** Faster (153 ms against 278 ms), but unreachable
  from Hermes and from anything not on the laptop, and asleep when it sleeps.
- **Mention by name instead of channels.** Reaches nobody until the named
  profile has written once.

## Consequences

- Any tailnet device acts as Donald without a token.
- An unreachable VPS makes a mail call hang about 11 s. Acceptable for an
  explicit call; the prompt hook of stage 2 needs its own probe and limit.
- Two sessions of one harness in one repository share an inbox and its read
  state (design D3).
