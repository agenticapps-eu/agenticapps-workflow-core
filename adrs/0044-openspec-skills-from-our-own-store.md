# ADR-0044: The openspec skills come from our own store, not from the CLI's global scope

**Status:** Accepted
**Date:** 2026-12-31
**Linear:** -
**Change:** `openspec-2-host-binding`

## Context

OpenSpec 2 has a machine-wide scope of its own. `openspec init` writes the skills as files
into `~/.agents/skills` and links them into `~/.claude/skills` and `~/.vibe/skills`.
Since 1.6.0 our binder does the same job another way: it generates into
`~/.agenticapps/openspec-tools` and links from there into each host's own directory.

## Decision

We keep our store. The binder generates one set with `openspec init --scope project` in a
scratch home and links it into each host's own directory. `~/.agents/skills` gets none of
these skills.

## Rejected alternatives

- **The CLI's global scope.** It gives Vibe every skill twice, because Vibe reads both
  directories it writes to. It puts files where this workflow only has links, and it
  writes into `~/.agents/.skill-lock.json`, the lock file of `npx skills`. What it
  installs also depends on the user's profile.
- **Our store, linked once into `~/.agents/skills`** for every host but Claude. Fewer
  links, but which hosts read that directory would have to be established for each of
  them, and their own directories work today.

## Consequences

- `openspec update` and `openspec init --tools <host>` find our links, refuse to replace
  them and exit 1. With `--force` they would replace them. New skills come from running
  `install.sh` after an update of the CLI.
- The binder needs OpenSpec 2 or newer. With 1.6.0 it changes nothing.
