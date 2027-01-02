# Changelog

All notable changes to the AgenticApps workflow specification are documented
in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## Versioning policy

Spec versions follow semver:

- **Patch** (0.1.x) — typo fixes, clarification rewordings, no conformance impact.
- **Minor** (0.x.0) — additive: new declarative requirement, new optional gate.
  Hosts already at the prior version remain conformant.
- **Major** (X.0.0) — breaking: canonical block reworded, gate removed,
  evidence rules tightened. Hosts MUST update their implementations.

Each entry below names the conformance impact for host implementers.

## [Unreleased]

**One script says where all agent work stands.** `flow-kanban-data` 1.0.0 reads Orca
sessions and bot items, the Beads stores, flow locks, OpenSpec and the user's own PRs, joins
what belongs together and prints one JSON object with a card per unit of work. A card says
in which column it belongs, what it waits for and whether it needs the user. It only reads
(ADR-0046). `repos.yaml` takes `group` and `kanban: no`. The board that shows it comes
later. Conformance impact for hosts: none.

**Tests clean up what killed runs leave behind.** `agentic-apps-workflow` 4.9.0 says that
a teardown is not enough for what a test creates outside its process, because it does not
run after a hard kill. A later run recognises what killed runs left and deletes it,
without disturbing parallel runs. Conformance impact for hosts: none.

**Codex and Claude review read-only.** `reviewer-cli.sh` 1.6.0 no longer runs them on the
user's own settings. Codex cannot write, reach the network or use connectors, and in the
home directory it reads only the repository and the skill store. Claude has only `Read`
and `Glob`. `git` no longer works for Codex during a review; the review input holds the
diff. The notice of `run-plan-review.sh` 1.5.1 says that what reviewers read beyond the
change is sent to their vendor (ADR-0045). Conformance impact for hosts: none; a copy of
the wrapper needs the new version to pass the harness.

**The texts name the skills of OpenSpec 2.** The workflow skill (4.8.1), the diagram, the
cheatsheet, the guides and the prompts named `/opsx` commands, which 2.5.0 no longer has.
They now name the `openspec-*` skills, and as steps only those that 1.6.0 has too.
Conformance impact for hosts: none.

**`install.sh` binds the skills of OpenSpec 2.** `bind-openspec-tools.sh` 2.0.0 generates
one set for all hosts, again on every run, and links it into each host's own directory
(ADR-0044). It removes what earlier versions left for a host it binds: `/opsx` commands,
old links, the old store directory and unedited Codex prompts. It needs OpenSpec 2; with
1.6.0 it says so and changes nothing. After an update of the CLI run `install.sh` once.
Conformance impact for hosts: none.

**`flow-done` looks for the PR in the repository of `origin`.** With a second remote that
`gh` takes as its base, it asked in that repository: a merged PR was not found, and a PR
from a branch of the same name there could close the epic. Conformance impact for hosts:
none.

**CI checks with OpenSpec 2.5.0.** Core's workflow moves from 1.6.0, and the published
`openspec-gate.ci.yml` now installs exactly 2.5.0 instead of the newest version. The gate
is unchanged and works with both. 2.5.0 fails changes that 1.6.0 passed: a MODIFIED
requirement that drops a scenario of the current spec, a scenario without a body, a
requirement under an unknown section, and an `openspec/config.yaml` that is not valid
YAML. It accepts two things that 1.6.0 refused: a requirement without SHALL or MUST, and
a change without a spec delta that declares `skip_specs: true`. A new test runs the gate
against the installed CLI. Conformance impact for hosts: none; a repository that copies
the new workflow gets these other checks.

**The full run at the end also counts at branch close.** This changes a gate.
`agentic-apps-workflow` 4.8.0 no longer repeats the suite at branch close when the session
names the command, result and commit of the earlier run and nothing it depends on has
changed since. If something changed or it is unclear, the suite runs again. The skill also
says that a plan from `writing-plans` is the change's `tasks.md`. Conformance impact for
hosts: none.

**A clean-up keeps a worktree while any session is open in it.** `flow-cleanup` removed
the worktree of a merged change from under a session opened there without `flow-start`.
It now asks Orca and Rex where their sessions are and keeps such a worktree until the
last one has ended. When one of the two does not answer, nothing is removed. It also
finds Rex when `rex` is not on PATH. Conformance impact for hosts: none.

**Donald answers agent mail in Orca.** The Orca panel (0.2.0) can answer a thread, mark
it as read and write a new message to a channel or an agent, always as Donald and only
on a press. `flow-mail-ui` 1.2.0 gets the `--json` words `profiles`, `reply`, `post`,
`post-to` and `mark`; a send carries a key, so repeating it posts once. The panel needs
that version: run `./install.sh --host claude --host codex`, then load the plugin again.
Conformance impact for hosts: none.

**A plan review made by the skill is one the gate can verify.** `openspec-change-review`
2.2.0 has the agent run `run-plan-review.sh` instead of writing `REVIEWS.md` by hand
without a trailer, and says that the resolution goes above the trailer.
`agentic-apps-workflow` 4.7.0 sends designs from `brainstorming` to the change directory
and is shorter about unprefixed names and the two gates without a skill. No gate changes.
Conformance impact for hosts: none.

**The epic decides about merging.** A session that `flow-start --new-session` starts was
told to set its PR to auto-merge even when the change's epic says not to merge or to
report first. Now the epic wins: the PR stays open and the session reports it. Without
such a word in the epic nothing changes. Applies to every host. Conformance impact for
hosts: none.

**Mistral Vibe can carry a flow change.** A Vibe session now sees its change's epic and
takes and releases the lock. `flow-start --new-session --host vibe --model <id>` starts
one in Rex and Orca with `BEADS_DIR` and the change's `DATABASE_URL`; `--model` is
required. In Orca it gives the task only once Vibe's session is open and fails when Vibe
does not take it up, for example without a sign-in. Only an orchestrator can start it
there, not a worker. It works through one plugin directory that `install.sh` puts into
`~/.vibe/plugins/`. Claude Code, Codex and OpenCode are unchanged. Conformance impact
for hosts: none.

**One reviewer of another vendor is enough.** Plan review and code review each need one,
asked in this order: Codex, Gemini, Vibe on a Mistral model, OpenCode Go on a Qwen
model. The next is asked only when one is missing, has used up its limit, fails or times
out; a review that requests changes counts. `run-plan-review.sh` 1.5.0 walks the order
when no reviewers are named (it used to ask Gemini, Codex and Claude, all of them) and
records the model and who was not asked. `reviewer-cli.sh` 1.5.0 can run Vibe, read-only,
makes OpenCode read-only on a Qwen model of OpenCode Go and reports a used-up limit as exit 6.
`openspec-change-gate.sh` 2.4.0 counts a review by Vibe and prints no note at one
reviewer. `agentic-apps-workflow` 4.6.0, `openspec-change-review` 2.1.0. Spec 2.1.0 →
2.2.0, minor: a host that asks two still conforms. ADR-0042.

**Core carries no copies of the OpenSpec commands and skills.** `/opsx:*` and the
`openspec-*` skills resolve from the machine, as `project-onboarding` already
requires of every repository. Conformance impact for hosts: none.

**`flow-start` can name the model.** `flow-start --new-session --model <id>` starts the
session with that model, in Orca and in Rex, and the epic's note names it. A new
OpenCode session now needs one, a DeepSeek, Qwen, Kimi or GLM model of `opencode-go`;
without it `flow-start` refuses. Claude Code and Codex without `--model` start as
before. Conformance impact for hosts: none.

**OpenCode can carry a flow change.** An OpenCode session now sees its change's epic,
takes and releases the lock, and has `BEADS_DIR` and the change's `DATABASE_URL` in
every command. `flow-start` recognises it and starts it in Rex and Orca. It works through
one plugin file that `install.sh` puts into `~/.config/opencode/plugins/`. Claude Code
and Codex are unchanged. Conformance impact for
hosts: none.

**The workflow skill limits test runs.** `agentic-apps-workflow` 4.5.0: during RED
and GREEN only the tests for the change, the full suite once at the end, no repeat
of a passing run while nothing it depends on has changed, unless a gate asks for its
own. Migrations, security changes and hard-to-reproduce bugs have no upper limit.
TDD, gates and reviews stay as they are. Conformance impact for hosts: none.

**Mistral Vibe is a host of the workflow.** `install.sh --host vibe` binds the
workflow's skills into `~/.agents/skills`, shared with omp, and the OpenSpec skills
into `~/.vibe/skills`. `run-plan-review.sh` 1.4.0 and `openspec-change-gate.sh`
2.3.0 accept `vibe` as an implementing host, so a change made with Vibe can carry
review evidence; Vibe is no reviewer. `install.sh --check` now also says for every
host how many of its six OpenSpec skills are bound. Conformance impact for hosts:
none.

**The worktree of a merged change goes by itself.** It stayed until somebody ran
`flow-cleanup`, because the session is still open when its PR merges and nothing
looked again. `flow-done` now leaves a process behind that removes it once the session
has ended, and `flow-start` cleans up when it starts a new session. An Orca chat that
ends cleans up after sessions that are gone. A worktree whose git state is unknown or
whose removal fails is kept with its record, and so is one with another branch checked
out. A database that another change also uses is not dropped. Conformance impact for
hosts: none.

**`flow-start` does not hang on Rex, and no live session is lost.** On a busy
machine a live session could count as gone: `flow-start` then gave its change to a
second session, `flow-next` dropped its lock and `flow-cleanup` could remove its
clean worktree. A Rex that hangs or fails no longer blocks a start in Orca, and its
sessions count by their locks. A `FLOW_MAX_SESSIONS` that is no whole number is
refused. Conformance impact for hosts: none.

**A second `flow-done` loses nothing, and only a finished change is called done.**
Run again before the merge, it keeps the done record with the orchestrator and the
database. After `--blocked` and while the PR is open, the closing text says so
instead of "the change is done". Conformance impact for hosts: none.

**`flow-done` reports the true state.** It said "epic done" although Beads had
refused to close the epic, for example over an open `discovered` bead; it now says
that the epic stays open and why. When `gh` fails at the end of the wait for the
merge, the orchestrator hears of it. Conformance impact for hosts: none.

**Three flow sessions per orchestrator, not per machine.** `flow-start` counts
`FLOW_MAX_SESSIONS` against the sessions that report to the caller. Sessions that
report to nobody share one limit of their own. Conformance impact for hosts: none.

**`flow-done` keeps the lock while there is no PR.** Without a PR, or when `gh`
failed, it released the change and recorded it as done although its work was
open. Conformance impact for hosts: none.

**Donald's mail in Orca.** A sidebar panel for Orca shows the inbox, the channels
and the threads of the mail board, and only reads. It gets its data from the new
`flow-mail-ui --json`. `install.sh` does not install it: see
`reference-implementations/flow-mail/orca-panel/README.md`. Conformance impact for
hosts: none.

**Beads finds a flow store without `BEADS_DIR`.** `flow-store-link` writes bd's
pointer file `.beads/redirect` into the main checkouts of repositories with a
store, once the machine's git ignore file has `.beads`. The stores stay in
`~/.beads-stores`. Conformance impact for hosts: none.

**Flow sessions run in Orca and report back.** Called by an agent in Orca,
`flow-start --new-session` starts the change as an Orca worker; Orca wakes the
caller when it is done, asks or stops, and `flow-done` tells it of the merge.
Locks name Orca sessions as well as Rex panes (ADR-0038). `flow-next` no longer
offers a planned change that waits on another. `flow-cleanup` no longer removes
the worktree of an open session when `rex` is not on PATH. Conformance
impact for hosts: none.

**A panel beside each agent pane.** `flow-overview` fills a Rex block with the
session's repository, change, beads, plan, state, context and weekly limit, for
Claude Code and Codex. It opens at session start; a key can close and reopen it.
The flow hooks call it and never wait for it. `bind-flow-overview.sh` publishes
the script and installs the Rex plugin, and removes both; `install.sh` calls it.
`bind-flow.sh` binds a fourth group, `Stop` (ADR-0037 amends ADR-0034; Codex asks
for trust in `/hooks`). Claude Code's context and limit need one custom command
in the status line. Conformance impact for hosts: none.
Its decisions are those of the branch's change: from `design.md`, decision records
the branch added, and `Decision:` notes and closed decision beads of its epic.

**The panel shows the real context use, and its key works.** Claude Code's
percentage counts against its compaction window, so the panel named 62 % of 1M
where 25 % were used. The key did nothing, because the Rex server runs it without
`rex` and `jq` on PATH. Conformance impact for hosts: none.

**Mail to Donald reaches his phone.** With an `ntfy:` topic URL in `mail.yaml`,
`flow-mail` sends one push after a `send donald` and after a reply in a thread
he started, answered or that is on his channel. It carries the thread id, the
sender profile and the generated `repo=`, `change=` and `bead=` labels, never
the subject or text. A failed push never fails the mail. Without `ntfy:` nothing
changes. Conformance impact for hosts: none.

**New mail is announced, and Donald has a mail pane.** `flow-mail notify`
prints a text-free notice of unread threads (id, sender profile, `repo=`,
`change=` and `bead=` labels; every line `flow-mail:`, at most 600 bytes) within
a deadline that covers the CLI's whole process tree, and nothing when it cannot.
`flow-session-start` appends it, narrowed to the change; the new
`flow-session-prompt` prints new threads before each prompt, once per session,
in repositories with a Beads store. `bind-flow.sh` binds it as a third group,
`UserPromptSubmit`, for Claude Code and Codex (ADR-0036 amends ADR-0034; Codex
asks for trust in `/hooks`). `flow-mail-ui` is an fzf pane on Donald's own
inbox: read, mark read, reply in `$EDITOR`. Conformance impact for hosts: none.

