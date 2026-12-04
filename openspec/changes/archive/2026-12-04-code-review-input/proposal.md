# Say what a code review reads

Linear issue: none.

The workflow says code review happens "on the diff" (`SKILL.md:39`, `:112`,
`workflow.mmd:9`) and stops there. The upstream `requesting-code-review` hands
its reviewer a plain `git diff BASE..HEAD`. So each session decides for itself
what the diff is, and what it decides is everything.

Measured on 2026-12-04 in a fleet project: the branch diff was about 1.8 MB,
1.4 MB of it frozen contract fixtures that nobody wrote. Of the 376 KB written
by hand, 79 KB was the OpenSpec change directory, which plan review had already
read. Two external vendors reviewed it in two rounds, and one vendor's input was
cut at 211 KB, so the session split it and ran that vendor three times.

## What changes

- `agentic-apps-workflow` 4.3.0 → 4.4.0 gains a short *What code review reads*
  paragraph with the two commands a session runs: the review input, and the
  list of what was left out.
- The input is the diff from where the branch left `origin/main` (not the local
  `main`, which can lag and would pull other merged work in), without paths the
  repository marks `linguist-generated` in `.gitattributes`, and without
  `openspec/`. The change's `proposal.md` and `tasks.md` are still given to the
  reviewer, by path, as the requirements to check against.
- A session that sends the code to external vendors sends it to one when the
  input is over 200 000 bytes. At or below, as many as it does today. Core still
  names no vendor for code review; the base remains one independent reviewer.
- The review record states the input size and lists what was left out.
- `tools/code-review-input.test.sh` pulls the commands out of `SKILL.md` and runs
  them on a scratch repository, so the prose and the command cannot drift apart.
  CI runs it.
- ADR-0033 records the choice of `linguist-generated` as the marker.

Core declares no generated paths of its own: `publish/cheatsheet.png` is
rendered in CI and never written back, so core gets no `.gitattributes`.

## Not in scope

- Plan review, `run-plan-review.sh` and the two-vendor rule before code.
- The gate. Code review stays reported, not enforced (ADR-0027).
- Other repositories' `.gitattributes`. Each repository declares its own; core
  carries no list of another repository's paths.
