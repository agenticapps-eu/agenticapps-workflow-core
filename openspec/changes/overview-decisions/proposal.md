# Proposal: overview-decisions

## Why

The overview panel takes its decisions from the private store of the
`session-panel` mod in claude-mods. Donald wants that mod gone (2026-12-23); the
panel's Decisions section would then stay empty. The store is also a poor source:
it exists only for Claude Code, it is another plugin's private file, and in the
session that built the panel 28 of its 46 entries were old decision records that a
`git pull` had brought in.

The workflow already has places for decisions: Beads notes, the change's
`design.md` and the decision records. The panel should show those.

## What changes

- The hooks read the decisions of the session's change from its `design.md`, from
  decision records new on the branch and from its epic's beads, for Claude Code
  and Codex alike.
- `flow-overview` no longer reads the `session-panel` store.
- Without a change (on `main`, say) no decisions are shown.

## Impact

- Spec: `flow-overview`. Code: `reference-implementations/flow-overview/flow-overview`
  and its tests. The Rex plugin, the hooks and the installer do not change.
- Lost: decisions that were made only in the chat and written down nowhere.
- Not part of this change: turning the mod off, which Donald does in his Claude
  settings once this is installed.
- Linear issue: none.
