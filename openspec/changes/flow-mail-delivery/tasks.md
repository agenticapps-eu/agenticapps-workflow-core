# Tasks: flow-mail-delivery

## 1. Tests first (RED)

- [ ] 1.1 `tools/flow-mail.test.sh`: `notify` shape (ids, profiles, allowed
      labels, `flow-mail:` prefix, at most five plus a count, the read
      command); hostile fields left out; `--change` and its second line;
      `--new` announces once and again after a new reply; nothing when off,
      unconfigured or empty.
- [ ] 1.2 Deadline: a probe that gets no answer (stub `curl`) skips the CLI; a
      `vb` stub that sleeps is stopped within 1.5 s and leaves no process.
- [ ] 1.3 `tools/flow-scripts.test.sh`: `flow-session-start` appends the notice
      with `--change`; `flow-session-prompt` prints the `--new` notice in a
      store repo, nothing elsewhere, never `[` or `{` first, exit 0 always.
- [ ] 1.4 `tools/flow-bind.test.sh`: the UserPromptSubmit group for both hosts,
      timeout 3, idempotent, `--check`, `--remove` back to the original JSON.
- [ ] 1.5 `flow-mail-ui`: reply through a file without `--as` (fzf stubbed);
      no fzf, exit 1.

## 2. Implementation (GREEN)

- [ ] 2.1 `flow-mail notify`.
- [ ] 2.2 `flow-session-start`: the notice.
- [ ] 2.3 `flow-session-prompt`.
- [ ] 2.4 `bind-flow.sh`: the third group.
- [ ] 2.5 `flow-mail-ui`.
- [ ] 2.6 ADR-0036; `CHANGELOG.md`; skill `flow-mail` says mail is announced
      and how to read it.
- [ ] 2.7 All suites green, shellcheck clean.

## 3. Live

- [ ] 3.1 Donald runs the install; Codex trusts the new group in `/hooks`.
- [ ] 3.2 A message sent to a repository shows at the next session start and
      at the next prompt in Claude Code and in Codex, once.
- [ ] 3.3 With the board stopped and with the VPS unreachable, a prompt waits
      at most 1.5 s (measured).
- [ ] 3.4 `flow-mail-ui` in a Rex pane: read, reply, mark read.

## 4. Review, archive, ship

- [ ] 4.1 Code review of the diff.
- [ ] 4.2 Archive; validate green.
- [ ] 4.3 PR; logbook entry; order status.
