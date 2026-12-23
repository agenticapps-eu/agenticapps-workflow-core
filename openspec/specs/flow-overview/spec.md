# flow-overview Specification

## Purpose
The panel beside an agent's pane in Rex: what the session works on, its state and
its limits, filled by the flow hooks and the status line.
## Requirements
### Requirement: `flow-overview` never disturbs its caller

`flow-overview` SHALL have the verbs `hook <start|prompt|stop>
--host <claude|codex>`, `statusline` and `toggle`. It SHALL print nothing and
exit 0 whatever happens. Without `rex`, `jq` or `perl`, or without a pane to
show, it SHALL do nothing. `hook` and `statusline` SHALL return before any call
to Rex, bd or git, which a detached worker makes. The worker SHALL end after the
first failed Rex call, except for one retry when the panel is not there yet, and
at the latest after 8 s, with every process it started. The prompt text SHALL NOT be written to a file, an argument or an
environment variable.

#### Scenario: Outside Rex

- **WHEN** any verb runs without `REX_BLOCK`
- **THEN** it prints nothing, calls no Rex and exits 0

#### Scenario: Rex hangs

- **WHEN** a hook runs and every Rex call hangs
- **THEN** the hook returns at once with exit 0
- **AND** no process it started is left after 9 s

#### Scenario: The plugin is not installed

- **WHEN** Rex does not know the block type
- **THEN** the hook prints nothing and exits 0, and the worker stops after the
  failed call

### Requirement: Only the agent in the pane fills the panel

`hook` and `statusline` SHALL act for the nearest `claude` or `codex` ancestor,
only when it has a controlling terminal and no other agent above it, and SHALL
use `REX_BLOCK` as its pane. When that ancestor is Codex's background daemon,
they SHALL instead use the pane of the one `codex` process that has a terminal,
no agent above it and the payload's `cwd`, read from its environment and checked;
with none or several they SHALL do nothing.

#### Scenario: A reviewer started by the session

- **WHEN** a Codex process started inside a Claude pane, with or without a
  terminal of its own, runs its hooks with the pane's `REX_BLOCK`
- **THEN** the panel SHALL NOT change

#### Scenario: Codex hooks run in the daemon

- **WHEN** the hook runs under the daemon with another pane's `REX_BLOCK`
- **THEN** the panel beside the client's pane is filled, and the other pane's is
  not

#### Scenario: Two Codex clients in one directory

- **WHEN** two clients have the payload's `cwd`
- **THEN** no panel opens or changes

### Requirement: A session start opens the panel, and nothing else does

A `start` event whose source is not `compact` SHALL open the panel to the right of
the agent pane at 30 percent without taking the focus, or reuse the pane's
existing panel, and SHALL clear every field it does not set. `prompt`, `stop`,
`statusline` and a `compact` start SHALL fill an existing panel and SHALL NOT open
one; an event that finds none SHALL try once more after a second. The panel SHALL
close when its agent pane closes.

#### Scenario: A new session

- **WHEN** a session starts in a Rex pane without a panel
- **THEN** one panel opens beside it and shows agent, repository, branch and
  directory

#### Scenario: A session after /clear

- **WHEN** a session starts in a pane whose panel shows an earlier session
- **THEN** no second panel opens and no value of the earlier session remains

#### Scenario: A closed panel stays closed

- **WHEN** the panel was closed and a prompt is submitted
- **THEN** no panel opens

#### Scenario: Two starts at once

- **WHEN** two `start` events for one pane run at the same time
- **THEN** one panel exists

#### Scenario: Another pane has the focus

- **WHEN** a session starts in a pane that is not focused
- **THEN** the panel opens beside the session's pane, and the focus stays

### Requirement: The newest event wins

Each write SHALL carry the time of its event. The panel SHALL ignore a field that
is older than the value it holds, also when that value is empty.

#### Scenario: A slow prompt worker

- **WHEN** the write of a prompt arrives after the write of the stop that
  followed it
- **THEN** the panel still shows `idle`

#### Scenario: A worker of the previous session

- **WHEN** a write from before `/clear` arrives after the new session's start
- **THEN** none of its values appear

### Requirement: The panel shows the session's repository, change and beads

