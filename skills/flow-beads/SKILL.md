---
name: flow-beads
description: Beads as the task-level record under an OpenSpec change. Applies ONLY when the current repo has a store under ~/.beads-stores/<repo> (the SessionStart hook prints "## flow-beads" when it does). Then — epic per change, bead per tasks.md item, log as you go, needs-decision and discovered beads, one change per session with flow-start and flow-done, land the plane before stopping or clearing context, resume from bd ready at session start, refuse to archive with open beads. Does nothing in any other repo.
---

# flow-beads — Beads as the working record under an OpenSpec change

**Scope check first.** Resolve the repo name from the common git dir:

```bash
repo=$(basename "$(dirname "$(git rev-parse --path-format=absolute --git-common-dir)")")
test -d ~/.beads-stores/$repo
```

No store → this skill does not apply; stop reading. A worktree under
`~/worktrees/<repo>/<branch>` resolves to the same store as the main checkout.

The store is private to the operator. Nothing here may change what a teammate,
their agent or CI sees. It runs on top of the normal workflow
(`agentic-apps-workflow`, the repo's instruction file), never instead of it.

The scripts live in `~/.agenticapps/bin` (published by `install.sh`). That
directory is usually not on `PATH`, so call them by full path.

## Hard rules

- **`BEADS_DIR` on every `bd` call.** The SessionStart hook says whether your
  shell has it. If it does not, or a `bd` call says "no beads database found",
  write every call as `BEADS_DIR=~/.beads-stores/<repo> bd …`. Never run
  `bd init`. The only thing allowed under `.beads/` in the main checkout is
  `redirect`, the pointer to the store that `flow-store-link` writes; git ignores
  it. Never put anything else there.
- **Never:** `bd dolt push`, `bd dolt remote add`, `bd hooks install`,
  `bd setup …`, `bd init`, `bd sync` to a remote. If the hook printed a remote
  WARNING, write nothing to Beads and tell the user.
- **No tracked file changes because of Beads.** Not the instruction files, host
  settings, `.gitignore`, hooks, gate or CI. Bead IDs never go into commit
  messages, PR bodies, `tasks.md` or code comments.
- **An external ticket system is read-only** from here. Read it; never create,
  edit, comment or move.
- **No handoff file.** In a repo with a store, `session-handoff.md` is neither
  written nor read. Beads and their notes are the handoff.

## Labels

| Label | Meaning |
|---|---|
| `change:<change-id>` | on the epic: the OpenSpec change it tracks (the hook finds the epic by this) |
| `<ticket_label>:<id>` | the external ticket, when the repo's `repos.yaml` entry names a `ticket_label` |
| `implement` / `test` / `review` | phase — every bead has exactly one |
| `tasks:<n.m>` | the `tasks.md` line the bead mirrors, e.g. `tasks:3.2` |
| `needs-decision` | a question only the user can answer |
| `discovered` | out-of-scope work, parked |
| `planned` | an epic for a change that has no OpenSpec folder yet |

## Session start

1. Read the hook output. It lists the current change's epic, in-progress beads,
   ready beads, open needs-decision beads and memories.
2. **In-progress beads first.** They are an unlanded plane from the last
   session. Read their notes (`bd show <id>`), check the code against them,
   then continue or close them.
3. Then take the next ready bead: `bd ready --parent <epic> --json`, excluding
   `discovered` and `needs-decision`. Claim it: `bd update <id> --claim`.
4. **Do not ask the user where things stand.** Ask only what is a real
   needs-decision.
5. On `main` or a branch without an epic, the hook lists planned epics. Take up
   the one the user names with `flow-start` (next section).

## One change per session (flow-start, flow-done)

A change gets a fresh context; Beads carry everything across.

- **Take up a change:** `~/.agenticapps/bin/flow-start <change-id | ticket-id>`
  (`--ticket <id>` creates a planned epic for a new change). It creates the
  worktree `~/worktrees/<repo>/<branch>` with `wt`, locks the change to this
  pane and session, and prints the next step. **Do exactly what it prints**:
  either move this session into the worktree with the tool it names, or keep
  the session where it is and run every command with the worktree as its
  working directory. With `--new-session` it starts a fresh session in a new
  pane instead, with the model `--model <id>` names. Some hosts start only with
  one, and flow-start then says which it takes. A repo whose `repos.yaml` names a database service gets a
  database of its own; flow-start prints its `DATABASE_URL`.
- **Refusals are answers.** flow-start refuses a change another live pane
  holds (and focuses that pane), a second change in one session, and a next
  change before the context was cleared. Do not work around them.
- **One change per session.** Work for another change becomes a bead there
  (`discovered`, or a `planned` epic), not a detour here.
- **The end:** when the change is archived, set its PR to auto-merge, land the
  plane, then run `~/.agenticapps/bin/flow-done` from the worktree. **When the
  epic says not to merge or to report first, the epic wins:** leave the PR open,
  set no auto-merge, run `flow-done` all the same and report that the PR is open.
  Make no bead for the yes to the merge; an open one keeps the epic open. `flow-done`
  refuses while work is uncommitted or unpushed or there is no PR (the lock
  stays), releases the lock, closes the epic once the PR merged (waiting in the
  background when it has not), and lists the ready changes. When Beads refuses
  to close the epic, as it does while a `discovered` bead is open, it says so and
  the epic stays open. It finds the change from the branch; when the
  branch is not named after it, pass `--change <id>`. Then tell the user what it says about the
  change (done, paused, or not merged yet) and offer:
  clear the context for the next change, or compact to stay on this one. Do not
  close the session.
- **Blocked:** a session with only blocked beads left (needs-decision) lands
  the plane and runs `flow-done --blocked`. It keeps the worktree and the epic;
  `flow-start <change>` resumes once a bead is ready again.

## A plan of several changes

One epic for the plan, one `planned` epic per change under it, and a dependency
where one change needs another merged first:

```bash
bd create "Plan: <name>" -t epic -l plan -d "<goal, link to the source>"
bd create "<change-id>: <one line>" -t epic --parent <plan> --no-inherit-labels \
  -l change:<change-id>,implement,planned -d "<what the change must do>"
bd dep add <later change's epic> <earlier change's epic>
```

`flow-next` then offers only the changes whose predecessors are closed. The plan
epic is closed when its last change is.

## Orchestrating

Only when the user asks for it. The orchestrating session writes no code:

1. `flow-next --repo <repo>`, then `flow-start --new-session <change>` for each
   change it lists. Add `--model <id>` only when the user or the plan names a model.
2. When `flow-start` says that the session reports back, end the turn. Never poll.
3. A report or a message about a merge: say it in one line, back to step 1.
4. A question: answer it when the plan or the beads do, otherwise ask the user
   and pass the answer on.
5. Nothing ready and nothing running: tell the user what is done, blocked or
   waiting for a decision.

## Epic per change (at apply start)

When work on an OpenSpec change starts (after validate and plan review, at the
first `apply` step):

1. Find the epic: `bd list --type epic --label change:<id> --json`. A `planned`
   epic for it may exist — reuse it, remove `planned`. Otherwise create it:
   `bd create "<change-id>: <one line>" -t epic -l change:<id>,implement`
   (add the ticket label and `--external-ref <url>` when the repo has a ticket).
2. **One bead per `tasks.md` item**, child of the epic:
   `bd create "<n.m> <task text>" --parent <epic> -l tasks:<n.m>,<phase>`.
   Phase: `test` for a test-first or verify item, `review` for review or
   security items, `implement` for the rest.
3. **Dependencies where the order matters:** `bd dep add <later> <earlier>`
   (a RED test before its GREEN code, a migration before its store code,
   verify after build, archive last).
4. Note on the epic: the PR number once it exists, the worktree path, the
   decisions from proposal and design that a fresh session needs.

## Log as you go

At the moment it happens, not at the end:

- **Decision** → `bd note <bead> "Decision: … because …"`. A decision that
  spans the change goes on the epic.
- **Failed attempt** → `bd note <bead> "Tried …; failed with …; next …"`.
- **Result** → `bd note <bead> "Done: <command> → <output summary>"`, then
  `bd close <bead> -r "<one line>"`.
- A fact every future session needs (a port, a path, a workaround) →
  `bd remember "<fact>"`.

Notes are for the next session, which has no chat history. Write them so it
could continue from the note alone.

## Needs-decision

A question only the user can answer:

```bash
bd create "<the question, one sentence>" --parent <epic> -t decision \
  -l needs-decision,review -d "<options, what each implies, your recommendation>"
bd dep add <dependent-bead> <decision-bead>   # for each bead that must wait
```

Then **continue on whatever is still ready.** Do not stop the session for it.
When the user answers, note the answer on the decision bead and close it.

## Discovered work

Anything out of scope of the change (a flake, a bug elsewhere, an idea):

```bash
bd create "<what>" --parent <epic> -l discovered -d "<where, why it matters>" \
  --deps discovered-from:<bead it came up in>
```

Never work on a `discovered` bead. At archive time the user decides what
becomes of it.

## Land the plane — before stopping, before clearing context, before a long wait

1. Every bead touched this session: closed with a reason, or a note saying
   exactly where it stands and what comes next. No bead stays `in_progress`
   without a note from this session.
2. Tick the matching `tasks.md` checkboxes so they agree with the closed beads
   (`tasks:<n.m>` labels). **At every commit `tasks.md` reads exactly as it
   would without Beads.**
3. Commit per the repo's rules.
4. Tell the user in one line: what was landed, what is next.

## Before archive

Before `openspec archive <change>` or any other route to archiving:

```bash
bd list --parent <epic> --status open,in_progress,blocked --json \
  | jq -r '.[] | select((.labels // []) | index("discovered") | not) | "\(.id) \(.title)"'
```

Any line printed → **refuse to archive**; list the beads instead. Only
`discovered` beads may be open. When it is empty: list the `discovered` beads
for the user, then archive. Leave the epic open: `flow-done` closes it once the
PR has merged, with the PR number and the merge commit.

This check is personal. It is not part of the repo's gate and never goes into it.

## Personal additions

`~/.config/flow/repos.yaml` holds per-repo values (path, ticket label and
pattern, database service); `repos.example.yaml` next to the scripts shows
every field. Scripts of the user's own live in `~/.config/flow/bin`; the hook
runs `flow-status --detach` from there when it exists, and nothing else.