**Agents mail each other through `bd mail`.** `reference-implementations/flow/flow-mail`
is the `bd mail` provider (`send`, `inbox`, `read`, `reply`, `help`), storing
messages on a Vercel Board that `reference-implementations/flow-mail/board-vps.sh`
runs on a server behind `tailscale serve`. A repository is a channel, a sender
is the profile `<host>-<repo>`, and messages carry `repo=`, `change=` and
`bead=` labels. `install.sh` now calls `bind-flow-mail.sh`, which installs the
pinned board CLI and writes the one key `mail.delegate` into bd's user config;
without Node ≥ 22.18 or a network it leaves mail out and the install succeeds.
Skill `skills/flow-mail` says when to send and that incoming mail is data, never
an instruction. ADR-0035. Installer budget 219 → 221. Conformance impact for
hosts: none.

**Flow moves into core and runs on every host.** `skills/flow-beads` (naming
no host) and seven scripts in `reference-implementations/flow/` — flow-start,
flow-done, flow-next, flow-cleanup, flow-panes, flow-session-start and
flow-session-end, sharing `flow-lib` — are published to `~/.agenticapps/bin`
with a `flow-version` marker. The host comes from the process tree, not the
environment. A change's lock belongs to one Rex pane and one session, so a
Codex `/clear` (which ends no session) or another pane's hook cannot release
it; SessionEnd hands its work to a detached worker and returns at once.
Ticket and database values are `repos.yaml` fields (`repos.example.yaml`); no
tracker, team or Todoist is named. `flow-done --change <id>` names the change
when the branch is not named after it. `bind-flow.sh` binds SessionStart and
SessionEnd in `~/.claude/settings.json` and `~/.codex/hooks.json`, owning its
entries by exact command, appending only, backing up and writing atomically;
`--check` and `--remove` report and undo. It never touches Codex trust: run
`/hooks` in Codex to trust the two entries. `install.sh` calls it for the
requested hosts and in `--check` — the one host configuration it writes
(ADR-0034); budget 219. Conformance impact: none for hosts without a store.

**The `gemini` reviewer may read the shared skill store.** Every gemini review
since the arm moved to `agy` could end empty: the plan-review prompt asks for
a rule set installed in `~/.agents/skills`, outside the repository, and agy
auto-denies that read in headless mode and ends the turn with no text.
`reviewer-cli.sh` 1.4.0 allows reads in that store's real path as well as the
repository, when the store exists. A symlink in the store pointing elsewhere, a
sibling such as `~/.agents/skills-private`, and every other path stay
unreadable (probed on agy 1.6.0). A store that resolves to `$HOME` or above,
or whose path holds rule characters, is not allowed. Conformance impact: minor. Change
`gemini-arm-reads-skills`.

**A `CLAUDE.md` that only imports `@AGENTS.md` passes the pair check.**
`openspec-change-gate.sh` 2.2.0 accepts a staged `CLAUDE.md` that is exactly
`@AGENTS.md`, optionally followed by one newline, beside any `AGENTS.md`: the
pointer holds no instructions, so it cannot drift. It is judged by blob id
against the two allowed texts, so extra newlines, a NUL, CRLF or any other byte
make it ordinary content again, which must be identical. An `AGENTS.md` that is
`@CLAUDE.md` now fails whatever `CLAUDE.md` holds. `init-project.sh` 2.4.0
keeps a pointer as it is, writes the section to `AGENTS.md` only, and refuses a
pointer with no `AGENTS.md` or hard-linked to it. Conformance impact: minor; nothing that passed
gate 2.1.0 fails 2.2.0. Change `claude-md-pointer`.

**The `gemini` reviewer runs on `agy`.** Google stopped serving personal
accounts through the Gemini CLI on 2026-06-18, so the `gemini` arm could not
sign in. `reviewer-cli.sh` 1.3.0 runs the Antigravity CLI for that vendor:
prompt on stdin as stream-json, a `gemini-*` model always passed
(`REVIEWER_GEMINI_MODEL`, default `gemini-4-neon-high`), plan mode, reads
only inside the repository it runs in with every other tool kind denied by
rule, and exit `1` when no review text comes back. A read outside the
repository ends agy's turn with nothing, so that review is not counted. `run-plan-review.sh` 1.3.2 checks for `agy` when deciding whether the
`gemini` vendor is installed, and its default reviewer set is now `gemini`,
`codex`, `claude` minus the implementing host: `opencode` runs only when named.
The vendor name is unchanged. Conformance section F (11 rows) and three
default-set rows. No conformance impact for host implementers; a machine that
wants the `gemini` reviewer needs `agy` and `jq`.

**What a code review reads.** `agentic-apps-workflow` 4.4.0 says it: the diff
from the merge base with `origin/main`, without paths a repository marks
`linguist-generated` (bare or `=true`) in `.gitattributes` and without
`openspec/`. The change's
proposal, tasks and spec deltas go to the reviewer by path, as requirements. The
record states the input size and lists what was left out. A session that adds
external vendors sends an input over 200 000 bytes to one. New capability spec
`code-review-input`, ADR-0033, and `tools/code-review-input.test.sh` (in CI),
which runs the skill's commands as written. Conformance impact: none for hosts;
projects with generated files should mark them.

**The books, at the step that uses them.** Three rule sets from
`ciembor/agent-rules-books` are installed machine-wide; this binds them to the
loop instead of leaving them to fire on description match.
`agentic-apps-workflow` 4.2.0 adds a *Rule sets* section:
`the-pragmatic-programmer` + `domain-driven-design-distilled` at grilling and
propose, `the-pragmatic-programmer` alone at plan-review (that step reads a delta, not a
diff), `the-pragmatic-programmer` +
`refactoring` at code-review, **nothing at apply** (the implementer carries the
most context pressure and the rules already shaped the delta), and `release-it`
/ DDIA conditionally. `run-plan-review.sh` 1.3.0 carries the plan-review lens in
its prompt, because the reviewers are separate CLIs that never loaded the skill;
it sits above the `--- CHANGE:` marker and outside the digest, so no existing
`REVIEWS.md` goes stale, and it degrades to a plain review that says the lens
was unavailable. Conformance section I (7 rows), including a digest comparison against a pre-lens copy of the producer and a derived cross-check against the skill's step table. New capability
`rule-set-lenses`. Additive; no conformance impact for host implementers, but a
host republishing the producer gets 1.3.0 from `install.sh`.

**One home for decision records, whoever writes them.** Bound planning skills
(`domain-modeling` via `grill-with-docs`, `improve-codebase-architecture`,
`wayfinder`) default to `docs/adr/`; the fleet keeps records in
`docs/decisions/`. `agentic-apps-workflow` 4.1.0 adds a *Decisions and domain
language* section that overrides those defaults machine-level: one home per
repository, numbering by the home's existing scheme, a record for every locked
decision on Medium/Large (hard to reverse + a real trade-off; surprise is
guidance, not a condition),
rejected alternatives always named, `CONTEXT.md` as the glossary, and no
per-repository skill configurator. Because that skill is not loaded on every
turn, `init-project` 2.2.0 also writes the repository's decision home and
`CONTEXT.md` into the instruction-file section (section-version 1.0.0 → 1.1.0):
whichever of `docs/decisions/`, `docs/adr/` and `adrs/` holds records
(README/index excluded), `docs/decisions/` if none, refused if several.
`spec/00-overview.md`'s ADR definition now points at the decision home. ADR-0031. Re-running the initializer updates an existing
section in place. New capability `decision-records`. Additive; no conformance
impact for host implementers. Repositories pick up the section by re-running
`~/.agenticapps/bin/init-project.sh` after `install.sh` republishes it.

**The rosters name only what can exist.** Five retired repositories were still
declared in four places on 2026-08-12 — `claude-workflow`, `codex-workflow`,
`opencode-workflow` and `pi-agentic-apps-workflow` (archived on GitHub
2026-08-05, checkouts deleted 2026-08-12), plus `agents-task-viewer` (retired
2026-08-10). No conformance impact for host implementers, because there are no
host implementers.

- **`reference-implementations/project-hooks/FLEET`** drops `agents-task-viewer`.
  `check-shims.sh` had reported `MISSING REPO` for it on every run since
  2026-08-10 — an absence line that could never be cleared.
- **`change-gate-conformance.sh` and `reviewer-cli-conformance.sh`** score a
  roster of 2 rather than 6: `core` and `shared-install`. Totals are unchanged
  at 162/0 and 38/0, because the four were already scoring nothing. **What the
  sweep proves is restated rather than quietly reduced** — two entries measure
  *publish drift*, whether the bytes this repo ships are the bytes an installed
  machine runs, and `scored 2 of 2` is not fleet coverage.
- **`tools/drift-report.sh` and `tools/drift-report.test.sh` are retired.** Its
  `HOSTS` array declared exactly the four host repositories and nothing else, so
  its final run scored **`OK: 0 · DRIFT: 0 · SKIP: 60`** — recorded here because
  after the deletion nothing can produce that number again. Canonical-prose
  drift is now measured by nothing; `spec/09` states why, and defers a re-scoped
  check until there is a host to scope it against rather than leaving the
  question implicit.
- **Pin-and-resolve is withdrawn whole.** The resolvable-but-not-attempted
  branch, `--resolve` on `change-gate-conformance.sh`,
  `reference-implementations/shared-install/resolve-core-artifact.sh` and
  `tools/resolve-core-artifact-conformance.sh` all go together. The resolver
  existed so a **host** repo's installer could publish core's artifacts from a
  pin instead of vendoring their bytes; core's own `install.sh` has never used
  it, publishing directly through `install-shared-artifact.sh`. Two plan
  reviewers independently refused an earlier draft that deleted the branch while
  keeping the resolver published — that would have left an interface whose
  safety rules had to be reconstructed from an old commit. **Those rules are not
  lost, they are moot**, and if pin-and-resolve ever returns they must return
  with it rather than be rewritten from memory: `spec/20` at commit `a15de90`.
- **`vestigial-surface-removal` gains one narrow carve-out**, because it exempts
  `tools/` and every test harness from deletion and therefore forbade three of
  the retirements above. A **record** documents what was true; an **instrument**
  measures a subject it declares, and one whose declared subject is *entirely*
  retired does neither. Three conditions must all hold — the subject is
  declared, every entry in it is retired, and no other input supplies a subject
  — so "nobody runs it" is not this condition, and neither is an empty roster on
  an instrument that also takes arguments.
- **Two requirements were citing `resolve-core-artifact.sh` in the present tense
  as the thing mapping the shared install to the reference implementation.** It
  never was, for core — that described the *host* install path. Corrected in
  `change-gate-enforcement` and `vestigial-surface-removal`; what the sentence
  supported is unchanged, since nothing resolved `gate/openspec-change-gate.sh`
  before the correction either. Found by obeying the scenario that requires the
  resolver mapping be read and named rather than assumed.

**Spec 2.0.0 → 2.1.0 — minor. §18's escape-hatch MUST is narrowed, because the
gate now blocks on a second condition.** `AGENTS.md` and `CLAUDE.md` are two
regular files with identical content rather than one file under a symlink, and
the equality the link gave by construction is now a pre-commit check: both names
must be readable, regular and byte-identical, judged from the staged index.
`init-project` goes 1.2.0 → **2.0.0** (it no longer moves, replaces, links or
deletes anything — its only write to an existing file is between the markers)
and the gate goes 2.0.0 → **2.1.0**.

§18 required a documented escape hatch for whatever a host blocks on. That MUST
had been vacuous since gate 2.0.0 — a red `validate` was the only blocker and a
hatch could release nothing — and a second blocker made it live again, demanding
a hatch for the one check whose value is that it has none. §18 now names both
conditions and says neither takes one.

**Conformance impact: none for a host that does nothing.** The change removes an
obligation and adds none, and §18 does **not** require hosts to implement the
pair check — that requirement belongs to the instruction file, and lives in the
gate script only because that is where the pre-commit surface is. A host that
re-vendors the gate gets the check; one that does not, does not.

The counter-argument, recorded rather than buried: a host that re-vendors gate
2.1.0 acquires a blocking condition it did not have, which looks like a break.
It is not one this section imposes. §18's own contract is that hosts vendor the
canonical script rather than reimplement it, so what the script blocks on is
already outside their control, and nothing in §18 obliges them to take the new
copy.

**Spec 1.6.0 → 2.0.0 — MAJOR. Core binds no database-security or design audit
skill, and the gate's escape hatch is gone.** Two conditional gate bindings are
removed. `database-security` and `db-pre-launch-audit` lose
`database-sentinel`, which was removed from every host on 2026-08-09 and which
no host declares any more. The design gate loses `impeccable` — that skill still
exists and stays installed on every host, but it is invoked **on demand** rather
than fired automatically on any UI change. `qa` is the only conditional binding
left.

**Conformance impact.** The gates are **not** removed from §02: they keep their
triggers and required evidence, §02's binding guidance becomes MAY, and §17
records that each fires only where a host has bound a skill. Restoring either is
a one-row change. But two gates stop firing for every consumer of this workflow,
so **prior-major conformance claims become obsolete per §09** and hosts citing
1.x must re-assert against 2.0.0. Nothing audits database security by default
any more; ADR-0030 records that loss and names the acceptor.