The hooks SHALL set agent, repository, branch, directory, remote as `owner/name`,
and the number of changed files. They SHALL set the open change of the branch,
found by the rule `flow-session-start` uses, and the number of other open ones
without `archive`, and the progress of its `tasks.md` in the worktree's root with
the first open task. In a repository with a store they SHALL set how many beads
are ready and done. A value that is not there SHALL be sent empty. A remote whose
last two path segments are not plain names SHALL be sent empty. The panel SHALL
open in a repository without a store, without beads, and outside a repository,
with agent, directory and state.

#### Scenario: A change with a store

- **WHEN** a session starts on the branch of an open change whose epic has two
  ready and three closed beads, with one other open epic
- **THEN** the panel shows the change, one other, `2 ready` and `3 done`

#### Scenario: A remote with a credential

- **WHEN** the origin URL is `https://user:token@host/owner/name.git`
- **THEN** the panel shows `owner/name`, and the rest of the URL appears in no
  Rex call

#### Scenario: The branch changes

- **WHEN** the agent switches from a change's branch to `main` and a prompt is
  submitted
- **THEN** the panel shows neither the change nor its plan

#### Scenario: Only archived changes

- **WHEN** `openspec/changes` holds nothing but `archive`
- **THEN** the panel shows no open change

### Requirement: The panel shows whether the agent works

`prompt` SHALL set the state `working`; `stop` and a `start` that is not a
compaction SHALL set `idle`. Each SHALL set the time of the change.

#### Scenario: A turn

- **WHEN** a prompt is submitted and the turn ends
- **THEN** the panel shows `working` and then `idle`

### Requirement: No value reaches the terminal as a control sequence

Every value SHALL be stripped of C0 and C1 control characters, except newlines in
`decisions`, `plan` and `live`, and then cut to 2000 characters.

#### Scenario: An escape sequence in a task

- **WHEN** the first open task holds ESC and U+009B
- **THEN** the value sent to Rex holds neither

### Requirement: A key opens and closes the panel

`toggle` SHALL close the panel when `REX_BLOCK` names a panel or a pane that has
one, and SHALL otherwise open one. A reopened panel SHALL show the pane's last
values.

#### Scenario: Close and reopen

- **WHEN** `toggle` runs twice for an agent pane with a panel
- **THEN** the panel closes, then opens with the values it had

#### Scenario: The panel has the focus

- **WHEN** `toggle` runs with the panel's own block id
- **THEN** the panel closes

### Requirement: One binder installs and removes script and plugin

`bind-flow-overview.sh` SHALL publish `flow-overview` through the shared installer
and SHALL install the plugin to `~/.config/rex/plugins/agent-overview/init.lua`,
atomically and through a symlink, after backing up a file that differs. Without
`rex` on PATH it SHALL say so, leave the plugin out and exit 0. It SHALL NOT write Rex's `init.lua` and SHALL print the declaration when that
file lacks it. `--check` SHALL report script, plugin and declaration as present,
missing or different and write nothing. `--remove` SHALL delete the script, and
the plugin only when it carries this workflow's marker, and SHALL name the lines
to take out of `init.lua`.

#### Scenario: Rex is missing

- **WHEN** the binder runs without `rex` on PATH
- **THEN** it says the plugin is left out, writes no plugin and exits 0

#### Scenario: Install twice, then remove

- **WHEN** the binder runs twice over a differing file and then with `--remove`
- **THEN** one backup exists, the second run changes nothing, and the plugin and
  the published `flow-overview` are gone

#### Scenario: A foreign plugin file

- **WHEN** `--remove` finds a file without the marker
- **THEN** it leaves the file and says so

#### Scenario: Check

- **WHEN** `--check` runs on a machine without any of the three
- **THEN** it reports each as missing and no file changes

### Requirement: Context, limit and live lines come from what the host offers

For Claude Code, `statusline` SHALL set context and weekly limit from the status
JSON, and `statusline` and the hooks SHALL set the mods' status
lines, without `session-panel` and those older than three hours. For Codex, the hooks SHALL
set context and weekly limit from the last `token_count` event of the transcript
the payload names that has usage, read from its last 256 KiB and only from a
regular file. A source of another shape SHALL leave the field unchanged; no status
lines SHALL clear it. A session id that is not
`[A-Za-z0-9_-]{1,80}` SHALL NOT become part of a path.

