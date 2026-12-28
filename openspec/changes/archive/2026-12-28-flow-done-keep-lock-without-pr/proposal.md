# flow-done keeps the lock while there is no PR

Linear issue: none. Donald's order of 2026-12-28.

## Why

`flow-done` writes the done record and removes the lock, and only then asks
GitHub for the PR. Without a PR it ends with "open it first", exit 1. By then the
change is unlocked and recorded as done, although its work is open: another
session can take it up. The same happens when `gh` fails for another reason, such
as no network or an expired login.

## What changes

- `flow-done` asks for the PR before it touches the lock or the done record. No
  answer: both stay as they are, exit 1.
- The message says that the lock is kept, and tells "no PR" from "GitHub could
  not be asked", with the error of `gh`.

`--blocked`, `--no-wait`, the background process and a second run after the merge
behave as before. So does a PR that was closed without a merge.
