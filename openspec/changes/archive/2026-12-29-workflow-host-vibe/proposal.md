# Vibe as a host of the workflow

Linear issue: none. Donald's order of 2026-12-28, first part of package 2.

## Why

Mistral Vibe runs as an Orca worker (ADR-0039), but the workflow does not know it.
`install.sh` cannot bind it, so on a machine without omp Vibe gets no workflow
skill, and on every machine it lacks the OpenSpec skills. `run-plan-review.sh`
refuses `vibe` as the implementing host, and the gate reads such a trailer as
malformed, so no change made with Vibe can carry review evidence.

## What changes

- `install.sh` and `bind-openspec-tools.sh` accept `vibe`. The workflow's and
  Superpowers' skills go to `~/.agents/skills`, shared with omp; the six OpenSpec
  skills go to `~/.vibe/skills`. No skill is bound twice for Vibe.
- `install.sh --check` reports Vibe, and for every host whether its OpenSpec
  skills are bound. Without that, Vibe looks bound as soon as omp is.
- `run-plan-review.sh` and `openspec-change-gate.sh` accept `vibe` as an
  implementing host. The reviewers stay as they are: there is no Vibe reviewer.

## Not in this change

- No hook in Vibe. The gate runs at `git commit` and in CI for every host.
- No global `~/.vibe/AGENTS.md`. The file exists and is the user's.
- `flow-start`, the flow hooks and the choice of model (later changes).
- Installing on the Mac: after the merge and the user's word.

What is bound for Claude Code, Codex, OpenCode, pi and omp does not change.