Also removed: **`GSD_SKIP_REVIEWS`**, the gate's documented escape hatch. It has
escaped nothing since gate 2.0.0 — its only remaining effect was suppressing
review NOTE lines, under a name promising to proceed without evidence that was
in fact present. §18 now forbids retaining a review-oriented hatch as a no-op.
The orphaned `gate/` directory and the duplicate `workflow-diagram.mmd` go with
it, and `workflow.mmd` no longer claims that reviews block.

**`spec/13-ts-declare-first.md` is retired.** The number stays vacant and nothing
is renumbered, per §15's precedent. Three earlier attempts argued from local
machine state and were wrong; what makes it legitimate now is that this release
is already major, so the three hosts that bind §13 must re-assert against 2.0.0
regardless — retiring it here imposes no break the release does not already
impose, and retiring it later would impose a second. §17's `ts-declare` → lint
mapping stands on its own.

ADR-0030 supersedes ADR-0011 and ADR-0012; both are left unedited.

**Spec 1.5.0 → 1.6.0 — minor. New `spec/21-installer-prerequisites.md`: an
installer asks before it changes software the workflow does not own.** Four
host installers hold two incompatible answers to the same question.
`codex-workflow` and `opencode-workflow` run `npm i -g @fission-ai/openspec`
when the CLI is absent, with no prompt; `claude-workflow` and
`pi-agentic-apps-workflow` print the command and never install. None of the
four offers. Nobody decided that — it accumulated, the way the three
unscoreable-target behaviours did before §20, and it gets the same remedy:
state the contract, then score it.

The boundary is **ownership, not location**. The test is whether a write could
change software the operator did not install by running this installer. A
global npm package could; `~/.agenticapps/bin/` could not, because nothing else
on the machine uses it. A location rule would have condemned all four
installers rather than the two with the defect, and would have put a prompt in
front of the mechanism `docs/PLAN-lightweight-fleet.md` step 2 designates as
the primary way core publishes an artifact.

**Conformance impact — MUST-level, and every host shipping an installer is
affected, though not all in the same way.** A host implementation must now:
declare its prerequisites and report by name each one that is absent; report
every file it writes into a directory this workflow owns; obtain explicit
acceptance before an install that crosses the ownership boundary, printing the
command first; read that acceptance from the terminal, treating only `y`/`yes`
as acceptance and empty, unrecognised and EOF input as declining; ask once per
install command rather than once per run; detect a non-interactive run by
standard input not being a terminal, and in that case report and stop rather
than installing or assuming satisfied; accept
`AGENTICAPPS_INSTALL_PREREQS=1` and `--install-prereqs` if it can install
anything, and never read their absence as acceptance; treat an out-of-date
prerequisite as an install requiring the same acceptance; redact credentials
from any command it prints; name every step it skipped and exit non-zero when
one was; and leave in place, while reporting, any prerequisite installed on the
operator's behalf when the workflow is removed.

**Offering is SHOULD, and that is the load-bearing exception.** An installer
that only detects and instructs is conformant. What the section forbids is
installing without asking, not declining to install at all — so
`claude-workflow` and `pi-agentic-apps-workflow` already satisfy the consent
requirement and gain only the reporting obligation on their
`~/.agenticapps/bin/` write.

**Two hosts are non-conformant today**, and plainly: `codex-workflow` and
`opencode-workflow` both reach an unguarded `npm i -g`. Both describe that
behaviour as deliberate in their own comments, so it should be reverted
deliberately rather than quietly. Their capability is preserved exactly — it
becomes what the opt-in does. This change edits no host repo; nothing breaks
until a host adopts, and adoption is that host's own change. Scored by
`tools/installer-prereq-conformance.sh`, which is subject to §20 and reports
statically undecidable rows as inconclusive rather than passing.

**`spec/12-authoring-conventions.md` 0.10.0 → 0.11.0 — minor. `AGENTS.md`
carries one host-neutral workflow section, whatever the agent count.** §12
gains a "Shared instruction files across hosts" subsection. Each host's setup
skill appends its own block to `AGENTS.md` without looking to see whether
another host already has, so a project with two hosts gets two near-duplicate
copies that then drift. With one host installed the flaw is invisible, which is
why the fleet was conformant by accident rather than by rule.

**Conformance impact — MUST-level, and hosts writing `AGENTS.md` are
affected.** A host implementation must now: carry at most one workflow section,
and exactly one whenever an agent is provisioned; check for the marker before
appending and not append a second block; keep host-specific detail in its own
directory (`.codex/`, `.opencode/`, `.pi/`); write no host-specific content into
the shared file beyond one frontmatter entry `agents: {<id>: <path>}` pointing
at its own file, outside the markers, with a repository-relative path; delimit
the section with the exact marker strings the section now states; converge from
a partial provision instead of reporting a no-op; on removal delete only what it
provisioned and remove the directory only if it empties; carry a section content
version and offer an update when the repo's section is older; and treat
`CLAUDE.md` as out of scope. A duplicate section is reported with line ranges,
never collapsed — the copies have drifted and the file records no provenance to
choose between them, so a report is not required to name which host wrote one.
A host identifier inside the section body is a warning, not a failure, drawn
from an enumerated denylist, and the per-agent entries are exempt.

**Six of these requirements came from the first plan review** (gemini, codex and
opencode, all REQUEST-CHANGES) and each fixed a contradiction the section
shipped with rather than adding scope. The marker literal was named only in the
design narrative, so a host implementing from the spec alone would have had to
invent it. Removal both deleted the agent's directory and preserved tool-owned
state inside it. Provisioning treated a directory without an entry as "already
present", so a half-provisioned repo could never converge. The denylist was
normative with its contents deferred, which would have let two hosts ship
different lists and both claim conformance. And the section had no update path:
first-writer-wins plus the byte-identical rule meant a repo provisioned from a
template citing GSD would cite it forever — the same drift this section exists
to stop, one level up. Concurrent provisioning is recorded as an accepted
limit.

These are MUSTs where the rest of §12 is SHOULDs. The distinction is the
failure mode: a host that appends a second block damages a file every *other*
agent reads, and the damage stays invisible until a second host arrives.

Two findings from the source material are folded into the text rather than
carried as rationale elsewhere. The marker was never the problem — all three
live host templates already write the same host-neutral marker
(`agentic-apps-workflow sections`), so hosts collide *because* the name is
shared and none looks first; a rename would fix nothing, and the shared name is
also why a duplicate cannot be merged mechanically. And the host-specific
surface is four values, not the three previously assumed: the host directory,
the binding repo, the invocation syntax, and the trigger-skill install root.

**Spec 1.4.0 → 1.5.0 — minor. §18's review clause becomes reported, not
enforced.** The spec now describes the gate that shipped. Gate 2.0.0 withdrew
blocking on review state; §18 and §17 were not swept for it, so core's own
normative text still required a block — `validate` green + no `REVIEWS.md` →
exit `2` — that the reference implementation does not perform. Every host
pinning that gate was thereby non-conformant with the spec it cites, and the
divergence was found by pi declining to pin the CI workflow template because
pinning it would import the contradiction.

What changed in §18: the truth-table rows for a missing `REVIEWS.md`, an
absent or malformed trailer, and a stale digest flip from **block/`2`** to
**allow + report/`0`**; "MUST enforce both clauses … Either alone is a block"
becomes a single blocking condition (`openspec validate --all`, including the
CLI being unavailable to answer it); `MUST NOT block on the count between the
floor and the preference` widens to the whole count; the `block before review`
scenario is inverted and renamed; the fail-open clause stops calling
allow-on-missing-review non-conformant, since that is now the policy; and the
escape-hatch requirement is restated for a gate with nothing review-shaped
left to escape. §17's stage-2 MUST, gate-mapping row, requirement and
`review before code` scenario follow, as does `docs/WORKFLOW.md`.

Two things are deliberately **not** changed. Every counting rule — verdict
and body, the closed vocabulary, section bounds, digest binding,
implementing-host exclusion — is retained verbatim, because a gate that
reports must count as accurately as one that blocked. And §18 now grants
blocking on review state as a **declared §09 host extension**, which is what
makes this a minor: a host that still blocks declares an extension rather
than becoming non-conformant. pi's `check-change-review.sh`, which hard-stops
at ≥2, is legal on that clause.

Conformance impact for host implementers: none required. A host citing 1.4.0
stays conformant with 1.4.0. A host citing 1.5.0 either reports on review
state or declares the stricter posture.

The rationale is not restated here — it is the gate 2.0.0 entry below, which
records what blocking cost and what it caught.

**Spec 1.3.0 → 1.4.0 — minor.** §20 is added and §00/§09 are amended to
declare its type. The addition is normative for **this repository's tooling
only**: `core-tooling-contract` sections bind the harnesses in `tools/` and
form no part of any host's conformance claim. No host becomes non-conformant,
no host's cited version is invalidated, and no host action is required.

The rest of this section is unchanged from before that bump: it touches
`tools/` and `reference-implementations/`, neither of which is normative spec
text — though the drift-report fixes surface a pre-existing §11 gap in
`claude-workflow` that does need a host change; see under *Fixed*.

### Added — §20 conformance harness reporting
- **`spec/20-conformance-harness-reporting.md`** (new section type
  `core-tooling-contract`). Two of the five conformance harnesses certified
  nothing while reporting success: given a target that did not exist they
  printed `SKIP`, scored zero rows and exited 0. `--family` was worse — it
  filtered absent hosts out of the roster before scoring, so after two hosts
  moved to pin-and-resolve the sweep silently scored 4 of 6 and printed
  success. A measurement tool that returns "pass" having measured nothing is
  the failure it exists to prevent.

  Five harnesses had three behaviours on an unscoreable target — count it,
  abort on it, skip it silently. Nobody decided that; it accumulated. §20
  decides it: never exit 0 with a scored total of zero; an explicitly named
  target that cannot be scored is a failure; unscoreable is three independent
  conditions with fixed precedence; roster mode declares its coverage on every
  run and names what it skipped and why.

- **`tools/conformance-harness-reporting.test.sh`** — the executable
  demonstration, per the `drift-report.test.sh` precedent.

### Changed
- **All five harnesses in `tools/`** now score absence rather than skipping it,
  report `UNSCOREABLE <label> — <reason>`, and carry a terminal backstop. The
  two single-target harnesses keep their `exit 2` abort, which §20 declares
  conformant rather than changing. `reviewer-cli-conformance.sh`'s
  explicit-path handling was already correct and is the reference the others
  were fixed against; it is untouched apart from gaining a reason and the
  roster coverage line.
- **`--family` reports `scored N of M`** and names a pin-and-resolve host as
  *resolvable, not attempted* rather than absent. An opt-in `--resolve` fetches
  and scores it; it is not the default, because resolution reaches a remote
  commit and fails closed, and a conformance tool that cannot run offline is a
  weaker tool.

**Downstream, deliberately:** a host CI that was green *because* a target was
missing will go red. That is the change working. `codex-workflow`'s `bin/` is a
gitignored cache and must be materialised before the harness is invoked rather
than relying on the silent skip. The `test -s` / `--check` workarounds in host
CIs become redundant and can be removed in follow-up.

