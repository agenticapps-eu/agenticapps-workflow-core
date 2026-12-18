# Accept a CLAUDE.md that only imports @AGENTS.md

Linear issue: none.

Gate 2.1.0 fails every commit in which the staged `AGENTS.md` and `CLAUDE.md`
are not byte-identical. Many team repositories carry another common layout:
`AGENTS.md` holds the instructions and `CLAUDE.md` is the single line
`@AGENTS.md`, which Claude resolves as an import. neuroflash-agent-ui is one.
Measured on 2026-12-18: the installed gate run there with nothing staged answers
`BLOCKED — AGENTS.md and CLAUDE.md differ in this commit`, exit 1. Enrolling
such a repository blocks every commit in it, and making the two files identical
is an edit to a repository the operator does not own alone.

The initializer has the same gap from the other side: it stops when the two
names differ, and its update step would overwrite a pointer with a full copy.

A pointer cannot drift from `AGENTS.md`, because it carries no instructions. It
keeps the guarantee the pair check exists for — every host reads one text —
without the second copy.

## What changes

- `openspec-change-gate.sh` 2.1.0 → 2.2.0. `instruction_pair_check` passes when
  the staged blobs are equal **or** the staged `CLAUDE.md` is exactly
  `@AGENTS.md`, optionally followed by one `\n`. Everything else stays: regular
  files only (a symlink is still rejected), both readable, judged from the
  staged index, no deletion of either name in an enrolled repository. The
  BLOCKED message names both accepted forms. Minor bump: nothing that passed
  2.1.0 fails 2.2.0.
- `init-project.sh` 2.3.1 → 2.4.0. With a pointer `CLAUDE.md` it writes the
  workflow section into `AGENTS.md` only and leaves the pointer byte-identical;
  its closing check accepts the pointer. A pointer with no `AGENTS.md` is
  refused, writing nothing.
- Specs: `change-gate-enforcement` › "The gate fails a commit whose two
  instruction files differ" and `project-onboarding` › "The instruction file is
  one file under two names" are modified to admit the pointer.
- Tests: rows in `tools/change-gate-conformance.sh` and
  `tools/init-project.test.sh` for every new scenario.

## Not in scope

- Any import form other than exactly `@AGENTS.md` in `CLAUDE.md`. The reverse,
  `AGENTS.md` importing `CLAUDE.md`, stays a failure: hosts other than Claude
  read `AGENTS.md` and do not resolve `@` imports.
- The enrolment predicate and the global floor.
- Any team repository. Enrolling neuroflash-agent-ui is a separate, local act
  once 2.2.0 is installed.
