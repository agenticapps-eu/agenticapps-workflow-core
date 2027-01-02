# flow-kanban Specification

## Purpose

One script says where all agent work stands: it reads Orca, Beads, flow locks, OpenSpec and
GitHub, and prints one card per unit of work with its column. Boards only show it.

## Requirements

### Requirement: One script prints the state of all agent work as JSON

`flow-kanban-data` SHALL live in `reference-implementations/flow/` with a `flow-version`
marker and SHALL be published like the other flow scripts. It SHALL print one JSON object
with `version`, `generatedAt`, `columns`, `sources`, `cards`, `loose`, `skipped` and
`omitted`, and SHALL exit 0 whenever it prints one. Readers SHALL ignore kinds of sources,
cards, reasons and links that they do not know, so that a source can be added within
version 1.

#### Scenario: All sources answer

- **WHEN** the script runs and every source answers
- **THEN** it prints one JSON object in which every source is `ok`

#### Scenario: Started with a bare PATH

- **WHEN** an app starts it with a `PATH` that lacks Homebrew
- **THEN** it still finds `node`, `bd`, `gh` and `orca` there

### Requirement: The script only reads

The script SHALL NOT change Beads, flow locks, GitHub, Orca or any repository. It SHALL NOT
call `flow-next`, which deletes locks. It SHALL write nothing but its cache, which only the
user can read. Neither the cache file nor its directory SHALL be used when it is a link.

#### Scenario: A lock of a session that is gone

- **WHEN** a flow lock names a session that Orca no longer lists
- **THEN** the lock file is still there after the run

### Requirement: A source that fails leaves the rest visible

Each source SHALL have its own deadline, and a program that passes it SHALL be ended with
everything it started. A failed source SHALL be in `sources` with `ok: false` and the
reason; an answer of an unexpected shape is a failure too. When the cache holds its last answer, that SHALL be used and `asOf` SHALL say from
when it is, and each card built on it SHALL name the source in `stale`. An answer older than
a day SHALL NOT be used. A `gh` answer that is incomplete or has errors is a failure. Each
Beads store SHALL be a source of its own.

#### Scenario: GitHub does not answer

- **WHEN** `gh` hangs
- **THEN** the cards from the other sources are printed after the deadline of `github`, and
  `github` is `ok: false`

#### Scenario: One store is broken

- **WHEN** `bd` fails in one store
- **THEN** only the source of that store is `ok: false`, and the epics of the others are
  cards

### Requirement: Every unit of work is on exactly one card

A card SHALL stand for an epic, a bot item, a session or a PR, and for everything that
belongs to the same work. Every open epic, open bot item and open own PR in a repository
with a store SHALL be on exactly one card. Tasks SHALL be the progress of a card. Open
beads that belong to no epic on the board SHALL be counted and listed per repository.
Units SHALL be joined only within one repository, and a PR from a fork SHALL NOT join an
epic. What is on a paired host SHALL join only what is on that host.

#### Scenario: A change with a session and a PR

- **WHEN** an epic has a lock that names a session, and a PR is open on its branch
- **THEN** there is one card with links to chat, PR and bead

#### Scenario: A bot item that covers several changes

- **WHEN** an item links two PRs of two changes
- **THEN** the item and each change have a card of their own, and the item links both PRs

#### Scenario: A bot item for one change

- **WHEN** everything an item links belongs to one change
- **THEN** item and change are one card

#### Scenario: Two repositories have a change of the same name

- **WHEN** a PR is open in one of them
- **THEN** it is on the card of the epic in its own repository

#### Scenario: A bead left over by a closed epic

- **WHEN** an open bead's epic is closed
- **THEN** it is in `loose` of its repository

### Requirement: The column is computed from the sources

Each card SHALL have one of the columns `needs-me`, `planned`, `in-progress`, `waiting` and
`done`, computed at every run. A `waiting` card SHALL name what it waits for. `done` SHALL
hold only what ended in the last seven days. Sessions that ended earlier without a question
SHALL be counted in `omitted`.

#### Scenario: A PR whose checks run

- **WHEN** a change has an open PR with pending checks and no working session
- **THEN** its card is `waiting` and names `ci`

#### Scenario: A change whose predecessor is open

- **WHEN** an open epic depends on an epic that is not closed
- **THEN** its card is `waiting`, names `dependency` and says on what

#### Scenario: The plan waits

- **WHEN** an open epic's plan depends on a bead that is not closed
- **THEN** the epic's card is `waiting` and names `dependency`

#### Scenario: Merged, but the epic is still open

- **WHEN** the PR of an epic has merged and only `discovered` beads are open
- **THEN** its card is `done`

#### Scenario: Merged more than seven days ago, and the epic is still open

- **WHEN** an open epic has no open work and its PR merged eight days ago
- **THEN** its card is `waiting` and names `close`

### Requirement: What needs the user comes from four signals, and a guess is marked

A card SHALL be `needs-me` when its bot item is on Needs you, its agent is `blocked` or
`waiting`, it has an open `needs-decision` bead, or the last answer of a finished session
ends with a question or a request to the user. The last signal is a guess: such a card
SHALL be `presumed` unless another signal holds, and SHALL then have a `dismissKey` that
stays the same until the session gives another answer, and `otherwise`, the column without
the guess.

#### Scenario: The question is followed by a list

- **WHEN** a finished session's answer asks something and then lists files
- **THEN** its card is `needs-me` and `presumed`

#### Scenario: The answer says that nothing is needed

- **WHEN** the answer ends by saying that nothing is needed from the user
- **THEN** it puts no card into `needs-me`

#### Scenario: The full answer cannot be read

- **WHEN** `orca agent read` fails for a session
- **THEN** nothing is guessed for it, and `orca:answers` is `ok: false`

#### Scenario: The session says something new

- **WHEN** the session answers again, with another question
- **THEN** `dismissKey` is a different one

### Requirement: A card says what it is, how it stands and where to go

Each card SHALL have a stable `id`, `kind`, `repo`, `group`, `title`, `state` in one
sentence, `since`, and `links` to chat, PR and bead as far as they exist. An epic with
the ticket label of its repository SHALL link that ticket, which is never read. The label is
`ticket_label` in `repos.yaml`, else `tracker`; the address is `ticket_url` there, else the
epic's external reference, else `null`. The group SHALL be `group` in
`repos.yaml`, else the folder that holds the repository's checkout.

#### Scenario: An epic with a ticket

- **WHEN** `repos.yaml` names the ticket label `jira` and an epic has the label `jira:T-1`
- **THEN** its card links the ticket T-1 and the ticket system is not called

### Requirement: Text from a source is data

No text from a source SHALL reach a shell, and an id SHALL be checked before it becomes an
argument or part of a path. Control and direction characters SHALL be removed from text. A
link SHALL be an `https` address.

#### Scenario: A hostile title

- **WHEN** a PR title holds shell syntax, markup and direction characters
- **THEN** nothing is executed, and the title is plain text without the direction characters

#### Scenario: A hostile change label

- **WHEN** an epic has the label `change:../../x`
- **THEN** no file outside the repository is read for it

### Requirement: A store can be left out

A repository with `kanban: no` in `repos.yaml` SHALL NOT be read and SHALL be named in
`skipped`. Its sessions and PRs SHALL make no card, and the cache SHALL keep nothing of it.

#### Scenario: A test repository

- **WHEN** `repos.yaml` says `kanban: no` for a repository with a store
- **THEN** it has no card and no loose beads, and `skipped` names it