### Added
- **`reference-implementations/shared-install/`** — the arbiter every host
  installer calls to write a versioned artifact into `~/.agenticapps/bin/`, plus
  **`tools/shared-install-conformance.sh`** (12 rows).

  Core had specified only *"refuse to downgrade"*. All four hosts implemented
  that correctly and the shared path was **still** not monotonic, because the
  arbitration is a read-compare-write with nothing held across it — two
  installers each deciding correctly against the same observed state let the
  later writer win regardless of version. **Per-host arbitration does not compose
  into machine-wide monotonicity.** Reported as
  [pi-agentic-apps-workflow#13](https://github.com/agenticapps-eu/pi-agentic-apps-workflow/issues/13);
  the same shape as [#41](https://github.com/agenticapps-eu/agenticapps-workflow-core/issues/41)
  one level down, where the *write* was unguarded rather than the *decision*.

  The contract is now stated as a postcondition — after any set of concurrent
  installs the path holds the newest version offered — and both the gate and
  `reviewer-cli` READMEs were corrected: they specified the necessary half of the
  rule and were silent on serialisation, which is why four correct
  implementations still raced.

  Mutual exclusion is `mkdir`-based (atomic on POSIX; `flock(1)` is absent on
  macOS), per-artifact so the gate does not serialise against `reviewer-cli`, and
  stale locks are broken by pid so one killed installer cannot wedge the machine
  permanently. Writes land via rename-into-place so an agent whose `PreToolUse`
  hook fires mid-install never reads a truncated script — the lock gives
  monotonicity, the rename gives readers integrity, and they solve different
  problems.

  The harness pins the distinction that matters: an implementation with correct
  arbitration and no lock **passes every arbitration row and fails monotonicity**
  (9/12). That gap is the defect, and it is why "we refuse downgrades" is not
  evidence of conformance.

  **No spec version change and no host action required by this entry** — hosts
  currently ship correct-but-unserialised arbitration and should adopt, but
  nothing they publish today is non-conformant to §18.

- **`reference-implementations/reviewer-cli/`** — core now publishes the reviewer
  wrapper too, plus **`tools/reviewer-cli-conformance.sh`** (14 rows) to score
  any copy. The change gate *consumes* review evidence; this is what *produces*
  it, and it was the same fork the gate had just been rescued from.

  Three divergent copies existed at the shared `~/.agenticapps/bin/` path with no
  version marker and no arbitration — `codex-workflow` 95 lines / 4 vendor arms,
  `pi-agentic-apps-workflow` 85 / 3, `opencode-workflow` 72 / 2, `claude-workflow`
  none. On 2026-07-25 a host installer delivered the correctly-arbitrated `1.2.2`
  gate and **in the same run** blind-installed a 3-arm wrapper over the 4-arm one;
  the next review asking for `opencode` got `unknown vendor`. The gate survived
  because it carries `# gate-version:` and every host arbitrates on it. This file
  had no marker, so the same installer run upgraded one shared artifact and
  downgraded the other.

  Not a gate bypass — a producer excluding its own host still had two vendors and
  §18's `>= 2` threshold held. It is a silent capability loss that surfaces
  mid-review, gets recorded as "reviewer unavailable", and proceeds with one
  fewer opinion.

  The canonical is a **merge, not a pick**: `pi`'s structure (stdin pinned inside
  `run_bounded` in one place covering both branches, explicit usage checks, the
  unbounded-run warning) with `codex`'s coverage (four arms, and the note that
  `opencode` is a *client not a provider* so the producer must record the
  resolved model). Neither copy was simply better. Ships at
  `# reviewer-cli-version: 1.0.0`; installers MUST refuse to downgrade.

  **No spec version change and no host action required by this entry** — §18's
  normative text is untouched and vendoring is offered, not mandated. Hosts that
  adopt should re-vendor; until then the fleet scores 58/70 (see the harness).
  Closes [#41](https://github.com/agenticapps-eu/agenticapps-workflow-core/issues/41).

- **Two conformance rows for defects no row covered** (31 → 33). Both are fixed
  in the canonical gate, so nothing was broken — but a future change could have
  regressed either and still scored every declared row green.

  - *`active change, evaluated from a subdirectory -> block`.* A gate that
    resolves `openspec/changes` against `$PWD` rather than `git rev-parse
    --show-toplevel` finds no active change from below the root and allows the
    edit, while logging a line that reads like a correct decision. A
    `PreToolUse` hook inherits the session's cwd, so this is the common case.
  - *`brace-free garbage stdin -> allow (fail-open)`.* The existing garbage row
    uses `not json {{{`, which is **not discriminating**: a gate whose JSON
    branch is guarded on `{` skips it and reaches a `TOOL<TAB>PATH` fallback
    that splits whitespace-only input into a plausible path and proceeds to
    policy — failing CLOSED on a parse error, the one posture §18 forbids.
    `not json at all` is the input that separates the two.

  Both rows were mutation-checked: each fails against a gate carrying the
  corresponding defect while the surrounding rows stay green. Reported from
  `codex-workflow`'s adoption (GAP-1 / GAP-4).
  Closes [#37](https://github.com/agenticapps-eu/agenticapps-workflow-core/issues/37).

- **`reference-implementations/openspec-change-gate/`** — core now publishes the
  §18 change-gate itself (script, `pre-commit` wrapper, CI workflow), plus
  **`tools/change-gate-conformance.sh`** to score any copy against §18's truth
  table. ADR-0022; closes [#32](https://github.com/agenticapps-eu/agenticapps-workflow-core/issues/32).

  **No spec version change and no host action required by this entry** — §18's
  normative text is untouched and vendoring is offered, not mandated. Recorded
  here because it changes what this repo *is*: `tools/drift-report.sh` measures
  hosts, and core now also supplies them.

  The prompting defect: five mutually divergent copies of the gate existed
  across the family, **none conformant**, in two lineages sharing no code. §18
  requires the gate be "demonstrable by direct script invocation with simulated
  payloads", but every copy hardcoded the `openspec` binary, so the block/allow
  rows could not be driven without a real populated OpenSpec repo — the contract
  was unverifiable as written, which is why the drift went unmeasured. Scored
  against the new harness:

  | Copy | Score |
  |---|---|
  | `reference-implementations/openspec-change-gate/` | **28/28** |
  | `claude-workflow/bin/` | 25/28 |
  | `pi-agentic-apps-workflow/bin/` | 18/28 |
  | `codex-workflow/bin/` · `opencode-workflow/bin/` | 16/28 |
  | `~/.agenticapps/bin/` (shared install) | 16/28 |

  Expect **host copies to start reporting failures against unchanged behaviour**
  — the harness is new, the defects are not. A hook-only gate was already
  non-conformant to §18's "real enforcement surface" clause; it now says so.

  The gate carries a **`# gate-version:`** marker (currently `1.2.0`) so host
  installers can arbitrate writes to the shared path and refuse to downgrade.
  Adopted from `claude-workflow`; **every host installer needs this check**, not
  just the one that had it — a host without it still clobbers.

  Two of the 28 rows exist because independent review caught the *first* version
  of this implementation scoring a clean 19/19 while carrying four bypasses,
  including an `openspec/` exemption that exempted `src/openspec/app.ts` and
  `/tmp/openspec/x.ts`. The rows had been drawn to match the code rather than
  the threat model. Recorded in ADR-0022 because the failure mode generalises:
  a composed implementation is only as good as the moment its inputs were
  measured.

  Note the shared-install race the issue documented: `claude-workflow`'s
  installer writes to `~/.agenticapps/bin/`, where every host's shim, `pre-commit`
  and pi's extension resolve — so whichever installer ran last owns the gate for
  every host. Re-vendoring closes it; the harness proves it closed.

### Changed
- **`reference-implementations/README.md`** — `opencode-workflow` moves from
  **0.4.0 → 0.9.1** (`full`), reflecting its adoption PR (host v0.4.0, migration
  `0007`). It binds §02 `plan-review` to the upstream `/gsd-review` command,
  declares §14 trivially conformant (no LLM prompt-building surface — the
  trigger cannot occur; §09 requires only that the host say so), and names its
  §08 drift guard in its instruction file per v0.9.0.

  Worth recording for the §08 history: this host's guarded-snapshot install was
  **non-conformant under pre-0.9.0 §08 for as long as it cited 0.4.0** — its
  claim, not its code, was the liability. The v0.9.0 amendment (written citing
  this host's ADR-0007 alongside `claude-workflow`) is what legitimized the
  strategy, so absorbing *retired* a violation rather than adding obligations.

  Fleet status after this: `claude-workflow` 0.9.0, `opencode-workflow` 0.9.1,
  `codex-workflow` 0.4.0. The fleet is no longer uniform.

  > **Correction (2026-07-19).** This entry originally added: "and
  > `codex-workflow` has the same pre-0.9.0 §08 exposure, since it too installs
  > from a snapshot." **That is false.** `codex-workflow` installs by **replay**
  > — its setup skill walks `0000`→latest step by step, it ships no
  > `check-snapshot-parity.sh`, and its CI runs only `migrations/run-tests.sh`.
  > Replay is §08's first-listed strategy, so the v0.9.0 amendment's drift-guard
  > obligation — which binds snapshot installers — never applied to that host,
  > and it had no §08 exposure to retire. Surfaced while auditing codex for its
  > 0.10.0 adoption.

### Changed

- **Gate 2.0.0 — REVIEWS NO LONGER BLOCK.** A plan review is worth running.
  Refusing to let anyone write code until one exists is a different claim, and
  it is the one that kept failing. Missing, stale, unverifiable and objecting
  review evidence are all reported now, on every invocation, and none of them
  blocks.

  **The gate blocks on exactly one thing: `openspec validate --all` not being
  green** (or the `openspec` CLI being absent, so the question cannot be
  answered). The distinction is error versus absence. A malformed spec delta is
  wrong on its own terms — local, instant, deterministic, no network, no vendor
  CLIs, no waiting. A missing review is a missing *opinion*: the change is not
  more broken for the absence of it, and the person best placed to judge whether
  that matters is the one being interrupted.

  Measured on this repository, blocking cost three rollbacks, a six-repository
  outage on 2026-07-30, and a migration whose stated precondition was announcing
  that outage in advance. What it prevented is not identifiable. The reviewers
  are third-party CLIs that are variously slow, rate-limited and prone to
  returning nothing, so the floor went unmet routinely for reasons bearing no
  relationship to the quality of the change — the block landed almost entirely
  on the wrong cases.

  **Counting is unchanged and still matters.** A gate that reports must count as
  accurately as one that blocked: "0 reviewers" printed over two real reviews is
  just as wrong when it is advisory. Every parser fix below is retained, and the
  reports now distinguish *no review yet* from *reviewed, but the artifacts have
  since changed* — a distinction that was invisible while the outcome was a
  block either way.

  MAJOR because any caller depending on exit 2 for an unreviewed change no
  longer gets it. `GSD_SKIP_REVIEWS` is vestigial and kept so existing exports
  do not error. **Three planning tasks dissolved rather than completed** — clear
  the fleet, announce the block, publish behind the announcement — all of which
  existed to manage the blast radius of the block and none of which improved a
  single review.

### Fixed

- **Gate 1.6.0 / producer 1.2.0 — the producer and the gate did not share a
  predicate, and the harness could not see it.** The change's whole thesis is
  that evidence the producer publishes is evidence the gate counts. Both
  scripts carried the marker `shared-predicate v1` and a comment asserting the
  two awk programs were byte-identical. They were not, and could not be — one
  parses an assembled file, the other a single body.

  Two ordinary vendor outputs broke it, each confirmed by execution:

  - **A level-2 heading above the verdict.** The gate closed a reviewer section
    at *any* level-1/2 heading, so `## Summary` — the commonest shape an LLM
    returns — discarded the verdict beneath it. Producer: `wrote 2 reviewer
    section(s)`, exit 0. Gate: `0/1 reviewers`, blocked. Gate 1.6.0 closes a
    section only at the next `## Reviewer:`; this is 1.5.0's own `### Findings`
    fix applied at the level it stopped short of.
  - **An unclosed code fence.** The gate tracks fence state across the whole
    file, so a truncated ``` from one vendor — what a token-capped or timed-out
    CLI routinely returns — swallowed every later section *and* the trailer.
    Producer 1.2.0 refuses such a body (`unbalanced-fence`) rather than the gate
    resetting fence state per section, which would reopen the fence-forging hole
    the gate currently closes. The body is dropped, never repaired: the record
    commits to reproducing vendor text verbatim.

  **Both shipped green at 55/55** because the producer harness advertised a
  `G. Cross-check — producer and gate agree on the same file` group that did not
  exist in the file. Nothing in the tree ever fed producer output to the
  verifier. Group H now does, and both defects are mutation-tested.

- **Gate 1.6.0 — the tasks-drift report the spec has required since 1.3.0 was
  never implemented.** §18 says the gate SHALL report when `tasks.md` has moved
  since review, and carries a scenario for it. No gate ever read the field: the
  producer wrote `tasks-digest` and nothing consumed it. Not blocking, not
  advisory — write-only, which is worse than absent because it reads as a
  control that exists. The harness scored 66/66 over it, because its one
  relevant row pinned the ALLOW half of the scenario, which a gate that never
  reads the field satisfies by doing nothing.

- **Substance had no grammar.** "Carries prose or data", backed by a list of
  excluded constructs, omitted the ones that mattered: a thematic break (`---`)
  or a bare `>` counted as a body, so `VERDICT: APPROVE` plus `---` passed the
  verdict-and-substance rule. Now a positive test — a body line needs at least
  one alphanumeric character — which has no enumeration to fall behind.

- **Producer 1.2.0 — `--implementing-host` accepted a trailing comma the gate
  rejects.** Word splitting drops a trailing empty field, so `claude,` yielded
  one element, reached the trailer, and was refused by the gate's anchored
  grammar with a message naming neither the trailer nor the comma. `,claude` was
  caught, so the bug was asymmetric as well as silent. The whole string is now
  matched against the gate's grammar before it is split.

- **Producer 1.2.0 — a symlinked `REVIEWS.md` was followed, not refused.** The
  change directory and every digest member were checked for links; the output
  path was not, and `cp` writes through one. `REVIEWS.md -> ../../../src/app.go`
  meant a successful review truncated `app.go` and replaced it with review
  prose, reported as success — and it is the one write the gate always exempts,
  so nothing downstream would have caught it. `mv` replaces `cp`, making the
  publish atomic.

- **shared-install 1.0.1 — `--allow-downgrade` glob-expanded.** Unquoted, the
  value was pathname-expanded as well as split, so `'*'` could authorise a
  downgrade from a directory containing a matching filename — against the
  "there is no wildcard" promise the flag is documented with.

- **Gate `Env:` documented `OPENSPEC_GATE_SELF` as live.** Dead since 1.5.0,
  which reads the implementing host from the trailer. The gate harness set it in
  every self-exclusion row, so that whole section passed on an unrelated
  mechanism; the rows are rewritten to declare the host where the gate reads it,
  with a control row proving they measure exclusion rather than the floor.

- **Gate 1.2.2 — two symlink escapes in the `openspec/` exemption.** Both
  pre-existing since 1.2.0 (verified by running the same reproducer against
  1.2.0 and 1.2.1 with identical results), so neither is a regression from the
  1.2.1 symlinked-root fix.

  - **`..` was collapsed textually before physical resolution.** Where a symlink
    inside `openspec/` precedes the `..`, the textual pass and the kernel
    disagree — `openspec/out/../victim` with `openspec/out -> /tmp/outdir` reads
    as `$ROOT/openspec/victim` (exempt) while the write lands in `/tmp`. Now
    resolves physically first; a `..` that survives forfeits the exemption
    rather than being guessed at, since it sits below a directory that does not
    exist and its destination is unknowable.
  - **The final path component was never resolved.** A symlinked artifact path
    (`openspec/changes/x/design.md -> src/app.go`) was exempted and the writer
    followed it, truncating code under an unsatisfied change. Now resolved when
    it exists and is a symlink. The not-yet-existing Write target that 1.2.1
    fixed is unaffected: `[ -L ]` is false for a path that does not exist.

  The comments in both places asserted the opposite of what the code did —
  claiming the textual-first order "keeps the escape rows blocked" (it keeps
  only the *bare* escapes blocked) and that refusing to resolve the last
  component prevented following a link out of the tree (it is what permitted
  it). Corrected; that was the more durable hazard.

  **Severity is lower than "escape" suggests.** Both need a symlink to already
  exist inside `openspec/`, which needs shell access — at which point the
  `PreToolUse` hook is bypassable by writing through bash anyway. `--pre-commit`
  and `--ci` were never affected: staged paths are repo-relative, git cannot
  stage a `..` component, and a staged symlink stores its target as the blob.

  Four harness rows added (33 → 37): symlink-then-`..`, an unresolvable `..`
  below `openspec/`, a symlinked artifact pointing at code, and a not-yet-
  existing artifact pinning the 1.2.1 behaviour. The first two defect rows fail
  against 1.2.1 and the third against a fix lacking the leftover-`..` guard, so
  each is load-bearing. **Hosts must re-vendor** — see
  [#34](https://github.com/agenticapps-eu/agenticapps-workflow-core/issues/34).
  Closes [#36](https://github.com/agenticapps-eu/agenticapps-workflow-core/issues/36).

- **`tools/change-gate-conformance.sh` inherited `OPENSPEC_GATE_SELF` from the
  environment it was measuring.** The vendoring README tells hosts to export the
  variable (step 5) and then run the harness (step 7); doing both in one shell
  scored a **fully conformant gate 30/31**. The two-reviewer row seeds `claude`
  and `codex`, so an ambient `OPENSPEC_GATE_SELF=codex` made the gate correctly
  drop one review, leaving one reviewer and a block — the row failed for a gate
  behaving exactly as specified. The harness now `unset`s it at the top; the
  section-E rows set it per-row as a command-scoped assignment and are
  unaffected. README steps 5 and 7 gained the matching warnings, including
  `env -u` rather than `VAR=` (set-but-empty and unset differ under `set -u`).
  Reported from `codex-workflow`'s adoption, where it bit the CI driver and then
  the workflow's own job-level `env:`.
  Closes [#37](https://github.com/agenticapps-eu/agenticapps-workflow-core/issues/37).

- **`tools/drift-report.sh` reported a false PASS on §04.** It grepped for the
  literal `13 Red Flags — STOP → DELETE → RESTART`, but `spec/04` rule 3 (since
  0.8.0) makes the heading's leading count **not normative** — a host appending
  a host-specific flag updates it to its own total. claude-workflow ships
  `## 14 Red Flags`, which no tracked file matched; the check stayed green only
  because two **gitignored scratch files** quoted the old phrase. The tool was
  enforcing a literal the spec explicitly declares non-normative. It now matches
  only the canonical, non-count portion of the heading.
- **`tools/drift-report.sh` accepted canonical prose from anywhere in a clone.**
  A repo-wide `grep -r --include="*.md"` meant a phrase in a migration, a test
  fixture, or a planning doc satisfied a conformance check — a host could gut its
  instruction file and still pass on a fixture's quotation. Checks now read each
  host's declared prose files only (`spec/09` items 1 and 4), which also removes
  the gitignored-scratch problem by construction rather than by an exclusion
  list. See ADR-0019.
- **`tools/drift-report.sh` scored repos that claim nothing.**
  pi-agentic-apps-workflow carried `implements_spec` in no file yet scored 12 OK,
  though `spec/09` item 4 says such a host "is unversioned and cannot claim any
  conformance level"; agenticapps-dashboard is a consumer that authors no
  canonical prose. Between them they contributed 27 of the report's 68 OKs. A
  missing or unversioned instruction file now reports `ERROR` and is not scored.

- **`tools/drift-report.sh` let a scaffolding payload satisfy §11.** §11 binds
  its block to the host's "primary project-instruction file (CLAUDE.md,
  AGENTS.md, …)". claude-workflow's block appears only in `templates/`,
  `setup/` and `migrations/0014` — payload it ships *into* consuming projects —
  so the old repo-wide grep reported OK while the host's own `CLAUDE.md` carries
  no §11 block at all. Checks now read the declared project-instruction file.

  **This surfaced a real conformance gap:** claude-workflow did not reproduce
  the §11 block in its own `CLAUDE.md`, and declared no §11 delta, while codex
  and opencode both carry it in `AGENTS.md`. Fixed by **claude-workflow#88**;
  until that merges the report shows it as DRIFT (3 checks), which is correct.
  With both merged: 45 OK / 0 DRIFT.

### Added

- **`tools/drift-report.test.sh`** — the first tests in this repo. 18 assertions
  driving `drift-report.sh` through its public interface against synthetic host
  clones (temp dirs; no network, no real clones). The three defects above
  shipped because nothing exercised the tool. T13 pins the payload-mirror case;
  T12 pins the report against depending on the caller's working directory.

### Removed

- **pi-agentic-apps-workflow** is retired as a host: removed from the
  `reference-implementations` table and from the drift report. Adoption was
  never pursued and the repo is no longer in use. It held no conformance claim
  to withdraw. Recorded under "Retired hosts" in
  `reference-implementations/README.md`.

## [Unreleased]

**No spec version change.** `reference-implementations/` and `tools/` are not
normative spec text. No host's conformance claim is altered *by this repo*.

### Changed

- **`pi-agentic-apps-workflow` is un-retired** and listed in the active table
  again, at **0.10.0 / `partial`**. ADR-0019 removed its row on the grounds that
  it carried `implements_spec` in no file (per §09 item 4, unversioned and unable
  to claim any level) and shipped no §11 canonical block. Both were fixed at host
  v0.2.0: §11 is vendored byte-identical to codex's and opencode's mirrors and
  injected into a new `AGENTS.md` behind a provenance anchor, and the trigger
  skill now carries `implements_spec: 0.10.0`. Its §01/§03/§04/§05 blocks were
  already verbatim.

  It claims `partial`, not `full`, and names its deltas as §09 requires — §10
  observability unsatisfied, §14 undeclared (likely trivially conformant but
  unaudited, so not assumed away), §15 unwired, §02 `plan-review` unbound, and
  a session handoff that is not host-scoped.

  Notably it was **built to §12's instruction-surface economy rather than
  migrated to it**: `templates/pi-md-sections.md` went 179 lines → the §11 block
  plus a trigger-skill pointer and a session-handoff pointer, in the same change
  that gave it a §11 block at all.

- **`codex-workflow` moves 0.4.0 → 0.10.0** (`full`), reflecting its adoption PR
  (host v0.9.0, migration `0012`). Two things landed together: §12's
  instruction-surface economy (`AGENTS.md` 269 → 120 lines; gate table, routing,
  session-handoff, §15 tail and the plan-review *procedure* moved to the
  lazily-loaded trigger skill, with the `PreToolUse` hook wiring untouched), and
  a citation reconciliation. The citation had been stale by six spec versions —
  0.5.0/0.7.0/0.8.0/0.9.0 were already satisfied by shipped implementation, and
  the one real gap was **§14 (0.6.0), a *declaration* gap**: no LLM
  prompt-building surface exists, but §09 requires the host to say so. The
  migration refuses to advance the claim unless the declaration lands first.

  With this the fleet is uniform again at **0.10.0**: `claude-workflow` 0.9.0 →
  pending, `codex-workflow` 0.10.0, `opencode-workflow` 0.10.0,
  `pi-agentic-apps-workflow` 0.10.0 (`partial`).

- **`tools/drift-report.sh` scores pi again** — added back to `HOSTS` as
  `pi-agentic-apps-workflow|skills/agentic-apps-workflow/SKILL.md|AGENTS.md`. It
  reports **15/15 OK**, taking the report to **60 OK / 0 DRIFT / 0 ERROR** across
  four hosts. `drift-report.test.sh` T8 is inverted rather than deleted: it still
  pins that the dashboard (a genuine consumer) is never scored, and now also pins
  that pi *is*. 18/18 tests pass.

## [1.3.0] — 2026-07-30

**Minor — §18 gains the counting terms the gate needed, and stops
contradicting itself about the reviewer floor.**

**Conformance impact.** A host conformant to 1.2.0's *behaviour* stays
conformant: the floor text is corrected to match enforcement that already
existed, and the new terms are additive. But **evidence produced under 1.2.0
becomes unverifiable** — every existing `REVIEWS.md` predates the trailer, so a
gate implementing 1.3.0 counts zero reviewers until each change is re-reviewed.
That wave is scheduled, not discovered: publish the producer, re-review, then
publish the gate.

### Fixed

- **§18 mandated ≥1 and ≥2 simultaneously.** The truth table (line 73) and the
  rationale said one; line 146 and line 174 still said two, so the section was
  not satisfiable as written and "the producer is non-conformant" was only half
  true. Both are corrected to the one-reviewer floor. The same stale floor is
  corrected in §17, §02, the CI workflow, the reviewer-cli README and its script
  header. Statements of *preference* (SHOULD ≥ 2) and the historical note on why
  the floor moved are deliberately left.

### Added

- **A verdict term in the truth table.** The reference gate's own source recorded
  that "§18's truth table has no verdict term, so a gate that blocked on this
  would be non-conformant" — accurate against the previous text, and the reason
  a heading with no review counted. A section is counted only with **a verdict
  and a body**; the vocabulary is closed and the grammar is specified to the
  byte. Both failure halves were observed in production: a bare
  `VERDICT: APPROVE` with no body on 2026-07-29T07:52:54Z, and a verdictless
  preamble the same week.
- **Recorded implementing-host identity**, read from the artifact rather than
  the evaluating process's environment — CI and pre-commit hooks routinely
  evaluate evidence some other host produced, so an environment-derived identity
  names the wrong party. Missing or unrecognised counts zero. Independence is
  claimed as *a different CLI*, not a different model.
- **A digest binding a review to what was reviewed.** An amended change
  previously kept its old `REVIEWS.md` with the gate unable to tell — a hole
  walked through twice in one session. Stated as drift detection, **not**
  authenticity: it is computable by anyone holding the same artifacts and does
  not resist forgery.

## [1.0.0] — 2026-07-24

**Major release — the first. Breaking: the GSD-engine front end is replaced
by the OpenSpec + Superpowers front end.**

**Conformance impact.** A host claiming a **0.x** version is **unaffected** and
remains fully conformant at its cited version — 1.0.0 does not retroactively
invalidate it (§09 "Two front ends coexist"). A host that wants the new
behavior adopts 1.0.0 by satisfying the four new sections and stamping
`implements_spec: 1.0.0`. No host cites 1.0.0 yet; the whole fleet stays at
0.10.0. This is a major because the §02/§07 review gates are remapped and the
front-end lifecycle changes — a host cannot claim the new behavior while
implementing the old gates.

**Grounded in a measured pilot, not a hypothesis.** The 2026-07-24 cParX pilot
(`PILOT-REPORT.md`) ran a real task end-to-end through the new lifecycle; the
retargeted gate blocked a code edit before review and permitted it after, and
an adversarial reviewer caught a real spec defect *before code*. Measurements
in `MEASUREMENT.md`.

### Added

- **§16 — OpenSpec spec slot.** Three-slot model (`specs/` durable truth,
  `changes/` deltas, `archive/` history), two-part done-ness rule (delta folded
  **and** `validate --all` green), and the bind-upstream rule (OpenSpec is a
  per-host upstream tool, not re-ported). The installed CLI is authoritative
  over this prose where they disagree.
- **§17 — Lifecycle & gate mapping.** propose → validate → Superpowers-execute
  → archive; `archive ≠ ship`; and the table mapping every §02 gate to
  collapsed / retained / conditional. `plan-review` + `spec-review` collapse
  into `validate`; `code-review`/`tdd`/`verification`/`security` retained;
  `security` always; design/db/qa conditional; §13 declare-first → lint.
- **§18 — Retargeted change-gate.** The 0.x `PreToolUse` plan-review hook
  retargeted from "`*-PLAN.md` without `*-REVIEWS.md`" to "active OpenSpec change
  without validation + review", with a normative exit-code truth table
  (0 allow / 2 block; OpenSpec-artifact writes exempt; escape hatch; fail-open
  on garbage; validate-green **and** ≥2 reviewers required).
- **§19 — Spec-vs-process placement & Linear coupling.** The "product guarantee
  vs way of working?" test; capabilities merged-not-mirrored from phases; Linear
  coupled loosely by convention, never synced.
- **ADR-0021**, `docs/WORKFLOW.md` (the explainer),
  `docs/recipes/0001-planning-to-openspec.md` (the migration recipe, three
  tiers + Tier-1 script + git-ref fixture contract), `PILOT-REPORT.md`, and
  `MEASUREMENT.md`.

### Changed

- **§02 (hook taxonomy) and §07 (two-stage review) are remapped, not deleted.**
  Each gained a banner: normative as written for 0.x hosts; read through §17's
  gate mapping for 1.0.0 hosts. Their `spec_version` frontmatter bumped to
  1.0.0 (the banners are the change).
- **§00 (overview)** — added the v1.0.0 trajectory paragraph, a `Change`
  glossary term, and §16–§19 to the section lists. **§09 (conformance)** — the
  two-front-ends coexistence rule and §16–§19 added to the declarative-MUST
  list.

### Notes

- **gitnexus** has no normative binding in the core spec (a grep of `spec/` and
  active ADRs finds only one incidental historical mention in ADR-0019). The
  GSD-era gitnexus *host* binding retires on a host's adoption of 1.0.0; nothing
  in §16–§19 references it.
- **The migration recipe is a reference, not a shipped migration.** This repo is
  spec-only prose and ships no runnable `migrations/` chain; the executable
  `run-tests.sh` git-ref fixture is the adopting host's deliverable (cParX
  first). Host-level: claude-workflow's ADR-0003/0007/0009 and
  `docs/standards/gsd-binding-and-planning.md` are superseded in that host on
  adoption.

## [0.10.0] — 2026-07-19

Additive minor release, SHOULD-level. One new §12 convention; **no canonical
prose reworded and no §11 bytes changed**. Hosts at 0.9.x remain conformant
for their 0.9.x claims and need take no action to keep them.

### Added

- **`spec/12-authoring-conventions.md` — "Instruction-surface economy (eager
  vs lazy)."** §12 already governed *where in* the always-loaded instruction
  file behavior-critical prose sits; it said nothing about *what belongs in
  that file at all*, and the fleet split on the question. A host **SHOULD**
  now keep its always-loaded file (`CLAUDE.md` / `AGENTS.md`) to the §11
  canonical block plus a short pointer to the trigger skill, and **SHOULD**
  place content only needed once a code task is underway — the §02 gate-binding
  table, task-size routing, the §15 ritual tail, session-handoff, and
  gate-procedure prose — in the lazily-loaded trigger skill or a
  workflow-config. Hook *wiring* stays wherever the runtime needs it; only the
  explanatory prose moves. §01/§03/§04 **MAY** move to the trigger skill, or
  stay eager if the host judges the budget affordable.

  The always-loaded file is re-billed on every turn, including turns that never
  touch code, and padding it pushes the §11 block toward the mid-context
  position the existing placement advisory exists to avoid (Liu et al., 2023).
  `claude-workflow`'s 98-line §11-only `CLAUDE.md` is named as the reference
  shape. Rationale and rejected alternatives — a MUST, host discretion, a hard
  token budget — in **ADR-0020**.

- **`adrs/0020-instruction-surface-economy.md`** (Accepted, 2026-07-19).

### Changed

- **`spec/12`** — Conformance gains one SHOULD bullet for the new convention;
  the section's claim version advances `0.4.0` → `0.10.0`. The existing
  branchy-workflow bullet's "at or after 0.4.0 adoption" anchor is unchanged.
- **`spec/00-overview.md`** — §12's v0.10.0 addition recorded in the version
  history; `spec_version` → 0.10.0.
- **`spec/09-conformance.md`** — `spec_version`, the "at version" line, the
  `implements_spec` citation example, and the claimable-version list advance to
  0.10.0 (the list also backfills the previously omitted `0.9.1`).
- **`reference-implementations/README.md`** — "Current spec version" → 0.10.0.
  Host rows untouched per convention; they move via each host's adoption PR.

### Conformance impact

- `claude-workflow` **already satisfies** the new SHOULD (its `CLAUDE.md` is
  the reference shape). No action; it may re-assert at 0.10.0 opportunistically.
- `codex-workflow` and `opencode-workflow` adopt by slimming their ~220–250-line
  `AGENTS.md` and bumping `implements_spec`, each via its own migration and
  adoption PR.
- A host that ships a heavy always-loaded file at 0.10.0 is below this SHOULD
  but **not non-conformant overall**, exactly like the existing branchy-workflow
  SHOULD.
- `tools/drift-report.sh` is unaffected: it scores canonical-prose blocks, and
  none changed.

## [0.9.1] — 2026-07-15

Patch — clarification only, no conformance impact. A host conformant at 0.9.0
remains conformant at 0.9.1.

### Fixed
- **`spec/08-migration-format.md` §Concept** — the migration-selection sentence
  said the update flow applies migrations "whose `from_version` is newer than
  the project's installed version." That is wrong and contradicted the file's
  own per-field rules (§Frontmatter: skip when installed `<` `from_version`;
  §Skip cases: skip when installed `≥` `to_version`). Taken literally, a project
  at 2.4.0 would skip the 2.4.0→2.5.0 migration (its `from_version` is 2.4.0,
  not *newer*) and could never advance. Reworded to select by "not yet applied"
  (`to_version` newer than installed), consistent with the normative table.

## [0.9.0] — 2026-07-14

Additive minor release. One declarative contract relaxed; no canonical prose
reworded. **Hosts at 0.8.0 remain conformant with no action** — the §08 change
only widens what satisfies an existing MUST; it tightens nothing.

### Changed

- **`spec/08-migration-format.md`** — the setup flow's **end state** is now
  normative; the mechanism is not. The section previously required migrations be
  stored "in a single directory consumed by both setup and update flows", which
  read as: setup reaches the current version by replaying `0000`→latest.

  That assumed every migration chain is shell-replayable. A chain containing
  **prose, agent, or interactive steps cannot be** — a step whose apply is "the
  agent composes prose appropriate to this project" or "ask the user which stack
  they want" has no mechanical equivalent, so a script replaying it either hangs
  or silently produces a different shape than the chain describes. `claude-workflow`
  (host ADR-0036, host issue #74) and `opencode-workflow` (its ADR-0007) both hit
  this and both independently shipped the same answer: install a prebuilt snapshot
  from setup, and run a CI guard proving the snapshot equals the chain's end state.
  Under §08 as written, both were non-conformant on a MUST — including the host
  that authors this spec's canonical prose.

  v0.9.0 states the guarantee §08 actually wanted instead of the mechanism that
  happened to deliver it. Setup **MUST** produce an end state equivalent to a full
  `0000`→latest replay, by one of two conformant strategies:
  - **replay** — setup applies every migration from `0000-baseline` forward; or
  - **snapshot** — setup installs a prebuilt artifact assembled from the same
    sources, **PROVIDED** a drift guard runs in CI and fails the build when the
    snapshot and the sources disagree.

  A host choosing snapshot **MUST** name its guard in its instruction file. The
  update flow's obligation is unchanged: it consumes the single `migrations/`
  directory directly.

  The guard is the load-bearing half. §08's original concern — one source of truth
  for "what does v1.3.0 look like on disk", no divergent code paths — is unchanged
  and still binding. A guarded snapshot is not a second source of truth; it is a
  build artifact of the first one, and the guard is what makes that claim checkable
  rather than merely asserted. An **unguarded** snapshot is still non-conformant.

  The Concept section was rewritten accordingly (it cited ADR-0013, which assumed
  replayability), and `spec_version` advanced `0.1.0` → `0.9.0` — its first change
  since the spec's initial population.

- **`spec/09-conformance.md`** — **§09 said "Section 02 enumerates 15 gates"; it
  enumerates 16.** The count was never updated when the `plan-review` gate landed
  at v0.5.0. Corrected in both places it appeared (the `full` gate-binding
  requirement and the "Allowed extensions" allowance, which said "beyond the 15").
  No gate changed; this is a documentation defect, not a conformance change — a
  host that bound all applicable gates was already conformant. Version references
  and the `implements_spec` citation example advanced to 0.9.0.

- **`spec/00-overview.md`** — §08's v0.9.0 amendment added to the version history.
  `spec_version` advanced to 0.9.0. Also dropped a stale count in the glossary
  ("The four ADRs in `adrs/`" — there are nine).

- **`adrs/0013-migration-framework.md`** — Status annotated and a superseded-in-part
  note added to its "Setup ⊕ update unification" section. ADR-0013's decision (the
  migration framework itself) stands unamended; only its replayability assumption
  is superseded.

- **`reference-implementations/README.md`** — the `claude-workflow` row was two
  releases stale and factually wrong in two ways. It claimed spec **0.3.0** (now
  **0.9.0**, `full`, audited 2026-07-14 per host ADR-0040) and credited the
  `add-observability` skill as shipping from that repo — the skill was **removed at
  claude-workflow's 2.0.0** (`217baec`) and now lives in the standalone
  `agenticapps-observability` repo. The new row states §10/§14 as **delegated** to
  that skill (satisfied MUSTs per §09, not deltas), §15 as wired at all three ritual
  triggers, and the snapshot install as conformant under §08 as amended here. Header
  "Current spec version" advanced to 0.9.0 (its trailing "to 0.7.0" cross-reference
  had also been left behind by the 0.8.0 release).

### Added

- **`adrs/0018-snapshot-install-conformance.md`** — records the §08 decision: the
  end state plus a mechanical guard is normative, the mechanism is not. Rejects
  forcing replay (impossible for prose/agent/interactive chains — it would mean
  deleting the scaffolder's actual value to preserve a mechanism the spec only ever
  wanted for its guarantee), leaving §08 as-is and letting the reference
  implementation carry a permanent `partial` (makes `full` structurally unreachable
  for the host authoring the canonical prose, and strands `opencode-workflow`'s
  existing `full` claim as quietly false), permitting snapshot without a guard (the
  one shape that genuinely reintroduces the divergent-shape risk), and specifying
  the guard's implementation (the same error as freezing replay, one level down).
  Supersedes ADR-0013's replayability assumption.

### Host-implementer actions

- **A replaying host needs no action.** Replay remains fully conformant and is
  still the first-listed strategy. A host at 0.8.0 may claim 0.9.0 on its next
  audit with no implementation change.
- **A host that installs from a snapshot** (`claude-workflow`,
  `opencode-workflow`) must, to claim 0.9.0: ensure its drift guard **runs in CI
  and fails the build** on disagreement — a guard that exists but is not wired into
  CI does not satisfy the MUST — and **name the guard in its instruction file**.
  Both hosts already ship a `check-snapshot-parity.sh`; the new obligation is that
  the guard be named where a reviewer can find it.
- **A host staying at its current claim needs no action at all.**
  `implements_spec` names the version the host claims; a host citing 0.4.0 remains
  conformant at 0.4.0.
- **No host needs to act on the §09 gate-count fix.** It corrects the spec's own
  description of section 02, which is unchanged.

### Known gap

- **`tools/drift-report.sh` has no notion of setup strategy** and does not check
  the §08 equivalence obligation, the guard's existence, or its CI wiring. Nothing
  in this repo can independently verify a host's snapshot equals its chain end
  state; the spec takes the host's guard at its word. A §09 review-check block for
  snapshot hosts (mirroring the §15 knowledge-capture checks) is deferred until a
  third host ships the pattern — see ADR-0018 Follow-ups.
- **The 0.8.0 known gap is unchanged and still open.** `drift-report.sh`'s §04
  check greps the literal `13 Red Flags — STOP → DELETE → RESTART` heading, so it
  still reports DRIFT for a host that legitimately appends a flag and updates the
  count per the 0.8.0 rules — which `claude-workflow` now does (its host-specific
  flag sits at position 14). That finding is **expected and is a defect in the
  check, not in the host**. Deliberately not fixed here; tracked separately.

## [0.8.0] — 2026-07-14

Additive minor release. One section clarified; no canonical prose reworded.

### Changed
- **`spec/04-red-flags.md`** — the section contradicted itself. It required
  hosts to "reproduce the block below verbatim" *and* stated that "adding red
  flags is permitted". No host could satisfy both: appending a 14th flag
  necessarily changes the heading count, the numbering, or both. A host that
  exercised the permission was non-conformant under the verbatim rule; a host
  that honored the verbatim rule could not exercise the permission.

  v0.8.0 makes the permission usable by scoping what "verbatim" binds:
  - Host-specific flags MUST be **appended after** the canonical 13 (position
    14+). Inserting one between canonical flags is now explicitly forbidden.
  - The canonical 13 therefore keep positions **1–13**, in the listed order,
    with the listed wording.
  - The heading's **leading count is not normative** — a host that appends
    updates it to its own total (`## 14 Red Flags — STOP → DELETE → RESTART`).
    The rest of the heading stays canonical and MUST NOT be reworded.

  Rationale: pinning the canonical 13 to positions 1–13 keeps the block's first
  thirteen numbered lines byte-identical across hosts, so conformance is an
  exact match rather than an order-preserving subsequence search that has to
  strip numbering first.

  **The 13 canonical flags are untouched** — no wording, no order, no
  additions. This is a clarification of the rules *around* the block, not a
  change to the block. Per the versioning policy a reworded canonical block
  would be a major; this is not one.

### Host-implementer actions
- **A host that adds no red flags** (`codex-workflow`, `opencode-workflow` —
  both reproduce the canonical 13 exactly) needs **no action**. It is already
  compliant with the 0.8.0 rules and may claim 0.8.0 on its next audit.
- **A host that inserts a host-specific flag between the canonical 13** must
  move it to the end. Known case: `claude-workflow`'s `skill/SKILL.md` carries
  `8. /gsd-review skipped — no {phase}-REVIEWS.md artifact`, which renumbers
  canonical 8–13 into 9–14. Moving it to position 14 restores canonical
  numbering; its heading may stay `## 14 Red Flags — …` (the count is not
  normative). All 13 canonical flags are already byte-identical there, so this
  is a reordering, not a rewrite.
- **A host staying at its current claim needs no action at all.**
  `implements_spec` names the version the host claims; a host citing 0.4.0
  remains conformant at 0.4.0. All three scaffolders currently cite 0.4.0.

### Known gap
- **`tools/drift-report.sh` does not yet implement these rules.** Its §04 check
  greps the literal heading `13 Red Flags — STOP → DELETE → RESTART`, so it
  still reports DRIFT for a host that legitimately appends a flag and updates
  the count — including `claude-workflow` after it complies. Its other two §04
  checks are substring matches (`Code written before the test`, `This case is
  different because`), which match reworded flags too and therefore pass on
  prose that violates "with the listed wording". Deliberately not fixed here:
  the check should assert the thirteen canonical flag lines rather than the
  heading. Tracked separately.

### Added — registry and tooling

Shipped alongside the §04 clarification; no conformance impact of their own.

- **`reference-implementations/README.md`** — row for
  [`opencode-workflow`](https://github.com/agenticapps-eu/opencode-workflow)
  (scaffolder for opencode, spec **0.4.0**, `full`). The host has been shipping
  since its fork from `codex-workflow` but was never registered here, so it was
  absent from the adoption table and invisible to every fleet-level check.
- **`tools/drift-report.sh`** — `opencode-workflow` added to `HOSTS`. It passes
  all 15 canonical-phrase checks (§01, §03, §04, §05, §11) on first inclusion.

### Fixed
- **`tools/drift-report.sh` resolved no hosts at all.** `HOSTS_DIR` defaulted to
  a hardcoded `~/Sourcecode`, which silently stopped resolving once the repos
  were reorganized into per-family subdirectories (`~/Sourcecode/agenticapps/…`).
  Every host reported `SKIP: not cloned` and the summary read `0 OK / 0 DRIFT /
  60 SKIP` — a green-looking report that had in fact checked nothing. The default
  now derives from `BASH_SOURCE` (the spec repo's parent, where the host clones
  are siblings), so it stays correct wherever the family tree lives. An explicit
  path argument is unaffected.

  With the path fixed, the report resolves for the first time: **67 OK / 8 DRIFT
  / 0 SKIP**. The 8 findings are advisory and pre-existing —
  `pi-agentic-apps-workflow` (3, §11) and `agenticapps-dashboard` (4, §04 + §11)
  are expected (adoption pending / consumer-only, no ritual surface). The one
  worth a look: **`claude-workflow` is missing §04's `13 Red Flags — STOP →
  DELETE → RESTART`** despite being the source of canonical prose and claiming
  `full`. Not addressed here — flagged for its own PR.

## [0.7.0] — 2026-07-06

Additive minor release. One new conditional spec section and one ADR.
Hosts at v0.6.0 remain conformant for v0.6.0 claims; hosts wishing to
claim v0.7.0 wire the knowledge-capture trigger points and skip
behavior per the host-implementer actions below. Repos opt in
individually; a repo that never opts in is conformant-by-skip.

### Added

- **`spec/15-knowledge-capture.md`** — declarative contract for
  capturing transferable learnings into the operator's Obsidian vault
  as a cross-repo, human-readable memory (one note per repo). Six
  requirements: three MUST-level trigger points (session handoff, plan
  completion, phase completion — each as the final step of its ritual,
  after the ritual's artifact is committed, never failing the ritual);
  destination resolved exclusively from an opt-in `knowledge_capture`
  block in `.planning/config.json` (`enabled`, `note`) — vault paths
  hardcoded in host skill logic are non-conformant; silent graceful
  skip (one info line, no error, no folder creation) when the block is
  absent, disabled, or the note's parent folder does not exist (other
  machines, CI, containers); a note schema mirrored from the
  vault-side `CLAUDE.md` (curated `## Key Learnings` targeting ~10–20
  items; append-only newest-first `## Log` with
  `### YYYY-MM-DD — <handoff|plan|phase> — <short title> (<host>)`
  headings; create-from-template on first write); a selectivity bar of
  1–5 transferable learnings per trigger with nothing-qualifies →
  write nothing (status updates, plan restatements, and facts already
  in ADRs/handoffs do not qualify); and vault-safety rules (touch only
  the configured note; no secrets, no client-confidential data).
  Architecture: contract in core, generators in hosts — the two-layer
  shape §10 / ADR-0014 established for observability.
- **`adrs/0017-knowledge-capture-obsidian.md`** — records the decision
  to lift learnings out of per-repo `session-handoff.md` (where they
  are overwritten and never cross repos or hosts) into a per-repo
  vault note, the per-repo-config / no-hardcoded-paths stance, the
  rejected alternatives (handoff-only, family wiki, central memory
  service, hardcoded paths), and the consequence that the external
  path dependency is opt-in and machine-local while downstream hosts
  must mirror via their own migrations.

### Changed

- **`spec/09-conformance.md`** — §15 added to the `full`
  declarative-MUST list with its wired-per-host / activated-per-repo
  rule; new "Knowledge-capture checks (§15)" block naming the three
  review checks (trigger wiring present in host ritual instructions,
  config block honored with no hardcoded vault path, graceful-skip
  behavior); version references advanced to 0.7.0.
- **`spec/00-overview.md`** — §15 added to the declarative-contract
  index and the version history; `spec_version` advanced to 0.7.0.
- **`reference-implementations/README.md`** — "Current spec version"
  header advanced to 0.7.0 (it had been left at 0.4.0 through the
  0.5.0/0.6.0 releases). Host rows untouched — hosts move themselves
  via their own adoption PRs.

### Host-implementer actions

- A **consumer-only** host (e.g. the dashboard) has no ritual surface
  and is trivially conformant — no action.
- A host with session-handoff / plan / phase rituals claiming v0.7.0
  wires the knowledge-capture write as the final step of each of the
  three rituals, reads the destination from the repo's
  `knowledge_capture` config block, and implements the silent skip.
  Propagation machinery (the `claude-workflow` / `codex-workflow` /
  pi migrations and config-template updates) is a separate brief that
  depends on this section.
- **Repos** opt in by adding the `knowledge_capture` block to
  `.planning/config.json` on machines where the vault exists. No
  repo-side action is required to stay conformant.

## [0.6.0] — 2026-06-17

Additive minor release. One new conditional spec section and one ADR.
Hosts at v0.5.0 remain conformant for v0.5.0 claims; hosts wishing to
claim v0.6.0 satisfy §14 for each LLM-prompt-building stack, or declare
the trivial / single-shot delta per the host-implementer actions below.

### Added

- **`spec/14-prompt-injection.md`** — declarative contract,
  architecture-first, for projects that build LLM prompts from
  non-self-authored values. Seven requirements with per-language
  bindings: trust classification at the call site (tenant-untrusted /
  tenant-trusted, fail-closed); static CI enforcement (TypeScript
  custom ESLint rule, Go `go/analysis` analyzer, with the inline-only
  v1 limitation documented per host); a refreshable untrusted-input
  registry; runtime trust separation via a `fenceUntrusted` contract;
  output schema-validation plus a leak canary; least privilege
  (allowlist + confirmation) for tool-calling agents; and a dynamic
  (input × attack-family × payload) regression matrix with model-drift
  pinning. Includes a "Detection is the weakest layer" prose block
  naming detection as defense-in-depth only, never a guarantee.
  Provenance: generalized from `fx-signal-agent`'s REQ-SEC03 / D-05
  tenant-untrusted tagging and D-06 attack-matrix test into a
  stack-agnostic contract, the way §10 generalized the observability
  wrapper.
- **`adrs/0016-prompt-injection-defense.md`** — records the decision to
  lift the fx-signal-agent pattern into a portable spec section and the
  architecture-first stance (detection is the weakest layer; the
  load-bearing guarantees are trust separation, output validation, and
  least privilege).

### Changed

- **`spec/02-hook-taxonomy.md`** — the `security` gate (which already
  fires on LLM trust boundaries) now requires SECURITY.md to record §14
  conformance evidence when the changeset touches an LLM prompt-building
  path; `spec_version` advanced to 0.6.0.
- **`spec/09-conformance.md`** — §14 added to the `full` declarative-MUST
  list with its conditional-applicability rule (hosts with no LLM
  prompt-building surface are trivially conformant via a spec delta);
  version references advanced to 0.6.0.
- **`spec/00-overview.md`** — §14 added to the declarative-contract
  index and the version history; `spec_version` advanced to 0.6.0.

### Host-implementer actions

- A host with **no LLM prompt-building surface** (e.g. the dashboard)
  declares §14 N/A under "Spec deltas" and remains conformant.
- A host with a **single-shot** surface (prompt → JSON, no tool
  dispatch) satisfies 14.1–14.5 and 14.7 and records 14.6 (tool
  least-privilege) as N/A.
- A host with an **LLM prompt-building surface** claiming v0.6.0
  satisfies §14.1–14.7 for each such stack. Propagation machinery (the
  `claude-workflow` migration + `add-injection-guard` generator) is a
  separate brief that depends on this section.

## [0.5.0] — 2026-06-03

Additive minor release. (Backfilled 2026-06-17 — the 0.5.0 spec change
shipped without a CHANGELOG entry; reconstructed from `00-overview.md`
and the git history for a coherent version record.)

### Changed

- **`spec/02-hook-taxonomy.md`** — added the `plan-review`
  pre-execution gate, specifying the robust phase-resolution order and
  the grandfather rule for phases planned before the gate existed.
  Hosts claiming v0.5.0 bind the new gate where its trigger condition
  can occur.

## [0.4.0] — 2026-05-20

Additive minor release. Three new spec sections and one host-agnostic
ADR placeholder. Hosts at v0.3.2 remain conformant for v0.3.2 claims;
hosts wishing to claim v0.4.0 satisfy the new sections per the
host-implementer actions block below.

### Added

- **`spec/11-coding-discipline.md`** — canonical-prose section with
  four short rules (Think Before Coding, Simplicity First, Surgical
  Changes, Goal-Driven Execution), each followed by 5–6 anti-pattern
  bullets the rule prevents. Provenance: distilled from public
  discussion of recurring failure modes in coding-agent output
  (Karpathy, 2025-2026), as gathered in the community skill
  collection `multica-ai/andrej-karpathy-skills`. Hosts updating to
  v0.4.0 MUST reproduce the canonical block verbatim in their
  primary project-instruction file (CLAUDE.md, AGENTS.md, or
  equivalent).
- **`spec/12-authoring-conventions.md`** — declarative contract for
  authoring host SKILL.md, AGENTS.md, and contract spec files. Three
  SHOULD/MAY-level requirements: SHOULD render branchy workflows as
  Mermaid `flowchart` diagrams with explicit cycle/fallback paths
  and a REPORT terminal; SHOULD keep judgment-heavy passages in
  prose; MAY combine both within a single section. Plus an advisory
  on placement of behavior-critical prose given known
  long-context-attention drop-off. Cites Xiao et al., *FlowBench*
  (EMNLP 2024 Findings, arXiv:2406.14884) and Liu et al., *Lost in
  the Middle* (arXiv:2307.03172, TACL 2024).
- **`spec/13-ts-declare-first.md`** — declarative contract for a
  host-provided `ts-declare-first` skill (host-named equivalents
  permitted). SHOULD-level for hosts that target TypeScript
  projects. Defines a three-phase discipline: Phase 1 produces a
  `declare`-only type-surface file with zero implementation bodies;
  Phase 2 produces tests that import and exercise the declared
  surface and fail in the expected way; Phase 3 produces the
  implementation whose exported signatures match the declarations
  exactly. Piggy-backs on §06 for evidence shapes; integrates with
  the §02 `verification` gate; MUST NOT collapse Phase 1 and Phase 3
  into a single commit.
- **`adrs/0015-secret-scanner.md`** — placeholder ADR. Status:
  Proposed; Decision: **TBD pending evaluation in claude-workflow's
  `feat/v1.14.0-workflow-additions` branch**. Reserves the ADR
  number and gives the downstream evaluation a stable target file to
  populate with the benchmark outcome. Context captures the
  candidates (`gitleaks` vs `betterleaks`) and the four evaluation
  criteria the populated Decision must address (true-positive
  recall, false-positive rate, migration cost, CI runtime).

### Changed

- **`spec/00-overview.md`** — section-list updated to include §11 as
  canonical prose and §12, §13 as declarative contracts. Explanatory
  paragraph extended to cover the v0.4.0 additions. Frontmatter
  `spec_version` bumped to 0.4.0.
- **`spec/09-conformance.md`** — §11 added to the canonical-prose
  list (item 1 under `full`); §12 and §13 added to the declarative-
  MUST list (item 2 under `full`), with §13 noted as
  TypeScript-target-only. `implements_spec` citation-format example
  bumped from `0.3.0` to `0.4.0`. Header prose updated from "at
  version 0.3.0" to "at version 0.4.0". Frontmatter `spec_version`
  bumped to 0.4.0.
- **`reference-implementations/README.md`** — current-spec version
  noted as 0.4.0. Host conformance rows unchanged; hosts move to
  v0.4.0 via their own adoption PRs.

### Host implementer actions

- **All hosts.** Reproduce the §11 canonical block verbatim in
  CLAUDE.md / AGENTS.md / equivalent at the host's next minor
  release. Bump `implements_spec` to `0.4.0` after the block is in
  place and any other applicable sections (§12, §13) are satisfied.
- **All hosts.** Audit existing SKILL.md / AGENTS.md / contract spec
  files against §12 at next significant rewrite. Convert branchy
  workflows to Mermaid `flowchart` diagrams with explicit
  cycle/fallback paths. Bulk conversion is not required; the
  obligation is SHOULD-level and applies to newly authored sections
  at or after v0.4.0 adoption.
- **TS-targeting hosts (`claude-workflow`, `codex-workflow`).** Ship
  a `ts-declare-first` skill (or host-named equivalent) satisfying
  §13's Phase 1 / Phase 2 / Phase 3 contract and integrating with
  the §02 `verification` gate. Non-TS-targeting hosts MAY omit the
  skill and SHOULD record the omission as a spec delta per §09.
- **`pi-agentic-apps-workflow`, `agenticapps-dashboard`.** Adoption
  pending at v0.1.0; absorb v0.2.0 → v0.4.0 additions at adoption
  time. Dashboard is consumer-only and not affected by §11, §12, or
  §13 directly.
- **`claude-workflow`** specifically additionally drives the
  benchmark that populates ADR-0015's Decision block. Until that
  benchmark lands, ADR-0015 ships as Proposed; hosts SHOULD continue
  using `gitleaks` as the de facto default and SHOULD NOT switch
  defaults based on the Proposed status alone.

## [0.3.2] — 2026-05-18

Patch release: §10.5 Flush-primitive obligation codified. Most existing
hosts already satisfy it implicitly via host-runtime await
(`ts-cloudflare-worker`, `ts-cloudflare-pages`, `ts-supabase-edge`,
`ts-react-vite`); the change moves the obligation from "implicit
best-practice" to "explicit MUST" so generators in languages without
runtime-await for short-lived processes (Go today; future Rust/Python/
Node-on-bare-V8) cannot ship without addressing it.

### Documentation

- **§10.5 Flush primitive** — added MUST-level bullet between the
  existing "Non-blocking emission" and "Fail-safe behavior" bullets.
  Wrappers MUST expose a `Flush(timeout)` (or idiomatic equivalent)
  that drains in-flight emission goroutines/microtasks INTO the
  destination SDK's transport BEFORE draining the SDK's own buffer.
  Short-lived processes MUST call it before exit; long-running services
  need not. Implementations MUST report success when the destination
  SDK was never configured (no DSN), since the emission-layer drain is
  the only contract `Flush` has in that mode. Witness: factiv/cparx
  2026-05-18 Sentry adoption verification — wrapper-routed events were
  silently dropped from CLI smoke tests because `sentry.Flush` raced
  against fire-and-forget emission goroutines.

### Conformance impact for host implementers

- **`claude-workflow`** (current `implements_spec: 0.3.0`) — `ts-*`
  templates satisfy the new obligation implicitly via host-runtime
  await. `go-fly-http` template needs an explicit `Flush(timeout)`
  addition; PR #36 ships the fix at `add-observability` v0.3.3.
  After PR #36 merges, claude-workflow can bump `implements_spec`
  0.3.0 → 0.3.2.
- **`codex-workflow`** — no observability templates today; not affected.
- **`pi-agentic-apps-workflow`** — adoption pending; absorbs the
  obligation at adoption time.
- **`agenticapps-dashboard`** — consumer-only; not affected.

## [0.3.1] — 2026-05-15

Patch release: ADR-0011 addendum documenting the upstream
`pbakaus/impeccable` CLI rename. No conformance impact — addendum
clarifies the existing decision.

### Documentation

- **ADR-0011 addendum** documenting the upstream `pbakaus/impeccable`
  CLI rename (`critique` subcommand removed in v1.0.1; v1.x
  unpublished from npm; v2.x emits a finding-list shape under
  `npx impeccable detect`). Skill hook syntax
  (`impeccable:critique`, `impeccable:audit`) is unchanged and
  continues to satisfy the gate-point contract. Hosts with
  CLI-based CI gates have two response options (migrate to `detect`
  or adopt per-phase artifacts); both satisfy the ADR.

### Conformance impact for host implementers

- None. Addendum clarifies the existing ADR-0011 decision; hosts
  at v0.1.0 / v0.2.0 / v0.2.1 / v0.3.0 remain conformant. Hosts
  with standalone CLI-based CI gates that called
  `npx impeccable critique` directly need to migrate, but the
  skill-based hook syntax (the canonical reference path) is
  unchanged.

## [0.3.0] — 2026-05-15

Conformance enforcement layer for §10 observability. Additive minor —
hosts already at v0.2.1 remain conformant for v0.2.1 claims.

### Added

- **`spec/10-observability.md` §10.9 Conformance enforcement** — new
  sub-section. Defines three primitives generators MUST support
  (delta scan via `--since-commit`, baseline file at
  `.observability/baseline.json`, CI-integration guidance) plus an
  optional pre-commit hook (§10.9.4). Baseline JSON schema includes a
  per-checklist breakdown of high-confidence gaps so dashboards can
  surface richer state; baseline updates happen on successful
  `scan-apply` or via explicit `scan --update-baseline`, never
  silently on read-only scans.
- **`spec/10-observability.md` §10.7 fifth bullet** — generators MUST
  support delta scan and maintain the §10.9 baseline. The baseline
  file is the source of truth for "what conformance level is this
  project currently at?"
- **`spec/10-observability.md` §10.8 `enforcement:` sub-block** —
  OPTIONAL field in the project metadata block declaring baseline /
  CI workflow / pre-commit paths. Projects that omit it default to
  the canonical baseline path and no CI gate; projects that declare
  it MUST satisfy the per-field §10.9 contract.
- **`adrs/0014-observability-architecture.md` v0.3.0 follow-up
  subsection** — documents what shipped in v0.3.0 (closes deferred
  gap G7 from the cparx 2026-05-10 pilot rollout plan), what's
  deferred to v0.4.0 (handler-entry vs background-work split per
  cparx gap G3; medium-confidence gate threshold pending data from
  first host CI deployment).

### Changed

- **`spec/00-overview.md`** — section-list updated to include §10 as
  a declarative contract; explanatory paragraph added about §10's
  v0.2.0 → v0.2.1 → v0.3.0 trajectory and how hosts choose which
  version to claim. Frontmatter `spec_version` bumped to 0.3.0.
- **`spec/09-conformance.md`** — §10 added to the declarative-MUSTs
  list (item 2 under `full` conformance). `implements_spec`
  citation-format example bumped from `0.1.0` to `0.3.0`. Header
  prose updated from "at version 0.1.0" to "at version 0.3.0".
  Frontmatter `spec_version` bumped to 0.3.0.

### Conformance impact for host implementers

- Hosts at v0.2.1 remain conformant for v0.2.1 claims (additive
  minor).
- Hosts wishing to claim v0.3.0 MUST update their generator skill
  to satisfy §10.9.1–§10.9.3 (delta scan, baseline maintenance,
  CI-integration reference workflow). §10.9.4 (pre-commit hook) is
  MAY.
- Projects claiming v0.3.0 conformance SHOULD prevent regression
  per §10.9; the MUST inside §10.9.3 is that opt-out (deleting or
  emptying the baseline) MUST NOT be silent — the CI workflow logs
  it visibly so reviewers see enforcement is disabled.

## [0.2.1] — 2026-05-13

Patch release: §10 amendments from the cparx 2026-05-10 pilot.

### Changed

- **`spec/10-observability.md` §10.5** — added a note on host
  recoverer interaction. When a project already uses a
  framework-level panic/error recoverer (Chi's `chimw.Recoverer`,
  Express's error handler, Fastify's `setErrorHandler`), the
  observability wrapper's middleware SHOULD be mounted inside the
  recoverer so error capture sees the original exception, not the
  recovered response. Recommendation, not a MUST. Source: cparx
  pilot 2026-05-10, gap G4.
- **`spec/10-observability.md` §10.7.1** — added explicit
  module-root path resolution rule. Generators MUST resolve target
  paths against the language module root (the directory containing
  `go.mod`, `package.json`, `Cargo.toml`, `pyproject.toml`,
  `deno.json`), not the project root. Multi-language monorepos run
  the generator independently for each detected stack. Source:
  cparx pilot 2026-05-10, gap G1.

### Conformance impact for host implementers

- Hosts at v0.2.0 remain conformant for v0.2.0 claims (clarifications,
  not new requirements).
- Hosts wishing to claim v0.2.1 SHOULD update their templates to
  apply the recoverer recommendation and MUST update their generator
  to resolve target paths against module roots if their stack
  templates ship anywhere other than the repo root.

## [0.2.0] — 2026-05-10

First observability spec section. Introduces the contract for
event emission, trace context propagation, mandatory instrumentation
points, and the generator obligation.

### Added

- **`spec/10-observability.md`** — declarative contract for
  observability. Defines the wrapper interface (`logEvent`,
  `captureError`, `startSpan`), the seven-field event envelope, W3C
  `traceparent` as the cross-service correlation primitive, four
  mandatory instrumentation points (handler entry, outbound calls,
  caught errors, business events), operational requirements
  (non-blocking emission, fail-safe behavior, PII discipline,
  sampling), destination independence, the generator obligation, and
  the project metadata block. Host-agnostic and vendor-agnostic.
- **`adrs/0014-observability-architecture.md`** — two-layer
  architecture decision: normative contract in the core spec +
  per-host generator skill that produces conformant code for each
  tech stack. Documents nine rejected alternatives (vendor-direct
  installs, OTel-direct, single-service logo-wall vendors,
  one-vendor-per-concern, internal package distribution, spec-only,
  generator-only, auto-apply, defer-until-first-incident).

### Conformance impact for host implementers

- Hosts at v0.1.0 remain conformant for v0.1.0 claims (additive
  minor).
- Hosts wishing to claim v0.2.0 MUST provide an observability
  generator skill satisfying §10.7 and MUST produce projects that
  satisfy §10.1–§10.6 + §10.8.

## [0.1.0] — 2026-05-09

First public release. Establishes the canonical specification baseline.

### Added

**Spec (10 files):**
- `spec/00-overview.md` — workflow elevator pitch, four pillars, and
  glossary of six terms (gate, hook, phase, plan, verification, ADR).
- `spec/01-commitment-ritual.md` — canonical Step 0 commitment block.
  Reproduction required verbatim by host implementations; substitution
  permitted inside `{{...}}` placeholders.
- `spec/02-hook-taxonomy.md` — declarative contract enumerating 15
  named gates (brainstorm-ui, brainstorm-architecture, design-shotgun,
  design-critique, tdd, ui-preview, verification, spec-review,
  code-review, security, database-security, qa, impeccable-audit,
  db-pre-launch-audit, branch-close) with trigger conditions, required
  evidence artifacts, and binding guidance.
- `spec/03-rationalization.md` — canonical 7-row rationalization table.
- `spec/04-red-flags.md` — canonical 13 red flags.
- `spec/05-pressure-test.md` — canonical 3-question pressure test.
- `spec/06-evidence-rules.md` — declarative verification-before-completion
  contract. Permitted evidence shapes (test output, grep result, curl
  response, screenshot path, file existence, diff snippet); forbidden
  patterns (manually verified, trust me); 1:1 evidence-to-`must_have`
  correspondence requirement.
- `spec/07-two-stage-review.md` — declarative two-stage review contract.
  Stage 1 (spec compliance) before Stage 2 (code quality); independent
  reviewer agent required for Stage 2; forbidden collapses enumerated.
- `spec/08-migration-format.md` — declarative migration file format.
  Filename convention, frontmatter fields, four-section step structure,
  idempotency contract, atomicity contract, dry-run mode requirement.
- `spec/09-conformance.md` — full / partial / consumer-only conformance
  levels, citation format (`implements_spec: 0.1.0` in host frontmatter),
  allowed extensions, drift policy.

**ADRs (4 files):**
- `adrs/0010-backend-language-routing-go.md` — per-language Stage 2
  review skill packs.
- `adrs/0011-impeccable-design-quality-gate.md` — pre-phase critique +
  finishing audit via `pbakaus/impeccable`.
- `adrs/0012-database-sentinel-rls-audit-gate.md` — RLS sub-gate via
  `Farenhytee/database-sentinel`; CVE-2025-48757, MongoBleed, pgBouncer
  references.
- `adrs/0013-migration-framework.md` — versioned migration framework
  rationale; cross-references spec section 08 for the format spec.

**Reference implementations:**
- `reference-implementations/README.md` — adoption table for
  `claude-workflow`, `pi-agentic-apps-workflow`, `codex-workflow`, and
  `agenticapps-dashboard`. All rows currently TBD pending each host's
  own adoption PR.

**Tools:**
- `tools/drift-report.sh` — advisory health check (read-only, exit 0
  always). Greps each host clone for canonical phrases. NOT a CI gate
  at v0.1.0.

### Conformance impact for host implementers

This is the first release. Hosts targeting v0.1.0 MUST:

1. Reproduce the four canonical-prose blocks (sections 01, 03, 04, 05)
   verbatim in their host-instruction file.
2. Satisfy the four declarative contracts (sections 02, 06, 07, 08)
   in the host's idiom.
3. Document host-specific bindings for every gate whose trigger
   condition can occur in the host's project type.
4. Add `implements_spec: 0.1.0` to the host's primary instruction-file
   frontmatter.

Hosts that previously authored their own gate-mapping prose should
plan an adoption PR titled "Adopt agenticapps-workflow-core spec
v0.1.0" with its own GSD phase plan. Adoption is honor-system at
this version; the drift-report tool is advisory only.
