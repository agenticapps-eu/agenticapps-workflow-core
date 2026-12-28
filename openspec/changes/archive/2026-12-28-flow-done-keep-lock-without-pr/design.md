# Design: flow-done-keep-lock-without-pr

## D1. The query moves, nothing is rolled back

The one `gh pr view` call moves up, in front of the release. Restoring the lock
after a failed query was the alternative: it leaves a gap in which another
session can take the change, and an interrupted run would still lose the lock.

The query stays behind the check for unpushed work and behind `--blocked`. A
paused change needs no PR, so `--blocked` never asks GitHub.

## D2. Telling the two failures apart

`gh` exits 1 for both. Only its text differs, measured with gh 2.103.3:

- no PR: `no pull requests found for branch "<branch>"`
- bad login: `HTTP 401: Bad credentials ...`
- no network: `Post "https://api.github.com/graphql": ... connection refused`

Only the first text counts as "no PR". Everything else, also a text `gh` changes
later, is "could not ask GitHub" and is shown without control
characters, five lines and 600 bytes at most. So is an answer without a number and a state. A wrong guess costs a less
exact message, never the lock.

## D3. The message is true on a second run

After a first `flow-done` the lock is gone and only the done record is left. If
`gh` fails on a later run, the message does not claim a lock.

## D4. Left as it is

- A PR closed without a merge still releases the lock, exit 4: the order keeps
  the behaviour for every PR that exists.
- The background process still ends with a line in its log when `gh` fails on its
  last question. It holds no lock and writes no record at that point.
