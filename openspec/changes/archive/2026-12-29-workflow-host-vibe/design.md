# Design: workflow-host-vibe

## D1. Two directories, no skill twice

Evidence is Vibe's own code, version 3.2.9
(`vibe/core/config/harness_files/_harness_manager.py`, `user_skills_dirs`): it
loads `~/.vibe/skills`, then `~/.agents/skills`. Both are read without trust in
the project folder.

- Workflow and Superpowers skills: `~/.agents/skills`. omp uses it already, and
  `install.sh` handles a directory with two readers. Binding them into
  `~/.vibe/skills` as well was the alternative: every skill would then be found
  twice.
- OpenSpec skills: `~/.vibe/skills`. omp reads `~/.agents/skills` too and has its
  own set in `~/.omp/agent/skills`, so putting Vibe's set into the shared
  directory would give omp each of them twice.

`loader-probe.py` runs Vibe's own loader over a scratch HOME and lists each skill
with the number of places it was found in. It is run by hand after the build, for
Vibe alone, Vibe with omp, and a second install: every skill once, no load error.
It uses internals of Vibe, so no suite depends on it.

## D2. No commands

`openspec init --tools vibe` (1.6.0) writes six skills under `.vibe/skills` and no
command file. That
is the case codex has: reported, not a failure. The message named codex; it now
names the host.

## D3. The check asks the binder

`install.sh --check` calls a host bound when `agentic-apps-workflow` is linked in
its directory. With a shared directory that says nothing about the OpenSpec
skills. `bind-openspec-tools.sh --check` reports `<n> of 6` per host, for all
hosts when none is named. It writes nothing, generates nothing and needs no
`openspec`. The number six is what the CLI
writes, fixed because the check must not call it. A link counts when it points at
the skill of its own name in the store: core's `openspec-change-review` sits in
the same directories and is not one of the six. An incomplete host is a report, not an error, as in the rest of
the check. `install.sh` grows by two lines, to 225.

## D4. One vocabulary in two scripts

The producer writes the identity and the gate reads it, so both change together:
`run-plan-review.sh` 1.4.0, `openspec-change-gate.sh` 2.3.0. Vibe is like pi: a
host without a reviewer arm. `## Reviewer: vibe` stays an unrecognised reviewer.
A machine with the new producer and the old gate shows a NOTE and blocks nothing;
`install.sh` publishes both in one run.

## D5. What the plan review raised and this change leaves

One round, gemini and codex, both asked for changes. Taken: what the check counts,
detection, wording of the identities, the loader probe. Left:

- The gate drops a section with an unknown reviewer name without reporting it,
  though its spec asks for a report. That is so for every name today.
- `omp` is no accepted identity either. Older gap.
- A `~/.vibe/skills` that is itself a link to `~/.agents/skills`: Vibe drops the
  second path, omp would see its openspec skills twice. No guard for a layout
  nobody has.
