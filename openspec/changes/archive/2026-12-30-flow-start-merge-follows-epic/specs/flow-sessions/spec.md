## ADDED Requirements

### Requirement: The epic decides about merging

The task that `flow-start --new-session` gives a session SHALL tell it to set the PR of the
archived change to auto-merge and then to run `flow-done`. It SHALL also say that the epic
wins when it says not to merge or to report first: the session then leaves the PR open,
sets no auto-merge, runs `flow-done` all the same and reports the open PR. The text SHALL
be the same for every host, in Orca, in Rex and in the command printed without Rex. The
`flow-beads` skill and the header of `flow-done` SHALL NOT ask for auto-merge without
this exception.

#### Scenario: A session is started

- **WHEN** `flow-start --new-session <change>` starts a session or prints its command
- **THEN** its task SHALL name auto-merge as the normal end
- **AND** SHALL say that the epic wins when it says not to merge, and also when it says to
  report first, and that the PR then stays open and is reported

#### Scenario: The epic says not to merge

- **WHEN** the session has archived its change, its PR is open without auto-merge and it
  runs `flow-done`
- **THEN** `flow-done` SHALL release the lock, leave the epic open and wait for the merge,
  as it does for any open PR
