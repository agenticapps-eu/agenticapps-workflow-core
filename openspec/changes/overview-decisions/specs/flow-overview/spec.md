## RENAMED Requirements

- FROM: `### Requirement: Context, limit, decisions and live lines come from what the host offers`
- TO: `### Requirement: Context, limit and live lines come from what the host offers`

## MODIFIED Requirements

### Requirement: Context, limit and live lines come from what the host offers

For Claude Code, `statusline` SHALL set context and weekly limit from the status
JSON. The hooks and `statusline` SHALL set the mods' status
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

## ADDED Requirements

### Requirement: Decisions come from where the workflow records them

For the open change of the session's branch, the hooks SHALL set the decisions, one
per line and each cut to 200 characters, for Claude Code and Codex alike, from in
this order:

1. the change's `design.md`: headings that start with `D<n>` or `Decision <n>`
2. decision records in `docs/decisions/`, `docs/adr/` and `adrs/` that were added,
   committed or not, since the branch left the remote's default branch: their first
   heading
3. the change's epic and its children, by the time of their last change: each note
   line from `Decision:` or `Decisions:` on, with or without a remark in parentheses
   before the colon; and each closed bead of type `decision`, title and close reason

Only the last eight SHALL be sent. Without an open change, or without decisions, the
field SHALL be sent empty. A source that is missing or fails SHALL NOT keep the
others from being sent. A file that is a symbolic link SHALL NOT be read.

#### Scenario: All three sources

- **WHEN** a session starts on the branch of a change whose `design.md` has the
  heading `### D1 - Use a queue`, with a new record titled `ADR-0002: Queue`, and a
  bead of its epic with the note `Decision (Donald): keep one queue`
- **THEN** the panel shows `D1 Use a queue`, `ADR-0002: Queue` and `keep one queue`,
  in this order, for Claude Code and for Codex

#### Scenario: More than eight

- **WHEN** the sources hold ten decisions
- **THEN** the last eight are shown

#### Scenario: Records from main

- **WHEN** the default branch gained a record after the branch left it, or a record
  that was there before is edited
- **THEN** neither is shown

#### Scenario: On main

- **WHEN** the agent switches from a change's branch to `main` and a prompt is
  submitted
- **THEN** the panel shows no decisions

#### Scenario: Beads fail

- **WHEN** `bd` fails
- **THEN** the decisions of `design.md` and the new records are shown

#### Scenario: An open question

- **WHEN** a bead of type `decision` is still open
- **THEN** it is not shown as a decision
