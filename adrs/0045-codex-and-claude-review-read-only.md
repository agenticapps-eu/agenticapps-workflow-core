# ADR-0045: Codex and Claude review read-only, and Codex gives up git for it

**Status:** Accepted
**Date:** 2026-12-31
**Linear:** -
**Change:** `read-only-reviewers`

## Context

A review prompt carries text from the change, so it can carry instructions. Three of the
five reviewers were read-only since ADR-0042. Codex, the first in the order, and Claude
ran on the user's own settings, which may allow everything.

Codex has a read-only mode. In a test it kept files safe, but Codex could still read
`~/.ssh` and use every connector of the signed-in account, Gmail and Slack among them.

## Decision

The wrapper sets the limits itself and ignores the user's settings. Codex runs under a
permission profile without writes or network that closes the home directory except the
repository and the skill store; connectors, plugins, hooks, MCP servers and web search are
off. Claude gets `Read` and `Glob` in the same two places.

## Rejected alternatives

- **Codex's own `--sandbox read-only`.** It keeps `git` working. But a hidden instruction
  could quote a private key into `REVIEWS.md`, which gets pushed.
- **A list of closed directories.** It misses the next one that holds a secret.
- **A copy of the repository, as for OpenCode.** Codex can close directories, so the copy
  buys nothing.

## Consequences

- `git` does not work for Codex during a review. The review input holds the diff.
- The protection depends on options of two CLIs. An unknown option ends in an error and
  the next reviewer is asked. A changed meaning would not be noticed without a new probe.
- Files outside the home directory stay readable for Codex.
