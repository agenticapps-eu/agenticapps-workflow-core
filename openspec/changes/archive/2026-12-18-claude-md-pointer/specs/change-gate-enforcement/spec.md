## MODIFIED Requirements

### Requirement: The gate fails a commit whose two instruction files differ

Where a repository carries both `AGENTS.md` and `CLAUDE.md`, the gate SHALL
compare them and SHALL fail the commit unless they are byte-identical **or the
staged `CLAUDE.md` is the pointer**. It SHALL also fail when either name is
unreadable, and when either is a symlink.

**The pointer is exactly the bytes `@AGENTS.md`, optionally followed by one
newline (`\n`), and nothing else.** No other content qualifies: not a second
line, not a comment, not leading whitespace, not a CRLF ending, not an import of
any other file. The pointer is accepted in `CLAUDE.md` only, and only while the staged
`AGENTS.md` is not itself the reverse pointer (`@CLAUDE.md`, optionally followed
by one newline). A reverse pointer in `AGENTS.md` fails the commit whatever
`CLAUDE.md` holds: paired with the pointer it is an import cycle in which no host
reads any instructions, and alone it is a file other hosts read as empty.

A pointer cannot diverge from `AGENTS.md`, because it carries no instructions:
Claude resolves the import and reads `AGENTS.md`, and every other host reads
`AGENTS.md` directly. So it keeps the guarantee this requirement exists for —
every host reads one text — while admitting the layout many team repositories
already carry and that the gate otherwise blocks on every commit. The match is
exact so that the exemption cannot grow into a second instruction file: one
added line makes it ordinary content again, and ordinary content must be
identical. The reverse direction fails because hosts other than Claude do not
resolve `@` imports and would read a file holding no instructions.

**The comparison SHALL read the staged index — blob and mode — and never the
working tree.** A pre-commit check that compares worktree files asserts
something other than what is about to be committed: an unstaged edit to one
name can make a genuinely divergent pair look equal, and an unstaged edit can
fail a commit whose staged content is fine. Both failure directions are worse
than no check, because both teach the operator that the check is noise.

**Where the repository is enrolled, both names SHALL be present.** The gate
SHALL fail a commit that stages the deletion of either one. Enrolment is the
existing predicate `agenticapps.workflow.enrolled` in the repository's local
git config, which the initializer writes and the floor already resolves — so
the check needs no new state to decide whether a repository ever had two names
to keep.

This is the only enforcement in this workflow that **blocks** besides
`openspec validate --all`, and it earns that by replacing a guarantee rather
than adding one. Until now the two names were the same inode, so divergence was
impossible by construction; two regular files make it possible, and a check that
merely reported would leave the fleet exactly where the previous synced-block
mechanism left it.

That precedent is the reason for the strength. Six "auto-synced" blocks lived in
fleet instruction files under a syncer that was retired on 2026-07-28; the blocks
went on declaring themselves auto-synced for months while nothing synced them,
and nothing reported it because nothing was looking. A writer without a blocking
check reproduces that outcome with a different marker.

Symlinks are rejected rather than resolved. A resolved link compares equal to
itself and would pass this check while reintroducing the arrangement the
initializer no longer produces.

#### Scenario: The two names have diverged

- **GIVEN** a repository where `AGENTS.md` and `CLAUDE.md` differ
- **AND** the staged `CLAUDE.md` is not the pointer
- **WHEN** a commit is attempted
- **THEN** the gate SHALL fail
- **AND** it SHALL name both files and report that they must be identical, or
  `CLAUDE.md` must be exactly the pointer

#### Scenario: CLAUDE.md is the pointer

- **GIVEN** a repository whose staged `CLAUDE.md` is exactly `@AGENTS.md`,
  with or without one trailing newline
- **AND** a staged `AGENTS.md` that is a regular, readable file
- **WHEN** a commit is attempted
- **THEN** the gate SHALL NOT fail on this check

#### Scenario: The pointer carries anything else

- **GIVEN** a staged `CLAUDE.md` that holds `@AGENTS.md` and any other byte —
  a second line, a comment, leading whitespace or a CRLF ending
