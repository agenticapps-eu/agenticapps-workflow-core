## ADDED Requirements

### Requirement: The worktree of a merged change goes without a further command

Once a change is merged and `flow-done` has recorded that, its worktree SHALL be
removed after the session named in the record has ended, without another `flow-start`:
within minutes while the process below runs, else when the next session ends.
After a merge `flow-done` SHALL leave a process behind that looks every minute, for
up to 180 minutes, and the background process that waited for the merge SHALL do the
same. `flow-start --new-session` SHALL clean up after it started the session. The
SessionEnd hook in an Orca chat SHALL clean up for up to five minutes, except with
`reason: clear`. A clean-up that fails or hangs SHALL NOT change the output, the exit
code or the duration of these commands.

#### Scenario: A new session in Orca

- **WHEN** `flow-start --new-session` starts a session in Orca and a merged record
  names a session that is gone
- **THEN** that record's worktree and the record SHALL be removed

#### Scenario: A new session in Rex

- **WHEN** `flow-start --new-session` starts a session in Rex and a merged record
  names a session that is gone
- **THEN** that record's worktree and the record SHALL be removed

#### Scenario: The worker's session is closed after the merge

- **WHEN** `flow-done` finds the PR merged while its session is open, and the
  session is closed later
- **THEN** the worktree SHALL stay while the session is open and be removed after
  it, without another `flow-start`

#### Scenario: The merge comes in the background

- **WHEN** the background process of `flow-done` finds the PR merged
- **THEN** the worktree SHALL be removed once the session is gone

#### Scenario: Another chat's process ends

- **WHEN** SessionEnd arrives in an Orca chat and a merged record names another
  session that is gone
- **THEN** that record's worktree SHALL be removed and no lock released

#### Scenario: A chat is cleared

- **WHEN** SessionEnd arrives in an Orca chat with `reason: clear`
- **THEN** nothing SHALL be removed

#### Scenario: The session outlives the process

- **WHEN** the 180 minutes are over and the session is still open
- **THEN** the process SHALL end, and the worktree and the record SHALL stay

#### Scenario: The clean-up fails

- **WHEN** `flow-cleanup` fails or hangs
- **THEN** `flow-start` and `flow-done` SHALL end as they do without it

### Requirement: An unattended clean-up keeps what may be in use

`flow-cleanup --gone`, and `--wait` which implies it, SHALL remove only what belongs
to a merged record that names a session which is gone; the caller's own record is no
exception. In every mode `flow-cleanup` SHALL keep the worktree, the database and the
record when the worktree has uncommitted work, when its state cannot be read, when a
commit is not on the remote branch, or when a lock names the worktree. Without a
remote branch only the commit that `flow-done` recorded as pushed SHALL count as
pushed. When the worktree cannot be removed, the record SHALL stay. The last check
and the removal SHALL happen under the repository's mutex, and `flow-start` SHALL
write no lock when it finds the worktree gone under it.

#### Scenario: The caller's own open session

- **WHEN** `flow-cleanup --gone` runs in a session whose own record is merged, from
  another directory
- **THEN** its worktree SHALL stay

#### Scenario: A record without a session

- **WHEN** `flow-cleanup --gone` finds a merged record that names no session
- **THEN** its worktree SHALL stay

#### Scenario: Orca gives no answer

- **WHEN** Orca does not answer, or not in full, and the record names an Orca session
- **THEN** the worktree SHALL stay

#### Scenario: A change is taken up while its worktree is removed

- **WHEN** the worktree goes between the first look of `flow-start` and its mutex
- **THEN** `flow-start` SHALL exit 1 without a lock and say that it can be run again

#### Scenario: The remote branch is gone

- **WHEN** the remote branch no longer exists and the worktree has a commit after
  the one `flow-done` recorded
- **THEN** the worktree SHALL stay

#### Scenario: The change was taken up again

- **WHEN** a lock names the worktree of a merged record
- **THEN** the worktree SHALL stay

#### Scenario: The removal fails

- **WHEN** `wt` does not remove the worktree
- **THEN** the record SHALL stay and the next clean-up SHALL try again
