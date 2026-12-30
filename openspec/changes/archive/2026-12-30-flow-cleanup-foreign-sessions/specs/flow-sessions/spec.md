## ADDED Requirements

### Requirement: A clean-up keeps a worktree with an open session

In every mode `flow-cleanup` SHALL keep the worktree, its containers, the database and
the record while a chat or connected terminal of Orca or a pane of Rex has its directory
in that worktree, whether or not a lock or record names it. It SHALL find that out
before it stops, removes or drops anything, and again before each removal that follows
another one. The session that the record names SHALL be judged by the other requirements
alone, and with `--session-end` the calling session SHALL NOT count; every other session
SHALL. When Orca or Rex is missing, fails, takes longer than ten seconds, answers only in
part or names a session whose directory cannot be told, `flow-cleanup` SHALL remove
nothing and say which one it was. A directory SHALL be compared with symbolic links
resolved, and a workspace that Orca names without a path SHALL be looked up in its list of
workspaces. `rex` SHALL also be
found inside the installed app when it is not on PATH.

#### Scenario: A session opened without flow-start

- **WHEN** the session of a merged record is gone and another Orca chat, Orca terminal
  or Rex pane is open in its worktree or a directory below it
- **THEN** the worktree, its containers, its database and the record SHALL stay

#### Scenario: That session ends

- **WHEN** `flow-cleanup --wait` runs and the last session in the worktree ends
- **THEN** the worktree and the record SHALL be removed

#### Scenario: A session elsewhere

- **WHEN** sessions are open only in other directories, one of which begins with the
  worktree's path
- **THEN** the worktree SHALL be removed

#### Scenario: A shell in the worktree runs a program elsewhere

- **WHEN** the shell of a Rex pane is in the worktree and its foreground program is not
- **THEN** the worktree SHALL stay

#### Scenario: One of the two does not answer

- **WHEN** the record names a session of one app that is gone, and the other app does not
  answer, or names a session without saying where it is
- **THEN** the worktree SHALL stay

#### Scenario: The same directory by another path

- **WHEN** Orca names the worktree by a path with a symbolic link in it, or the session's
  workspace is a folder that Orca lists with the worktree's path
- **THEN** the worktree SHALL stay

#### Scenario: The recorded session and another one

- **WHEN** the caller is the session of the record, has left the worktree, and another
  session is open in it
- **THEN** the worktree SHALL stay

#### Scenario: rex is only in the app

- **WHEN** `rex` is not on PATH and the installed app has it
- **THEN** `flow-cleanup` SHALL ask that one

#### Scenario: The last session ends in Rex

- **WHEN** `flow-cleanup --session-end` runs in a Rex pane in the worktree, and the
  session of the record is gone
- **THEN** the worktree SHALL be removed

#### Scenario: Another session remains when one ends in Rex

- **WHEN** `flow-cleanup --session-end` runs in a Rex pane in the worktree and another
  session is open there
- **THEN** the worktree SHALL stay

## MODIFIED Requirements

### Requirement: The worktree of a merged change goes without a further command

Once a change is merged and `flow-done` has recorded that, its worktree SHALL be
removed after the session named in the record has ended and no other session is open
in it, without another `flow-start`: within minutes while the process below runs, else
when the next session ends. This holds while Orca and Rex answer, as they do in the
scenarios below.
After a merge `flow-done` SHALL leave a process behind that looks every minute, for
up to 180 minutes, and the background process that waited for the merge SHALL do the
same. `flow-start` SHALL clean up after it started a session or took the change. The
SessionEnd hook in an Orca chat SHALL clean up for up to five minutes, except with
`reason: clear`. A clean-up that fails or hangs SHALL NOT change the output, the exit
code or the duration of these commands.

#### Scenario: A new session in Orca

- **WHEN** `flow-start --new-session` starts a session in Orca and a merged record
  names a session that is gone, with no other session open in its worktree
- **THEN** that record's worktree and the record SHALL be removed

#### Scenario: A new session in Rex

- **WHEN** `flow-start --new-session` starts a session in Rex and a merged record
  names a session that is gone, with no other session open in its worktree
- **THEN** that record's worktree and the record SHALL be removed

#### Scenario: The worker's session is closed after the merge

- **WHEN** `flow-done` finds the PR merged while its session is open, and the
  session is closed later, with no other session open in the worktree
- **THEN** the worktree SHALL stay while the session is open and be removed after
  it, without another `flow-start`

#### Scenario: The merge comes in the background

- **WHEN** the background process of `flow-done` finds the PR merged
- **THEN** the worktree SHALL be removed once the session is gone and no other is open in it

#### Scenario: Another chat's process ends

- **WHEN** SessionEnd arrives in an Orca chat and a merged record names another
  session that is gone, with no other session open in its worktree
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
