# Tasks: flow-mail-push

## 1. Tests first (RED)

- [x] 1.1 Curl stub: logs arguments and stdin; on success prints a JSON body
  containing the topic, on failure an error line containing the URL; can hang.
  `vb` stub: `read <id> --json` shape settable (channel, root and reply
  authors, `{}`, garbage, hang).
- [x] 1.2 `tools/flow-mail.test.sh`: `send donald` pushes once with title,
  profile and generated labels, and no subject, text, caller label (also one
  with key `repo=`) or `@[...]`; `send app` and a failed send push nothing.
  Replies: channel `donald`, a root by Donald, a reply by Donald each push,
  titled `#<id>`; an agent's thread, `{}`, garbage, a lookup failure and a
  hanging lookup do not, print one stderr line and exit 0. No `ntfy:`: no curl
  call and no output. Bad `ntfy:` (http, short topic, `?`, `#`, `@`, `//`):
  one warning without the value, no curl call, no lookup. A failing or hanging
  curl: one stderr line, exit 0, within 3 s. The topic is never in stdout or
  stderr.

## 2. Implementation (GREEN)

- [x] 2.1 `flow-mail`: generated labels kept apart from caller labels; `push`
  after `send` and `reply`; the thread lookup under `by_deadline`.
- [x] 2.2 `CHANGELOG.md`.
- [x] 2.3 All suites green, shellcheck clean.

## 3. Live

- [x] 3.1 `ntfy:` added to Donald's `mail.yaml` with a random topic, mode 0600
  (2026-12-22, on Donald's word).
- [x] 3.2 Donald subscribes; `send donald` from a session arrives on the phone
  with no text, and a send to a repository doesn't. (2026-12-22: #16
  and #17 arrived in the ntfy app with profile and labels only, #15 to a
  repository did not. The phone shows no alert for any ntfy topic at the
  moment, so that is the app or the phone, not this change.)

## 4. Review, archive, ship

- [x] 4.1 Code review of the diff by codex (reviewer-cli.sh).
- [x] 4.2 Archive; validate green.
- [ ] 4.3 PR; logbook entry; order status.
