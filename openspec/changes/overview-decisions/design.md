# Design: overview-decisions

## Context

`repo_fields` already finds the change of the branch, its epic and its directory,
in a detached worker with 8 s. `claude_fields` reads the mod's store. A sample of
Donald's largest store (774 beads) and of the `design.md` files on this machine
showed how decisions are written in practice:

- Notes: `Decision: …`, `Decision (D5): …`, `Decisions (Donald, 17 Dec): …`, at the
  start of a line or in the middle of one.
- Beads of type `decision`, whose title states the decision or asks the question
  that the close reason answers.
- Headings `### D1 - …`, `### D1. …`, `### D1: …`, `### D1 — …`, `### Decision 1: …`.

## D1 - Three sources, no model

The mod asks Haiku after every turn. Rejected: it costs a call per turn, starts a
second agent whose own hooks would have to be kept quiet, and repeats what the
workflow asks to be written down anyway. A decision that is recorded nowhere is
missing from the panel, which is a reason to record it.

## D2 - Order and number

`design.md` in file order, then new decision records by name, then beads by the
time they were last changed. The panel shows the last eight, as before, so late
decisions push out early ones. Each is cut to 200 characters, so eight fit into the
2000 characters a value may have.

## D3 - What counts in a note

From the first `Decision` or `Decisions`, with an optional remark in parentheses and
a colon, to the end of that line. Case matters: "a decision: …" in running text is
not a record. The remark is dropped; it names a person or a date.

## D4 - Decision records: only new files

Files added since the merge base with the remote's default branch, committed or not,
in `docs/decisions/`, `docs/adr/` and `adrs/`. Their first heading is shown. Edited
records are left out: a merged record is append-only here. Without a remote default
branch there is no base and no record is shown.

## D5 - One bd call less, not one more

For a change with an epic, the call that counted closed children now lists all
children and gives both the count and the notes. The epic's own notes come with the
epic list that is read anyway.

## D6 - Archived changes

After `openspec archive` the design is no longer under `openspec/changes/<id>` and
its decisions leave the panel; records and beads stay. Looking into the archive was
rejected: the plan leaves the panel at the same moment.

## Risks

- Text from notes and files reaches a terminal. It passes the existing cleaning in
  `send`, and a file that is a symbolic link is not read.
- A `design.md` that uses other headings shows none of its decisions.
