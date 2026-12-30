# code-review-input Specification

## Purpose
What a code review reads, what it leaves out, and which external vendor reads
it. The input is the diff a person wrote: generated files and the OpenSpec
change directory are left out, named in the record, and never dropped silently.
## Requirements
### Requirement: Code review reads the written diff

The code-review step SHALL read the diff from the merge base with `origin/main`
to `HEAD`, without paths the repository marks `linguist-generated` (bare or
`=true`) and without `openspec/`. The workflow skill SHALL state the command
that produces it, and a session SHALL hand the reviewer that input in place of a
bare `git diff`. The command SHALL cover the whole repository whichever
directory it is run from. A repository without `origin/main` SHALL use its own
default branch in its place.

Generated means written by a build, freeze, lock or archive step. Plan review has
already read the change directory, and `openspec/specs/` is the archive's output,
so neither is code to review. The change's `proposal.md`, `tasks.md` and spec
deltas SHALL still be given to the reviewer, by path, as the requirements the
diff is checked against.

`origin/main` SHALL be fetched before the input is built. Git reads attributes
from the checkout, not from the commits it compares, so the command SHALL be run
in the change's own worktree. `.gitattributes` is never left out, so a branch
that marks a path generated puts that marking in front of the reviewer.

#### Scenario: A branch changes source, fixtures marked generated, and its change directory

- **WHEN** the review input is built for a branch that changes `src/a.ts`, a
  `linguist-generated` fixture and files under `openspec/`
- **THEN** the input SHALL contain the change to `src/a.ts`
- **AND** it SHALL NOT contain the fixture or any path under `openspec/`

#### Scenario: A path is marked with linguist-generated=true

- **WHEN** a path carries `linguist-generated=true`
- **THEN** it SHALL be left out of the review input and named in the left-out
  list

#### Scenario: Work merged to origin/main after the branch was cut

- **WHEN** another commit lands on `origin/main` after the branch left it
- **THEN** that commit's paths SHALL NOT be in the review input

#### Scenario: The command is run from a subdirectory

- **WHEN** the commands are run from a subdirectory of the worktree
- **THEN** the input and the left-out list SHALL be the same as from the root

#### Scenario: A path is marked not generated

- **WHEN** a path carries `linguist-generated=false`
- **THEN** it SHALL stay in the review input

#### Scenario: A repository declares no generated paths

- **WHEN** a repository has no `.gitattributes`
- **THEN** the review input SHALL be the diff without `openspec/` and nothing else
  SHALL be left out

#### Scenario: The reviewer checks the diff against the change

- **WHEN** the reviewer is invoked on the review input
- **THEN** it SHALL be pointed at the change's `proposal.md`, `tasks.md` and spec
  deltas as requirements, and those files SHALL NOT be part of the input it
  reviews

#### Scenario: A branch marks one of its own paths generated

- **WHEN** a branch adds a `linguist-generated` line to `.gitattributes`
- **THEN** the change to `.gitattributes` SHALL be in the review input
- **AND** the path it marks SHALL appear in the left-out list

### Requirement: Nothing is left out unnamed

The code-review record SHALL state the size of the review input in bytes and SHALL
list every path left out of it. The workflow skill SHALL state the command that
lists them. A reviewer that received less than the whole input SHALL be recorded
as having done so.

#### Scenario: Generated files and the change directory were left out

- **WHEN** a code review ran on an input that left out a generated fixture and
  the change directory
- **THEN** its record SHALL name the input size and each left-out path

### Requirement: The code goes to one reviewer of another vendor

The code review SHALL be done by one reviewer of a vendor other than the one that wrote
the change. The session SHALL ask in the order of the plan review and SHALL go on to the
next only when a reviewer is missing, has used up its limit, fails or times out. A
complete review that requests changes SHALL count. When all fail, the session SHALL stop
and ask the user. The record SHALL name the reviewer with its model, and each one that
dropped out with the reason.

#### Scenario: Codex reviews a change by Claude

- **WHEN** a session on Claude has the diff reviewed and Codex returns a review
- **THEN** no other vendor SHALL receive the code

#### Scenario: Codex drops out

- **WHEN** Codex has used up its limit
- **THEN** the session SHALL ask Gemini and SHALL record why Codex did not review

