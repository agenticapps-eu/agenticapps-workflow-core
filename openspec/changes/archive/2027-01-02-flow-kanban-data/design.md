# Design: flow-kanban-data

Measured on 2027-01-02 on Donald's Mac with Orca 1.4.329, bd 1.3.4 and 19 Beads stores.

## D1. One Node script, called like the other flow scripts

The join is a graph over five sources. In bash and jq, as the other flow scripts are
written, it would be hard to read and to test. Node is already required by `openspec`.
The file is a shell/Node polyglot: started by an app with a bare `PATH`, it adds the
Homebrew directories and runs `node` on itself. No dependencies.

The part that joins and computes columns is a pure function of the collected data and the
time, so tests call it without any CLI.

## D2. `flow-next` is not called

The order names `flow-next` as a source. It deletes locks of sessions that are gone, so
calling it once a minute would not be read-only. Readiness comes from the same Beads list
instead: an open epic is blocked while a bead it or one of its parents depends on is not
closed. `blocks`, `conditional-blocks` and `waits-for` count. A target that the store does
not have blocks nothing.

## D3. What is read, and what is cached

| Source | Call | Deadline | Cache |
|---|---|---|---|
| `orca:sessions` | `orca agent list` | 8 s | none |
| `orca:answers` | `orca agent read` per finished session; the list cuts the answer at 200 characters | 8 s together | per session, until its `updatedAt` changes |
| `orca:items` | `orca bot list`, then `orca bot item list --bot` per bot | 8 s | none |
| `orca:<host>` | the same calls with `--environment`, per paired host Orca names | 8 s | none |
| `beads:<repo>` | `bd list --readonly --all` | 10 s | per store, until its manifest changes |
| `flow` | lock files | - | none |
| `openspec` | files in the worktree, else in the main checkout | - | none |
| `github` | one GraphQL search for open and recently merged own PRs | 10 s | none |

A `bd list` takes 0.3 to 1.0 s of CPU per store. The manifest of the embedded database
changes its content with every write and not with a read, so an unchanged one saves the
call. Its modification time does change with a read and is no use.

Sources run side by side. What the cache holds of a source is also shown when that source
fails, for a day at most, with the time it is from, and a card built on it lists the source
in `stale`. The cache is one file in `~/.cache/flow-kanban`, since it holds titles and the
questions found in answers: directory 700, file 600, replaced atomically, not used when
either is a link. Another version of the script does not use it. What a run did not use is
dropped, so a store that is left out leaves the cache. Two runs at once cost one of them its cache entries, nothing else.

"Own" PRs are those of the user `gh` is signed in as. The search is read page by page, up
to 500 PRs. More than that, or an answer with errors, makes `github` a failed source.

A paired host is read through the pairing Orca already has. The script never pairs.

## D4. Units and joins

A unit is an epic, a bot item, a PR or a session. Joins stay inside one repository, and a
session or an item on a paired host joins nothing here. A PR from a fork joins no epic. A lock counts
more than a branch name. When two epics name the same change, the open one is meant, then
the newer one. They join like this:

- **PR and epic**: the PR's branch, without prefix and ticket, is the epic's change, or a
  flow lock names that branch and epic.
- **Session and epic**: a flow lock names the session, or the session's worktree is on the
  branch of the change. **Session and PR**: the same branch.
- **Session and item**: the item was made in that chat. Of several items, the newest open
  one gets the session. A bot's home chat never joins a closed item, because it goes on to
  other things.
- **Item and the rest**: an item has no repository. A PR it links is known by its full name;
  a worker's change is taken when only one store has a change of that name, or when the item
  links its PR too. They join only when everything the item links is one unit. An item that
  covers several changes is its own card with links to them. Otherwise one large order
  would swallow the cards of all its changes.

The card is named after the first of epic, item, PR, session that it has. A plan epic is a
card of its own, and its progress counts its changes.

`id` comes from the unit that names the card, so it changes when a session gets an epic.
`units` lists the ids of everything on the card, so a reader can follow it.

