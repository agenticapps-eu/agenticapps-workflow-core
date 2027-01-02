# ADR-0046: The board's state is computed by one script, and nothing keeps it

**Status:** Accepted
**Date:** 2027-01-02
**Linear:** -
**Change:** `flow-kanban-data`

## Context

Donald wants one board that shows all agent work, with what needs him first. The state is
already in Orca, Beads, OpenSpec and GitHub. Orca has a workspace board of its own, but
every workspace on it stands on "in progress", because nobody moves the cards.

## Decision

`flow-kanban-data` reads the sources at every run and computes cards and columns. No card
has a stored column, and no card can be moved. A card is an epic, a bot item, a PR or a
session together with what belongs to it. The script is written in Node, not in bash like
the other flow scripts, because the join is a graph that has to be tested without any CLI.

It does not call `flow-next`, although that lists the ready changes: `flow-next` deletes
locks of sessions that are gone.

## Rejected alternatives

- **Orca's workspace board, or a status field of our own.** Someone would have to keep it,
  and the other sources would still say something else.
- **One card per task.** A single large store has more open tasks than the board has room.
- **A model that decides whether an answer asks something.** It costs money and seconds at
  every run and sends chat text out. A word rule that says "presumably" is enough, since a
  wrong guess can be dismissed.

## Consequences

- A wrong column is fixed in its source or in the rule, never on the board.
- The script depends on the JSON of `orca`, `bd` and `gh`. When one changes, its source is
  reported as failed and the rest stays.
- A new source, such as Notion, is a new reader and a new kind of card, not a new format.
