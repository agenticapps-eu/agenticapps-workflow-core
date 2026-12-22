# Tasks: flow-mail-delivery

## 1. Tests first (RED)

- [ ] 1.1 `tools/flow-mail.test.sh`, `notify`: shape (ids, profiles, allowed
      labels, `flow-mail:` prefix, the read command); hostile fields (text,
      profile, label key and length, id) left out and 600 bytes kept; five
      named and the rest counted, then named on the next `--new`; `--change`
      and its "other" line; `--new` once per session, again after a reply,
      separate per session; session start then prompt; `--new --change` exits
      2; nothing and exit 0 when off, unconfigured, invalid URL, missing `jq`,
      `curl`, `perl` or CLI, or bad profile. The `vb` stub models the measured
      inbox JSON.
- [ ] 1.2 Follow: a fresh profile is followed and backfilled by `notify`, never
      by `notify --new`.
- [ ] 1.3 Deadlines: no probe answer skips the CLI; a `vb` stub that starts a
      child holding stdout and both sleep is stopped within 1.5 s (`--new`) and
      5 s, and no process is left.
- [ ] 1.4 `tools/flow-scripts.test.sh`: `flow-session-start` appends the notice
      with `--session` and a valid `--change` only; `flow-session-prompt`
      prints the `--new` notice in a store repo, nothing elsewhere, nothing on a
      bad payload or host, never `[` or `{` first, exit 0 always.
- [ ] 1.5 `tools/flow-bind.test.sh`: the UserPromptSubmit group for both hosts,
      no matcher, timeout 3, idempotent, `--check`, `--remove` back to the
      original JSON, a non-array `UserPromptSubmit` refused.
- [ ] 1.6 `flow-mail-ui` (fzf, editor and pager stubbed): reply through a mode
      600 file without `--as`, file removed; empty reply sends nothing; hostile
      id exits 2 without a CLI call; mark read only after a successful read; no
      fzf, exit 1.

## 2. Implementation (GREEN)

- [ ] 2.1 Mail configuration and id rule move into `flow-lib`.
- [ ] 2.2 `flow-mail notify`, with the Perl deadline wrapper.
- [ ] 2.3 `flow-session-start`: the notice.
- [ ] 2.4 `flow-session-prompt`.
- [ ] 2.5 `bind-flow.sh`: the third group.
- [ ] 2.6 `flow-mail-ui`.
- [ ] 2.7 ADR-0036; `CHANGELOG.md`; skill `flow-mail` on notices.
- [ ] 2.8 All suites green, shellcheck clean.

## 3. Live

- [ ] 3.1 Donald runs the install; Codex trusts the new group in `/hooks`.
- [ ] 3.2 A message sent to a repository shows at the next session start and
      at the next prompt in Claude Code and in Codex, once per session.
- [ ] 3.3 With the board stopped and with the VPS unreachable, a prompt waits
      at most 1.5 s (measured).
- [ ] 3.4 The Rex binding in `init.lua` (Donald adds it or approves writing
      it); `ctrl+b>i` opens `flow-mail-ui`: read, reply, mark read.

## 4. Review, archive, ship

- [ ] 4.1 Code review of the diff.
- [ ] 4.2 Archive; validate green.
- [ ] 4.3 PR; logbook entry; order status.
