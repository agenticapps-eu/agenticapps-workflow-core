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

`design.md` in file order, then new records by path, then beads by `updated_at` and
id, oldest first. The panel shows the last eight, as before, so late decisions push
out early ones. Each is cut to 200 characters, so eight fit into the 2000 characters
a value may have. Notes carry no time of their own: a later note on an old bead moves
its old decision to the end. Accepted; bd offers nothing better.

## D3 - What counts in a note

From the first `Decision` or `Decisions`, with an optional remark in parentheses and
a colon, to the end of that line. Case matters: "a decision: …" in running text is
not a record. The remark is dropped; it names a person or a date.

## D4 - Decision records: only new files

Added since the merge base with `origin/HEAD`, or `origin/main` when that is not set.
After a merge from the default branch the base moves with it, so its records do not
count. `git diff --no-renames -z`, plus untracked files. Edited records are left out:
a merged record is append-only here.

## D5 - bd in one bounded step

All bd calls move into one child process with its own, earlier deadline (6 of the
worker's 8 s), through the existing `by_deadline`. When it hangs, the panel gets
everything else, without beads. For a change with an epic, one call with `--all` lists
all children and gives the count of closed ones, the notes and the decision beads,
in place of the call that only counted. The epic's own notes come with the epic list
that is read anyway. The two calls after the epic list run at
the same time: with 774 beads and other agents at work each takes about a second, and
one after the other they came close to the deadline. Without an epic, `bd count` counts
the closed ones. When the deadline still passes, the beads line is empty until the next
prompt. Checked on the real store: `--all` is needed for closed beads,
the fields are `issue_type`, `updated_at` and `close_reason`. The test stub gets them.

## D6 - Archived changes

After `openspec archive` the design is no longer under `openspec/changes/<id>` and
its decisions leave the panel, like the plan. With a store, the epic is still open and
keeps the change: records and beads stay. Without one there is no open change any
more, so the section is empty. Looking into the archive was rejected: the work is over.

## Risks

- Text from notes and files reaches a terminal. It passes the existing cleaning in
  `send`, and links and other special files are not read.
- A `design.md` that uses other headings shows none of its decisions.
