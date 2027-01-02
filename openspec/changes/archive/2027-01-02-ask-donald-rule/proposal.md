# Whoever needs something from the user does not end the turn with prose alone

Linear issue: none. Donald's order of 2027-01-02.

## Why

A session that ends its turn with a question in its last paragraph counts as done.
Whoever looks at the list of sessions cannot see that it waits for an answer. The
workflow says nothing about it.

## What changes

- `agentic-apps-workflow` 4.9.0 -> 4.10.0: a short section *When you need something
  from the user*. A session asks with a question tool, a bot keeps its item on
  "needs you", and a run without such a tool ends with the request and does not
  report itself as done.
- New capability `user-requests` with the matching requirement.

## Not in scope

- A gate, a hook or a script that detects open questions.
- `flow-beads`: its rules for `needs-decision` stay as they are.
