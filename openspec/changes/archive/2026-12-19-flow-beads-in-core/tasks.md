# Tasks

Every test runs against a temporary `HOME`. Nothing in this change writes to
the real `~/.claude`, `~/.codex` or `~/.agenticapps`. Each test task covers
every scenario of the requirement it names.

## 1. Tests first (RED)

- [x] 1.1 `tools/flow-bind.test.sh`, covering every scenario of
      `flow-hook-binding`: the exact entries; append and foreign indices; the
      look-alike groups; another flow hook reported; idempotence with no
      backup; in-place replacement of a differing group; a duplicate removed;
      a fresh home; an empty file; a symlinked file; broken JSON and
      incompatible JSON (exit 1, untouched); `--check` present, missing and
      different; `--remove` round-trip, with the trust line for Codex only;
      `config.toml` unchanged and `/hooks` named; `pi`/`opencode`/`omp`;
      `bd` missing; `jq` missing; the scripts published.
- [x] 1.2 `tools/flow-scripts.test.sh` with stub `bd`, `rex`, `wt`, `gh` and
      `ps` on PATH, covering every scenario of `flow-sessions`: host from the
      process tree (and `CLAUDECODE` ignored); `--here` step per host;
      `--new-session` command and stripped environment per host; no host and no
      rex; branch with and without a ticket label, including a label set but
      absent on the epic; `id_pattern` fallback; no `repos.yaml`; hostile change
      id refused before anything exists; no `db_service`; Claude refused
      while a Codex pane holds the change; `flow-done` change resolution
      order; no store → silent; no personal bin → exit 0; `flow-status` called
      when present; no core file names `~/.beads-stores/bin`, `needs-me-sync`
      or `1240np`.
- [x] 1.3 Same file, lock ownership: a second pane's SessionStart leaves
      `session`; `/clear` replaces it; a stale `session_id` keeps the lock; two
      SessionEnd events release once; a re-taken lock survives the old worker;
      `flow-session-end` exits under 1 s and leaves no file in the working
      directory; the payload file is removed. The detached worker is awaited by
      polling for its marker, with a 10 s limit, never by sleeping a fixed
      time.
- [x] 1.4 Same file: SessionStart output (`CLAUDE_ENV_FILE` export or prefix
      rule; fresh mark on startup and clear).
- [x] 1.5 Same file: the skill scan from the spec.
- [x] 1.6 `tools/install.test.sh`: the flow binder is called with the hosts;
      a failing binder makes the install exit 1; `--check` calls the binder's
      check and changes no file; the closing line; the budget is 219. Rewrite
      the case "jq absent, mentioned nowhere" to: jq absent, the install exits
      0, and only the flow binder's line mentions jq.
- [x] 1.7 Run all of them and see each fail for the stated reason.

## 2. Build (GREEN)

- [x] 2.1 `reference-implementations/flow/flow-lib`: `flow_host`,
      `repo_field`, validation, the mutex, the paths.
- [x] 2.2 Port the seven scripts: markers, `repos.yaml` fields, the lock
      schema and ownership, host branches, no Todoist, optional `flow-status`.
- [x] 2.3 `repos.example.yaml` (documentation, not published).
- [x] 2.4 `bind-flow.sh`: publish, bind, `--check`, `--remove`, tool report.
- [x] 2.5 `install.sh`: `FLOWBIND`, the install and check calls, the header
      comment and the closing line.
- [x] 2.6 `skills/flow-beads/SKILL.md`, naming no host.
- [x] 2.7 ADR-0034, the `CHANGELOG.md` entry, and CI running the two new
      tests.
- [x] 2.8 All tests GREEN; `openspec validate --all` green; shellcheck clean.
- [x] 2.9 Measure, in a scratch home, that a child detached by each host's
      SessionEnd hook survives the host's exit (Codex 0.172.0, the installed
      Claude). If not, record it and change the detach before the PR.
      Measured 2026-12-18: it survives on both. Codex 0.172.0 (`codex exec`,
      scratch CODEX_HOME): hook at :632, codex gone at :633, the child wrote
      4 s later with parent 1. Claude (`claude -p --no-session-persistence
      --setting-sources project --settings <scratch>`): hook at :654, the
      child wrote at :658 with parent 1. Interactive exit was not measured;
      both runs use the same hook runner.

## 3. Review and close

- [x] 3.1 Stage-2 code review on the review input; findings folded.
      2026-12-19, a cleared session, against the pragmatic-programmer and
      refactoring rule sets. Input: 112 566 bytes, 24 files, read whole;
      excluded: the seven files under `openspec/changes/flow-beads-in-core/`,
      nothing marked generated. Folded, each with a RED test first (section M
      of flow-scripts.test.sh): flow-start's holder check runs again under the
      mutex; flow-session-start waits on the repo mutex before looking up the
      lock, so a new session started by flow-start records its session id; the
      `db_*` fields are validated before the worktree exists and the refusal
      names the field. Also: the skill leaves the epic for flow-done to close;
      a stale comment in flow-lib. Not changed (carried over from the personal
      version, or cosmetic): flow-next drops every lock when `rex ls` fails;
      flow-session-end counts a never-pushed branch as 0 unpushed; Codex
      `--remove` prints the trust note even when nothing moved.
- [x] 3.2 `cso` on the binder and the hook payload handling.
      2026-12-18, daily mode, diff only: no finding at 8/10 or above. Below the
      gate: bead text reaches the session context (4/10); a broad ticket_pattern
      lets a ticket id carry / into the branch path (3/10).
- [x] 3.3 Verification; archive; PR with auto-merge.
      2026-12-19, after 3.1: flow-scripts 67/67, flow-bind 70/70, install
      60/60, gate harness 81/81, core-git-hooks 16/16, the other CI suites
      green, `openspec validate --all` 16/16, gate `--ci` OK, shellcheck
      clean. Then archived, pushed, and PR #125 set to auto-merge (squash).
