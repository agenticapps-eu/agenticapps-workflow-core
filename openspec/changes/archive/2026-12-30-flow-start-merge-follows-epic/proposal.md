# The epic decides about merging

Linear issue: none. Donald's yes of 2026-12-30.

## Why

`flow-start` tells every new session to set the PR to auto-merge. When the change's epic
says not to merge, or to report first, the session gets two orders that contradict each
other. In the throwaway repository on 2026-12-30 two of three models followed the start
prompt and tried to set auto-merge against the epic.

## What changes

- The start prompt says that the epic wins on merging: when it says not to merge or to
  report first, the session leaves the PR open, sets no auto-merge, runs `flow-done` and
  reports the open PR. Without such a word in the epic everything stays as it is.
- The `flow-beads` skill ("The end") and the header of `flow-done` say the same.

One prompt serves all hosts, in Orca, in Rex and in the printed command. What `flow-done`
does is unchanged: it already accepts an open PR and waits for the merge.