#### Scenario: The status line runs

- **WHEN** `statusline` reads a context use of 17 percent and a weekly use of 42
- **THEN** the panel shows both, and `statusline` prints nothing

#### Scenario: Limits are absent

- **WHEN** the status JSON has no `rate_limits`
- **THEN** context is set and the weekly limit is not sent

#### Scenario: Codex

- **WHEN** a Codex turn ends and the transcript's last `token_count` names 40 000
  of 400 000 tokens
- **THEN** the panel shows 10 percent

#### Scenario: Old and own status lines

- **WHEN** the session's status directory holds a fresh line, one from four hours
  ago and `session-panel.txt`
- **THEN** only the fresh line is sent

### Requirement: Decisions come from where the workflow records them

For the open change of the session's branch, the hooks SHALL set the decisions, one
per line and each cut to 200 characters, for Claude Code and Codex alike, in this
order:

1. **Design.** Headings of level two to four in the change's `design.md` that start
   with `D<n>` or `Decision <n>`, in file order, shown as `D<n> <text>` without the
   separator between them.
2. **Records.** `*.md` files directly in `adrs/`, `docs/adr/` and `docs/decisions/`,
   without `README.md`, that exist and were added, committed or not, since the merge
   base with the remote's default branch, by path: their first level-one heading.
3. **Beads.** The epic and its children, by `updated_at`, then id, oldest first.
   From each note line, the text after its first `Decision` or `Decisions`, spelled
   so, as a whole word, with an optional remark in parentheses and a colon. A closed
   bead of type `decision` without such a line gives `<title>: <close reason>`, or
   the title alone.

Headings inside a fenced code block or front matter, and empty texts, SHALL NOT
count. Only the last eight SHALL be sent. Without an open change, or without
decisions, the field SHALL be sent empty. A source that is missing, fails or hangs
SHALL NOT keep the others from being sent. Only a regular file SHALL be read, and
only when neither it nor a directory between it and the worktree's root is a
symbolic link.

#### Scenario: All three sources

- **WHEN** a session starts on the branch of a change whose `design.md` has the
  heading `### D1 - Use a queue`, with a new record titled `ADR-0002: Queue`, and a
  bead of its epic with the note `Decision (Donald): keep one queue`
- **THEN** the panel shows `D1 Use a queue`, `ADR-0002: Queue` and `keep one queue`,
  in this order, for Claude Code and for Codex

#### Scenario: More than eight

- **WHEN** the sources hold ten decisions
- **THEN** the last eight are shown

#### Scenario: How notes are written

- **WHEN** notes hold `Path x. Decisions (Ann, 4 Dec): use (a): not b`,
  `a decision: none` and `Decision:`
- **THEN** only `use (a): not b` is shown

#### Scenario: How headings are written

- **WHEN** `design.md` has `## D1. One`, `### D2: Two`, `### Decision 3: Three`, a
  `## D4 - Four` inside a code fence and `## Risks`
- **THEN** `D1 One`, `D2 Two` and `D3 Three` are shown

#### Scenario: Records from main

- **WHEN** the default branch gained a record that was merged into the branch, or a
  record that was there before is edited
- **THEN** neither is shown

#### Scenario: No remote default branch

- **WHEN** the repository has no remote default branch
- **THEN** no record is shown, and the other decisions are

#### Scenario: A link out of the repository

- **WHEN** `design.md`, or the directory of a record, is a symbolic link
- **THEN** nothing is read through it

#### Scenario: On main

- **WHEN** the agent switches from a change's branch to `main` and a prompt is
  submitted
- **THEN** the panel shows no decisions

#### Scenario: Beads fail or hang

- **WHEN** `bd` fails, or does not return
- **THEN** the decisions of `design.md` and the new records are shown

#### Scenario: Decision beads

- **WHEN** the epic has a closed bead of type `decision` titled `Queue?` with the
  close reason `yes, one`, and an open one
- **THEN** `Queue?: yes, one` is shown and the open one is not

