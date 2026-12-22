# Mail to Donald reaches his phone, without its text

Linear issue: none. The order came as a Notion page (2026-12-21), stage 3,
opened on Donald's word 2026-12-22.

## Why

Measured 2026-12-22, after stage 2 (`flow-mail-delivery`, PR #130):

- Agents tell Donald things with `bd mail send donald`, and he sees them only
  in the `ctrl+b>i` pane or the CLI. When he is away from the Mac, a question
  for him waits until he next looks.
- There is no self-hosted ntfy server on the VPS. No container, service or
  Caddy route exists for one. The VPS already pushes one reminder (the Stimmung
  TestFlight check) to public `ntfy.sh`, and Donald's phone has the ntfy app.
  Donald chose `ntfy.sh` for this too.
- A thread to Donald is either on channel `donald` or one Donald started; the
  board's thread JSON carries `message.channel` and `message.by.profile`, empty
  for Donald himself.

## What changes

- **A push after mail to Donald.** When `mail.yaml` has `ntfy:` (a full topic
  URL), `flow-mail` publishes one push after a successful `send donald`, and
  after a successful `reply` in a thread on channel `donald` or one Donald
  started or answered (a bounded lookup, 1.5 s). The push carries the thread
  id, the sender profile and the `repo=`/`change=`/`bead=` labels `flow-mail`
  generated, never a caller's. **Never the subject or text**: those go to a
  third-party server, and the topic URL is its only secret.
- A push never fails the mail: it waits at most 3 s, and on failure prints one
  line to stderr and the exit code stays 0. Without `ntfy:` nothing changes.
- **Setup.** `ntfy:` with a random topic in `mail.yaml` (mode 0600), and a
  subscription in the app. The topic is in no tracked file.

## Not in this change

- A self-hosted ntfy server, and pushes for mail between agents.
- Message text in the push, a click-through link, or priorities.
- A Stop hook or waking idle sessions.

## Impact

- `flow-mail`: configuration gains `ntfy:`; `send` and `reply` push.
- No ADR: the server is one line of configuration and is reversed by deleting
  it.
