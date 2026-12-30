# The workflow skills say what the tooling does

Linear issue: none. Donald's order of 2026-12-30, from the prompt audit of that day.

## Why

`openspec-change-review` tells the agent to build the prompt, call the reviewer and
write `REVIEWS.md` by hand. `run-plan-review.sh` does all three, and only its file
carries the trailer the gate reads. A record written by the skill's steps is one the
gate reports as unverifiable.

`agentic-apps-workflow` spends two paragraphs on how rules came about, and does not
say that a design from `brainstorming` belongs in the change. That skill saves to
`docs/superpowers/specs/` by default.

## What changes

- `openspec-change-review` 2.1.0 -> 2.2.0: the handmade steps give way to one call of
  `run-plan-review.sh`. The skill says where the resolution goes: above the trailer,
  because the gate accepts the trailer only as the last content.
- `agentic-apps-workflow` 4.6.0 -> 4.7.0: the paragraphs on unprefixed names and on the
  two gates without a skill keep only their rule. The section that overrides
  installed skills' defaults sends designs to `openspec/changes/<id>/`.

## Not in scope

- The rule of one reviewer of another vendor, its order, and every gate.
- `run-plan-review.sh`, `reviewer-cli.sh` and the gate script.
- The canonical block of spec section 11, and the upstream skills themselves.
