---
name: agentic-apps-workflow
version: 4.10.0
implements_spec: 1.0.0
description: |
  The AgenticApps spec-first workflow. MUST activate on any task that writes or
  changes code, designs architecture, or makes a technical decision — whether or
  not the workflow is mentioned. Triggers on "let's work on X", "implement X",
  "build X", "fix X", "refactor X", a Linear issue number, or a bare "start
  working". Carries the loop, the gates, the coding discipline and the
  task-size routing.
---

# The AgenticApps workflow

Host-neutral. Nothing in this file names a host, and nothing may be added that
does. Your host's skill prefix differs (`/openspec-propose`, `$openspec-propose`, …);
the steps do not. `propose` and `apply` below are the skills `openspec-propose` and
`openspec-apply-change`.

This file **is** `workflow.mmd` (core's root) in prose. If the two disagree, the diagram
wins and this file is wrong.

## The loop

```
0 Linear issue  →  1 propose  →  2 validate  →  2b plan-review  →  ⟨gate⟩
   →  3 build (TDD + conditional gates)  →  4 code-review  →  5 verify
   →  6 archive  →  7 ship  ↻
```

| # | Move | What it produces |
|---|---|---|
| **0** | Pick the Linear issue | the issue ID, written as a plain string in `proposal.md` |
| **1** | `propose` | proposal + design + **spec delta** + tasks under `openspec/changes/<id>/` |
| **2** | `openspec validate --all` | green, meaning every requirement has a scenario |
| **2b** | plan-review | `REVIEWS.md` — one agent of *another* vendor adversarially reviews the delta |
| **gate** | hook · `git commit` · CI | **no code edits before this point** |
| **3** | `apply` | TDD, RED before GREEN, plus the conditional gates below |
| **4** | code-review | an independent reviewer reads the **diff**, not the plan |
| **5** | verification | the diff satisfies the tasks and the spec delta |
| **6** | `openspec archive` | the delta folds into `openspec/specs/` — now current truth |
| **7** | ship | commit · PR · changelog · version · close the issue |

Archiving and shipping are **two separate acts**. So are validating and
reviewing.

## What the gate actually blocks

**An edit is blocked on one condition: `openspec validate --all` is not green.**
A blocked edit means a spec delta that does not parse. Fix the delta. It never
means "go get a review".

**A commit is blocked on that and one more:** where a repository carries its
instruction file under two names, both must be readable, regular files and
byte-identical in what is staged. Edit one, copy it over the other. Neither
condition is a review.

Review evidence is **computed and reported, never enforced**. Reviewer count,
verdicts, independence and the trailer all produce `NOTE` lines; none fails any
surface — not the hook, not the pre-commit hook, not `--ci`. Two rejections open
the gate exactly as two approvals do. Neither blocker has an escape hatch: for a
red `validate` there is nothing to release, and for the pair a hatch could only
permit committing the divergence the check exists to prevent.

> A green gate is therefore the **weakest possible evidence** that anyone read
> the delta. Nothing makes you run the reviewers. Step 2b is a discipline you
> keep, not one the machine keeps for you. If the gate prints a `NOTE` naming
> objectors, address it or record why not.

**Removed tools leave text behind.** GSD and GitNexus are uninstalled. A
`/gsd-*` command, a `gitnexus` call or a `.planning/` path in a document is
stale text: never run it or go looking for it. Correct the document or report
it, and never delete residue on sight — that is the operator's call.

## Step 0 — the commitment ritual

Before the first tool call on any code-touching turn, emit this. It takes
fifteen seconds. The announcement *is* the commitment.

```
Task size:   tiny | small | medium | large
Change:      <openspec change id, or "none needed because …">
Gates due:   <from the table below>
Skills:      <the ones you are about to invoke, in order>
```

## Task size decides the route

| Size | Route |
|---|---|
| **Tiny** — typo, comment, README | `verification-before-completion` |
| **Small** — one file, contained logic | `test-driven-development` → `verification-before-completion` → `finishing-a-development-branch` |
| **Medium** — multi-file feature | the **full loop**. Stage-2 `requesting-code-review` and an ADR for any locked decision are mandatory |
| **Large** — cross-cutting | as Medium, plus every applicable conditional gate below |

A **bug** goes straight to `systematic-debugging` — Observe →
Hypothesize → Test → Conclude — before any fix is proposed.

The gate engages only once a change is open, so tiny and small work may proceed
without one. That is a permission, not an invitation to reclassify a medium
task as small.

## Gates

Always, on every change:

| Gate | Skill | When |
|---|---|---|
| brainstorm | `brainstorming` | before proposing anything creative |
| plan-review | `openspec-change-review` | step 2b — writes `REVIEWS.md` |
| tdd | `test-driven-development` | every task, RED before GREEN |
| code-review | `requesting-code-review` | step 4, on the diff |
| verification | `verification-before-completion` | step 5 |
| branch-close | `finishing-a-development-branch` | step 7 |
| security | `cso` | always |

Conditionally, by what the change touches:

| Touches | Gate | Skill |
|---|---|---|
| UI | qa | `qa` |

Every skill named above is **upstream, bound by this workflow and not owned by
it.** Never vendor a copy into a project or into core; bind the installed one.
If a gate's skill is absent, say so and continue — a missing upstream tool is
reported, never silently skipped and never a block.

**Name them unprefixed, as written above.** A prefix such as
`superpowers:test-driven-development` belongs to one host's packaging and fails to
resolve on the others. `install.sh` binds the plain name on every host.

**Two conditional gates carry no skill, deliberately.** `database-security` and
`design` are defined in §02, but this workflow binds nothing to them and nothing
blocks branch close on either (ADR-0030). `impeccable` is available on demand. Bind a
skill to either gate if you want it back.

## Test runs

Test enough to know, not more:

- **RED and GREEN:** run only the tests for what you changed and for what
  depends on it. If you cannot tell what depends on it, run more. RED and GREEN
  stay two runs whose output you read.
- **At the end:** run the full suite once, at step 5, or in
  `verification-before-completion` on the shorter routes. If it fails, or a fix
  comes after it, run it again. A change that no test can notice, such as a typo
  in a README, needs no run.
- **Passing runs:** do not repeat one unless something it depends on has changed
  since: code, tests, test data, configuration, dependencies or environment.
  A gate whose skill asks for a run of its own still gets it, except branch close.
- **Branch close:** the full run from the end counts here too, in place of the one
  `finishing-a-development-branch` asks for, if you can prove it. Name its command,
  its result and the commit it ran on with nothing uncommitted, in the PR body when
  there is a PR. Compare that commit with now (`git diff --name-only <commit>` and
  `git status --short`), and account for what git does not show, such as installed
  dependencies and the environment. If something the run depends on has changed, or
  you cannot tell, run the full suite. After a local merge, the run on the merged
  result stays due.
- **What a test creates outside its process**, such as a database, a login, a
  container or a simulator: a teardown is not enough, because it does not run after
  a hard kill. Make a later run recognise what killed runs left and delete it,
  without disturbing parallel runs. One way, used in neuroflash-agent #895: before a
  run creates anything, it takes a lock that is released when its connection ends,
  also after SIGKILL, and it puts its run ID into the names of what it creates. A run
  deletes its own things and those of runs whose lock is free.
- **Benchmarks:** only for performance work, before and after the change.
- **Migrations, security changes and hard-to-reproduce bugs:** check as much as
  you need, on top of the runs above.

This lifts no gate and no review, and hooks and CI run what they run.

## When you need something from the user

A session whose turn has ended looks done; nobody sees the question in its last
paragraph. When your work waits for the user's answer or action, never end the turn
with prose alone:

- **Ready work first.** Record the question, without secrets, where the repository
  keeps such a record, and go on with what does not depend on it. If asking would stop
  that work, ask when none is left; otherwise ask at once.
- **Ask with your host's question tool**, or through the channel that whoever
  dispatched you named for questions.
- **A bot keeps its item on "needs you"** until the request is fulfilled or withdrawn.
  A partial answer or a promise does not close it.
- **Neither exists, or it fails**, as in an unattended run: make the request the last
  paragraph of your final answer.
- **Where you can set a state**, end the turn as waiting or blocked, never as done.

A closing offer or the report of an open PR is not a request: report it, ask nothing.

## Decisions and domain language

Bound skills write decision records and a glossary on their own, with their own
defaults. This section decides, and it overrides any installed skill's default.

**One home for records.** The repository's instruction file names it — one of
`docs/decisions/` (the fleet's), `docs/adr/` or `adrs/` — and that line wins. A
bound skill that defaults elsewhere reads and writes the named home instead:
`domain-modeling`, and through it `grill-with-docs` and `wayfinder`; and
`improve-codebase-architecture`, which also reads records so it does not
re-suggest a rejected one. Never create a second home; if another candidate has
gained records since the section was written, stop and report both — re-running
the initializer refuses until they are reconciled. Number a new record one above
the highest `NNNN-` already in the home; if the home uses only
`ADR-YYYY-MM-DD-slug.md`, use today's date; if it holds no numbered record, start
at `0001-slug.md`. If the instruction file names no home, say so and use
`docs/decisions/`. Multi-context layouts (`CONTEXT-MAP.md`) are out of
scope; follow the map if one exists.

**When.** Medium and Large changes record every **locked** decision: hard to
reverse, *and* the outcome of a real trade-off between genuine alternatives. A
decision that would surprise a reader without context is the strongest case for
a record, but it is not a condition. A decision that is not locked goes in the
change's `design.md`. Small and Tiny changes need neither.

**What.** A paragraph is enough: context, decision, why. It always names at least
one rejected alternative. Code-review reports a record without one as incomplete.

**Designs belong to their change.** A design that a bound skill writes goes into
`openspec/changes/<id>/`, as its `design.md`. `brainstorming` defaults to
`docs/superpowers/specs/`; do not create that directory. A plan from `writing-plans`
is the change's `tasks.md`, not a file under `docs/superpowers/plans/`.

**Glossary.** `CONTEXT.md` at the repository root is the domain glossary: terms
and meanings, never implementation. Use its words in names, specs, tasks and
tests. (The per-phase `CONTEXT.md` of the retired layout lives only under
`docs/legacy-planning/` and is a different file.) If a root `CONTEXT.md` exists
and is not a glossary, stop and ask before writing to it.

**No per-repository configuration.** Do not run a bound skill's configurator
(`setup-matt-pocock-skills` and the like). It writes configuration a repository
does not carry, and edits one instruction file name where there are two. The
skill runs on these overrides and its own defaults instead. A skill that wants
an issue tracker (`wayfinder`) uses the local-markdown tracker under `.scratch/`:
first add `.scratch/` to the file `git rev-parse --git-path info/exclude` prints
(in a worktree `.git` is a file, not a directory) — never to `.gitignore` — and
stop if `git ls-files .scratch` shows anything already tracked. Then read `issue-tracker-local.md` inside the installed
`setup-matt-pocock-skills` for its operations. Read it; never run the skill.

## Rule sets — the books, at the step that uses them

Book rule sets are bound skills, installed on this machine. Each ships three
sizes; `mini` is what its `SKILL.md` loads. Read one where a decision is being
made, not as a standing instruction — an instruction that is loaded on every
turn is paid for on every turn.

| Step | Read | Size |
|---|---|---|
| grilling · propose | `the-pragmatic-programmer` · `domain-driven-design-distilled` | mini |
| plan-review | `the-pragmatic-programmer` | mini |
| apply | **nothing loaded by the workflow** | — |
| code-review | `the-pragmatic-programmer` · `refactoring` | mini |
| a change adding or altering an integration | `release-it` | mini |
| a change altering storage, schema or a data pipeline | `designing-data-intensive-applications` | mini |

**Apply loads none of them, deliberately.** The implementer carries the most
context pressure in the loop, and by then the rules have already shaped the
spec delta and the tasks. If you name one yourself, that is your call — this is
about what the workflow loads unasked. `codebase-design` still fires by itself when an
interface is being shaped; that is the discipline the implementation needs.

**Plan-review carries its own.** `run-plan-review.sh` puts the request in the
prompt it hands each reviewer, because those reviewers are separate CLIs that
never loaded this skill, and asks each to say whether it read the rule set.
Nothing to do by hand. The table row above is the mapping's one authority: a
conformance row compares the prompt against it, so the two cannot drift.

**Code-review is yours to pass.** `requesting-code-review` is upstream and takes
no lens, so name the two books when you invoke it and let the reviewer read
them; it reads only the review input below and can afford them.

Bound, never vendored: name them unprefixed, as above. A rule set that is not
installed is **reported and the step continues** — a missing upstream tool is
never a block. Do not load `clean-code` beside `the-pragmatic-programmer`, or
`a-philosophy-of-software-design` beside `codebase-design`: each pair pushes the
same decision twice, and the second copy only adds tokens.

**One reviewer of another vendor**, at plan review and at code review. Ask in this
order: Codex, Gemini, Vibe on a Mistral model, OpenCode Go on a Qwen model. Skip
the vendor that wrote the change. Go on to the next only when one is missing, has
used up its limit, fails or times out; a complete review that requests changes
counts, so act on it instead of asking another vendor. If all fail, stop and ask
the user. The record names the reviewer with its model and who dropped out, and
why. `run-plan-review.sh` walks this order for the plan. For the code, put the
request and the review input below into a file and call
`~/.agenticapps/bin/reviewer-cli.sh <codex|gemini|vibe|opencode> <file>`; it runs
without a way for the reviewer to ask back.

**What code review reads.** The diff from where the branch left `origin/main`,
without generated files and without `openspec/`. Run this in the change's own
worktree, because git reads `.gitattributes` from the checkout, and hand the
reviewer the second line in place of a bare `git diff`:

```
git fetch origin main
git diff origin/main...HEAD -- ':/' ':(exclude,attr:linguist-generated)' ':(exclude,attr:linguist-generated=true)' ':(top,exclude)openspec/'
git diff --name-only origin/main...HEAD -- ':(top,attr:linguist-generated)' ':(top,attr:linguist-generated=true)' ':(top)openspec/'
```

Generated means written by a build, freeze, lock or archive step. Each
repository marks its own in `.gitattributes` as `linguist-generated` or
`linguist-generated=true`, and GitHub collapses the same paths in the PR view. A
repository without `origin/main` uses its own default branch in its place. Plan review already read the change
directory: point the reviewer at its `proposal.md`, `tasks.md` and spec deltas
as the requirements, not as code to review. The record states the input's size
(the second line piped into `wc -c`), lists what the third line prints, and says
if a reviewer received less than the whole input.

## Coding Discipline (NON-NEGOTIABLE)

These four rules are reread every session because the failure modes
they prevent recur every session.

### 1. Think Before Coding

State assumptions explicitly before writing any line. When the request
is ambiguous, present the alternative interpretations and ask which
applies. When the request contradicts itself, surface the contradiction
rather than silently picking one side. When you are confused, stop and
ask — confusion is signal, not friction.

Anti-patterns this rule prevents:

- Diving into implementation without restating what was actually requested.
- Picking one reading of an ambiguous instruction silently and shipping it.
- Treating two contradictory requirements as if both can be satisfied without comment.
- Treating "I'll figure it out as I go" as a substitute for understanding the goal.
- Generating code first and asking clarifying questions only after a failure.

### 2. Simplicity First

Write the smallest thing that satisfies the request. No features
beyond what was asked. No abstractions for code with one caller. No
flexibility for callers that do not exist. No error handling for
scenarios that cannot occur given the code's invariants. The
senior-engineer test: would a senior engineer reviewing this say it is
overcomplicated for what was asked?

Anti-patterns this rule prevents:

- Adding a helper function "in case we need to call this from elsewhere later."
- Introducing a configuration option for behavior that has one consumer.
- Wrapping internal calls in try/catch when no internal caller throws.
- Designing for a hypothetical second consumer that does not exist.
- Replacing three similar lines with a parameterised abstraction.
- Shipping a "framework" when a function would do.

### 3. Surgical Changes

Touch only what you must to satisfy the task. Adjacent code is out of
scope. Match the existing style of the file you are editing rather than
the style you would have chosen. Clean up only the orphans your own
change created. If you notice an unrelated improvement, leave it as a
follow-up note, not a diff.

Anti-patterns this rule prevents:

- Reformatting untouched lines to "fix style" while editing nearby.
- Refactoring a function that the task did not name.
- Renaming a variable across the file because the new name is "better."
- Deleting code you decided is unused without verifying it has no callers.
- Pulling adjacent code into the diff because "while I'm here."
- Bundling a cleanup pass into a feature commit.

### 4. Goal-Driven Execution

Every task is a goal, not a list of imperative steps. Restate the goal
in a form that is verifiable from on-disk artifacts before writing any
code. For bug fixes: write the failing test that reproduces the bug
first, then make it pass. For performance work: capture the measurement
first, then change the code, then capture it again. For behavioral
changes: define the assertion the diff must satisfy before the diff
exists. "Done" is "the goal is verifiably satisfied," not "the code now
exists."

Anti-patterns this rule prevents:

- "Fix the bug" without a failing test that reproduces it.
- "Improve performance" without a measurement before and a measurement after.
- "Make it work" without a definition of "work" the diff can be checked against.
- Marking a task complete on the basis of "the code now exists" rather than "the goal is satisfied."
- Writing implementation before there is anything that can fail to confirm the goal is met.

These four rules apply to every code-touching turn. They do not
replace the commitment ritual, the rationalisation table, the red
flags, or the evidence rules — they sit alongside them as the
session-level discipline the model brings to every diff.

## Rationalisation table — check before skipping anything

| The thought | The answer |
|---|---|
| "Too small for the ritual" | It takes fifteen seconds. Skipping it is how discipline erodes. |
| "The skill is obvious, no need to announce it" | The announcement *is* the commitment. |
| "TDD is impractical here" | Snapshot tests, screenshot diffs and visual regression all count. Write the test first. |
| "I already considered the alternatives" | If you did not write them down, you did not consider them. |
| "`validate` is green, so the delta is reviewed" | Validate is a schema check. It cannot tell you the delta describes the wrong behaviour. That is what step 2b is for. |
| "The gate passed, so this is fine" | The gate only checked that the delta parses. It is not a reviewer. |
| "One model's spec delta is fine" | Different vendors catch different blind spots, and 2b runs *before code exists*, where a fix is cheapest. |
| "Two-stage review is excessive" | Stage 1 catches spec drift, stage 2 catches code drift. Different failures, different readers. |
| "The user said ship fast" | Acknowledge the urgency, state the risk in one sentence, offer the minimum discipline that protects the critical path. |

## Red flags — stop, delete, restart

- Code edited while `validate` is red.
- A change opened after the code was written, to justify it.
- A spec delta edited to match the code instead of the code to match the delta.
- `REVIEWS.md` written by the same vendor that wrote the delta.
- Tasks ticked off with no diff that satisfies them.
- An archive that folds a delta the code never implemented.
- "Done" claimed without running the verification command and reading its output.

## Done means

Before claiming completion, run the check and read the output — do not assert it:

- `openspec validate --all` is green.
- The spec slot states the new truth; the delta was folded, not merely moved.
- TDD produced a RED then a GREEN.
- An independent reader reviewed the diff. Validate does not discharge this.
- Every task in the change is checked off.
- The working tree is clean and the branch is a feature branch, never `main`.
