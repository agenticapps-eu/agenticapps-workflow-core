# flow-start does not hang on Rex and does not lose a live session

Linear issue: none. Donald's order of 2026-12-28 on two findings of earlier
reviews.

## Why

- `flow-panes` asks Rex without a deadline, so a hanging Rex blocks `flow-start`.
  When Rex fails, its sessions are not listed and the limit counts too few.
- `FLOW_MAX_SESSIONS=abc` ends in a bash error and the message "the limit is abc".
- The test "taken meanwhile" fails now and then under load. The cause is in the
  scripts: `live_blocks | grep -q` under `pipefail`. When `grep` leaves at the
  first match before the list is written out, the writer dies of SIGPIPE and the
  match counts as a miss. `flow-start` then takes a change another live session
  holds. The same pattern makes `flow-next` drop the lock of a live session,
  `flow-panes` leave it out and `flow-cleanup` take it for ended, which removes
  its worktree when that is clean and pushed.

## What changes

- Every script finds a live session in the list however long the list is and
  however busy the machine.
- `flow-panes` asks Rex once, with the ten seconds the other questions have. Does
  Rex not answer, it lists the Rex sessions from their locks.
- `flow-start` gives every question to Rex a deadline. It starts no session in a
  Rex that does not answer, and says so.
- `flow-start` refuses a `FLOW_MAX_SESSIONS` that is no whole number, with exit 2.

Not changed: `flow-done` and the limit itself.
