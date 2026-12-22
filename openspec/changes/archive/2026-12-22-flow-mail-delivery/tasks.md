# Tasks: flow-mail-delivery

## 1. Tests first (RED)

- [x] 1.1 `tools/flow-mail.test.sh`, `notify`: shape (ids, profiles, allowed
      labels, `flow-mail:` prefix, the read command); hostile fields (text,
      profile, label key and length, id) left out and 600 bytes kept; five
      named and the rest counted, then named on the next `--new`; `--change`
      and its "other" line; `--new` once per session, again after a reply,
      separate per session; session start then prompt; `--new --change` exits
      2; nothing and exit 0 when off, unconfigured, invalid URL, missing `jq`,
      `curl`, `perl` or CLI, or bad profile. The `vb` stub models the measured
      inbox JSON.
- [x] 1.2 Follow: a fresh profile is followed and backfilled by `notify`, never
      by `notify --new`.
- [x] 1.3 Deadlines: no probe answer skips the CLI; a `vb` stub that starts a
      child holding stdout and both sleep is stopped within 1.5 s (`--new`) and
      5 s, and no process is left.
- [x] 1.4 `tools/flow-scripts.test.sh`: `flow-session-start` appends the notice
      with `--session` and a valid `--change` only; `flow-session-prompt`
      prints the `--new` notice in a store repo, nothing elsewhere, nothing on a
      bad payload or host, never `[` or `{` first, exit 0 always.
- [x] 1.5 `tools/flow-bind.test.sh`: the UserPromptSubmit group for both hosts,
      no matcher, timeout 3, idempotent, `--check`, `--remove` back to the
      original JSON, a non-array `UserPromptSubmit` refused.
- [x] 1.6 `flow-mail-ui` (fzf, editor and pager stubbed): reply through a mode
      600 file without `--as`, file removed; empty reply sends nothing; hostile
      id exits 2 without a CLI call; mark read only after a successful read; no
      fzf, exit 1.

## 2. Implementation (GREEN)

- [x] 2.1 Mail configuration and id rule move into `flow-lib`.
- [x] 2.2 `flow-mail notify`, with the Perl deadline wrapper.
- [x] 2.3 `flow-session-start`: the notice.
- [x] 2.4 `flow-session-prompt`.
- [x] 2.5 `bind-flow.sh`: the third group.
- [x] 2.6 `flow-mail-ui`.
- [x] 2.7 ADR-0036; `CHANGELOG.md`; skill `flow-mail` on notices.
- [x] 2.8 All suites green, shellcheck clean.

## 3. Live

- [x] 3.1 Donald runs the install; Codex trusts the new group in `/hooks`.
      2026-12-22, from the branch worktree: five scripts published, both
      hosts report UserPromptSubmit present.
- [x] 3.2 A message sent to a repository shows at the next session start and
      at the next prompt in Claude Code and in Codex, once per session.
      2026-12-22 in kontor (branch fix/preserve-edited-duplicates), sessions
      opened in Rex: session start named the change's threads and counted the
      rest; the first prompt named the counted ones (#13, #2, and #3 for
      Claude); #14, sent then, was named at the next prompt in both hosts and
      at the one after in neither. Codex was 0.179.0 by then (upgraded by
      accident through its own update prompt); it warns that
      `[features].codex_hooks` is deprecated, and runs the hooks.
- [x] 3.3 With the board stopped and with the VPS unreachable, a prompt waits
      at most 1.5 s (measured). Unroutable host: 1.12-1.13 s; nothing
      listening on the board's host: 0.12-0.19 s; silent in both. A hanging
      board is covered by the test with a hanging CLI and child.
- [x] 3.4 The Rex binding: the `new_split` call of D6, run from a `rex do`
      script, opens `flow-mail-ui` beside the pane with Donald's inbox and
      preview (command as an argv list). Writing it into `init.lua` stays
      Donald's step; the order says to propose the lines, not write them.

## 4. Review, archive, ship

- [x] 4.1 Code review of the diff (step 4). Reviewer: codex through
      `reviewer-cli.sh`, as for stage 1, with the-pragmatic-programmer and
      refactoring (both read). Input: the whole diff without `openspec/`,
      57 905 bytes, plus proposal, design, tasks and spec deltas as
      requirements; nothing withheld. Verdict REQUEST-CHANGES, 1 HIGH and 4
      MEDIUM, all adopted with a test each: the deadline wrapper now bounds the
      drain after the CLI exits and caps output at 1 MiB (which also bounds
      jq's work); `notify` reads exactly one JSON document; a failed follow at
      session start silences it; ids and change ids are checked as whole
      strings, not line by line (`valid_id`, `valid_change`, `valid_word`). The
      automated commit security review's MEDIUM (a label value can carry
      words) is answered by the stage-1 frame at the end of the notice, with
      the per-thread budget cut from 360 to 300 bytes. Not changed:
      `valid_ticket` still applies a repository's own pattern with `grep -x`
      (a follow-up; ticket ids never reach a hook's output).
- [x] 4.2 Archive; validate green.
- [ ] 4.3 PR; logbook entry; order status.
