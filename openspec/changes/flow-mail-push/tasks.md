# Tasks: flow-mail-push

## 1. Tests first (RED)

- [ ] 1.1 `tools/flow-mail.test.sh` with the curl stub logging its arguments and
  stdin: `send donald` pushes once with title, profile and labels and no
  subject or text; `send app` does not push; a reply in a thread on channel
  `donald` and one Donald started pushes; one in an agent's repository
  channel does not; no `ntfy:` sends nothing; a bad `ntfy:` warns and sends
  nothing; a failing or hanging curl leaves exit 0 and the post done; the topic
  never appears in stdout or stderr.

## 2. Implementation (GREEN)

- [ ] 2.1 `flow-mail`: `push` after `send` and `reply`; the stub's `read --json`
  gains channel and author.
- [ ] 2.2 `CHANGELOG.md`; skill `flow-mail` names the push in one line.
- [ ] 2.3 All suites green, shellcheck clean.

## 3. Live

- [ ] 3.1 Donald adds `ntfy:` and subscribes; `send donald` from a session
  arrives on the phone with no text, and a send to a repository doesn't.

## 4. Review, archive, ship

- [ ] 4.1 Code review of the diff by codex (reviewer-cli.sh).
- [ ] 4.2 Archive; validate green.
- [ ] 4.3 PR; logbook entry; order status.
