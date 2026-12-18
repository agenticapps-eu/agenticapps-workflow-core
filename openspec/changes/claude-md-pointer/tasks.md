# Tasks

## 1. Plan

- [x] 1.1 Plan review (`run-plan-review.sh`) of this change; findings and
      dispositions in `REVIEWS.md`. No code before the operator says the plan
      is reviewed. Two rounds; codex counted both, gemini failed both (agy
      read denied in headless mode); five findings folded in; the operator
      said "reviewed" on 2026-12-18.

## 2. Tests first

- [x] 2.1 `tools/change-gate-conformance.sh`: rows for the pointer with and
      without a trailing newline (pass), the pointer plus any other byte
      (fail), two trailing newlines (fail), a NUL byte (fail), CRLF (fail),
      a valid staged pointer beside an invalid working-tree edit (pass),
      `AGENTS.md` importing `CLAUDE.md` (fail), each name importing the other
      (fail), a staged pointer plus a line hidden by an exact pointer in the
      working tree (fail), a pointer staged as a symlink (fail).
- [x] 2.2 `tools/init-project.test.sh`: a pointer repository is enrolled, the
      section lands in `AGENTS.md` only and `CLAUDE.md` stays byte-identical;
      a pointer without `AGENTS.md` exits non-zero and writes nothing.
- [x] 2.3 RED: both harnesses against gate 2.1.0 and init-project 2.3.1.
      Gate: 88 passed, 5 failed of 93. Initializer: 156 passed, 8 failed.

## 3. The change

- [x] 3.1 `openspec-change-gate.sh` 2.2.0: the pointer case in
      `instruction_pair_check`, the BLOCKED text, the version header.
- [x] 3.2 `init-project.sh` 2.4.0: pointer detection, write to `AGENTS.md`
      only, the closing check, the refusal without `AGENTS.md`.
- [x] 3.3 GREEN: both harnesses. Gate 93 of 93; initializer 164 of 164.
      `openspec validate claude-md-pointer --strict` valid; `--all` fails on
      nine existing specs, the same nine as on `main` at `b1347ef`.
- [x] 3.4 One real run: the installed gate in neuroflash-agent-ui (pointer
      layout) with nothing staged exits 0 on this check; no file of that
      repository changes. Done: 2.2.0 exit 0, installed 2.1.0 exit 1, tree
      clean.
- [x] 3.5 `CHANGELOG.md` entries for both versions.

## 4. Close

- [ ] 4.1 Stage-2 code review; findings and dispositions in `REVIEWS.md`.
- [ ] 4.2 PR; archive this change as its last commit.
