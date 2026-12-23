## REMOVED Requirements

### Requirement: Context, limit, decisions and live lines come from what the host offers

**Reason**: Decisions no longer come from the store of the `session-panel` mod, so its
scenario about that store's format goes too.
**Migration**: The two requirements below replace it.

## ADDED Requirements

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