- **AND** a staged `AGENTS.md` with different content
- **WHEN** a commit is attempted
- **THEN** the gate SHALL fail
- **AND** it SHALL report that the two names must be identical or `CLAUDE.md`
  must be exactly the pointer

#### Scenario: AGENTS.md imports CLAUDE.md

- **GIVEN** a staged `AGENTS.md` that is exactly `@CLAUDE.md`
- **AND** a staged `CLAUDE.md` with different content
- **WHEN** a commit is attempted
- **THEN** the gate SHALL fail, because hosts other than Claude read
  `AGENTS.md` and would find no instructions in it

#### Scenario: Each name imports the other

- **GIVEN** a staged `AGENTS.md` that is exactly `@CLAUDE.md`
- **AND** a staged `CLAUDE.md` that is exactly `@AGENTS.md`
- **WHEN** a commit is attempted
- **THEN** the gate SHALL fail
- **AND** it SHALL report that `AGENTS.md` must hold the instructions

#### Scenario: A staged pointer hidden by a working-tree edit

- **GIVEN** a staged `CLAUDE.md` that holds the pointer and one more line
- **AND** a working-tree `CLAUDE.md` that is exactly the pointer
- **WHEN** a commit is attempted
- **THEN** the gate SHALL fail, because the pointer is judged from the staged
  blob like the comparison

#### Scenario: The pointer is judged byte for byte

- **GIVEN** a staged `CLAUDE.md` that is `@AGENTS.md` followed by two newlines,
  or that contains a NUL byte anywhere
- **AND** a staged `AGENTS.md` with different content
- **WHEN** a commit is attempted
- **THEN** the gate SHALL fail

The comparison is on the blob's bytes. Shell command substitution strips every
trailing newline, so a check written as `[ "$(cat ...)" = "@AGENTS.md" ]` would
accept forbidden content; the requirement names the exact bytes to rule that out.

#### Scenario: A valid staged pointer beside an invalid working-tree edit

- **GIVEN** a staged `CLAUDE.md` that is exactly the pointer
- **AND** a working-tree `CLAUDE.md` with an extra line
- **WHEN** a commit is attempted
- **THEN** the gate SHALL NOT fail on this check, because only the staged blob
  is judged

#### Scenario: One name is a symlink to the other

- **GIVEN** a repository where either name is a symlink
- **WHEN** a commit is attempted
- **THEN** the gate SHALL fail
- **AND** it SHALL report that both names must be regular files

#### Scenario: Only one name is present, and the repository is not enrolled

- **GIVEN** a repository carrying exactly one of the two names
- **AND** `agenticapps.workflow.enrolled` is not set in its local git config
- **WHEN** a commit is attempted
- **THEN** the gate SHALL NOT fail on this check

Not every repository uses this workflow, and one that never ran the initializer
has nothing to compare. The gate does not create work for repositories that
never opted in.

#### Scenario: An enrolled repository stages the deletion of one name

- **GIVEN** an enrolled repository carrying both names
- **WHEN** a commit stages the deletion of either one
- **THEN** the gate SHALL fail
- **AND** it SHALL name the file being removed

Without this, the pair is trivially escapable: delete one name and the equality
check has nothing to compare, so the strictest requirement in this capability is
satisfied by removing its subject. The staged-deletion case is the one an
ordinary `git rm` reaches by accident.

#### Scenario: A staged divergence hidden by an unstaged edit

- **GIVEN** an enrolled repository whose staged `AGENTS.md` and `CLAUDE.md`
  differ, and whose staged `CLAUDE.md` is not the pointer
- **AND** a working-tree edit that makes the two paths equal on disk
- **WHEN** a commit is attempted
- **THEN** the gate SHALL fail, because the staged blobs differ

#### Scenario: An unreadable instruction file

- **GIVEN** a repository where either name cannot be read
- **WHEN** a commit is attempted
- **THEN** the gate SHALL fail, reporting which name could not be read

A read is the only check that catches this. Structural inspection reports a
plausible file for both halves of a symlink cycle, which is how two repositories
carried unreadable instruction files for about 36 hours with every check green.

