# flow-kanban-data: one script that says where all agent work stands

Linear issue: none. Donald's order of 2027-01-02.

## Why

Donald's agent work is spread over Orca sessions, bot items, Beads stores, OpenSpec changes
and pull requests. No single place shows what runs and what needs him. A board in Orca shall
show it without anyone maintaining cards. This change builds the data under it. The board
itself is the next change and calls only this script.

## What changes

- New script `flow-kanban-data` in `reference-implementations/flow/`. It reads every source,
  joins what belongs together into one card per unit of work, computes the column of each
  card and prints one JSON object.
- It only reads. It has no status of its own and changes none elsewhere.
- A source that fails or is slow is named in the output. The others stay visible.
- `repos.yaml` gets two optional keys: `group` and `kanban: no`, which leaves a store out.

Not in this change: the board, Notion as a source, and any action on a card. Nothing is
installed by this change; `install.sh` publishes the script with the other flow scripts
the next time Donald runs it.
