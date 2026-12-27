# Beads finds a flow store without `BEADS_DIR`

Linear issue: none. Donald asked on 2026-12-27 whether `.beads/` could be in the
repositories, hidden by a machine-wide git ignore rule.

## Why

Flow keeps Beads stores in `~/.beads-stores`, so that nothing of Beads shows up
in a repository others work in. The price: a tool that calls `bd` without
`BEADS_DIR` finds nothing. The Beads panel for Orca had to be patched for that.

bd follows a file `.beads/redirect` that holds the path of a store. Measured
2026-12-27 with bd 1.3.4 on a copy of a real store, `.beads` ignored by git:

- `bd` without `BEADS_DIR` reads and writes that store from the main checkout,
  from a directory in it and from a linked worktree.
- `git status` stays clean in both.
- `git clean -fdx` removes the pointer and leaves the store.
- With `BEADS_DIR` set, `bd` works as before.

## What changes

- `flow-store-link` writes that pointer into the main checkouts of repositories
  with a store, checks it and removes it.
- The skill allows this one file under `.beads/`.

Stores stay where they are. No other flow script changes its behaviour.