A loose bead is an open bead that belongs to no epic on the board, including what a closed
epic left behind. With `needs-decision` it is a card, otherwise it is counted per repo.

No ticket system is named in the script. Without `ticket_url` and without a reference on the
epic, the link has the ticket's id and no address.

## D5. Columns

First match wins:

1. **needs-me**: item on Needs you, agent `blocked` or `waiting`, open `needs-decision`
   bead, or a guessed question (D6)
2. **in-progress**: a session is working
3. **waiting**: an open PR that is no draft (`ci`, `conflict`, `review`, `merge`), a
   dependency, or an item on Waiting
4. **done**: an open epic without open work whose PR merged in the last seven days
5. **waiting** for `close`: an open epic that had work and has none left
6. **in-progress**: draft PR, epic or item in progress
7. **planned**: open epic, planned item
8. **done**: what closed, merged or ended in the last seven days

Open work is every bead of the epic that is not closed, except `discovered` ones. An epic
that stays open after its merge therefore goes from `done` to `waiting` for `close` after
seven days and never leaves the board.

A PR that only lacks the merge is `waiting` for `merge`, not `needs-me`, because the order
defines `needs-me` without it. The reason is a field, so the board can lift it out.

Sessions that ended earlier without a question are counted, not shown.

## D6. The guessed question

Real answers rarely end in the question itself. A list of files or a "still open" section
follows it. So the tail of the answer is searched: up to 1200 characters, for a question or
a request to the reader, in German or English. A sentence saying that nothing is needed
cancels what was asked before it, not what is asked after it. The card says `presumed`.
Without the full answer there is no guess, and `orca:answers` is a failed source.

`dismissKey` is a hash of every guessing session on the card and its whole answer. Any new
answer changes it, also one that repeats the question: the session did say something new.
It is there when nothing but guesses put the card into needs-me. `otherwise` says where the card belongs without the
guess, so dismissing a guess on an epic does not hide the epic.

Rejected: asking a model. It costs money and seconds per run and sends chat text out.

## D7. Foreign text

Titles, answers and PR names are data. CLIs are started without a shell, ids are checked
before they become an argument or a path, and control and direction characters are removed.
Links are only `https` addresses built here or taken from GitHub's answer. The contract
says that text fields are plain text and must not be rendered as HTML.

## D8. Room for more sources

Kinds of sources, cards, reasons and links are open lists, and the contract tells readers
to ignore what they do not know. Notion orders become another source, another kind of card
and another kind of link, in version 1.

## D9. The contract

Times are ISO 8601 in UTC. A field without a value is `null`, a list is empty.

| Field | Content |
|---|---|
| `sources[]` | `name`, `ok`, `asOf` (when its data was read, `null` without any), `ms`, `error` |
| `cards[]` | `id`, `units`, `kind` (`epic`, `plan`, `item`, `pr`, `session`, `bead`), `repo`, `group`, `title`, `column`, `state`, `since`, `waitingFor`, `presumed`, `dismissKey`, `otherwise`, `progress`, `parked`, `openspec`, `reasons`, `links`, `stale` |
| `since` | the newest change in any unit of the card |
| `waitingFor` | list of `ci`, `conflict`, `review`, `merge`, `dependency`, `item`, `close` |
| `otherwise` | `null`, or `column`, `state` and `waitingFor` without the guess; `column` is `null` when the card would not be shown |
| `progress` | `null`, or `done` and `total` |
| `parked` | number of open `discovered` beads |
| `openspec` | `null`, or `state` (`proposed`, `reviewed`, `building`, `archived`) |
| `reasons[]` | `kind` (`item`, `agent`, `decision`, `presumed`), `text` |
| `links[]` | `kind` (`chat`, `pr`, `bead`, `item`, `ticket`), `label`, and `url` or `session` and `host` or `repo` and `id` |
| `loose[]` | `repo`, `group`, `count`, `beads[]` with `id`, `title`, `status`, `priority`, `since` |
| `skipped` | names of the repositories left out |
| `omitted` | `sessions`: how many ended sessions are not shown |
