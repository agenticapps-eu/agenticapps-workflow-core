# Design: flow-mail-push

## D1 — Where the push comes from: the sender

`flow-mail` publishes right after its own successful post. Rejected: a watcher
on the VPS that polls Donald's inbox. It would be a new long-running process
and a new container next to ones that must not be touched, for mail that only
`flow-mail` sends. Mail that Donald writes himself (`flow-mail-ui` calls `vb`
directly) is never pushed.

## D2 — Which mail: to Donald, or in his threads

- `send donald`: always.
- `reply <id>`: when `vb read <id> --json` shows `message.channel` = `donald`,
  or an empty or missing `message.by.profile` (Donald started it). That read is
  one extra CLI call per reply, made only when `ntfy:` is set. If the read
  fails, the reply still goes out and no push is sent.

## D3 — What the push carries

```
POST <ntfy:>            (curl -fsS --max-time 3 --data-binary @-)
Title: flow-mail #<thread-id>
Tags: incoming_envelope
body: <profile> repo=<r> change=<c> bead=<b>
```

The thread id is the id the board returned (for a reply, the thread's id,
not the reply's). The labels are the ones `make_labels` built, so they have
already been validated; caller labels are left out. No subject, text or actor
id. Public `ntfy.sh` sees the topic, the sender profile, repository and change
names, and the time.

## D4 — Configuration and failure

`ntfy:` SHALL match `^https://[^[:space:]]+/[A-Za-z0-9_-]{16,64}$` (HTTPS, a
topic of at least 16 characters so it can't be guessed). Anything else: one
stderr line `flow-mail: ntfy: not an https topic URL; no push`, and no request.
Push failure (curl missing, timeout, HTTP error): one stderr line `flow-mail:
push failed`, exit code unchanged. The topic never appears in output.

Setup, in the report, not written by any script:

```
printf 'ntfy: https://ntfy.sh/flow-%s\n' "$(openssl rand -hex 12)" >> ~/.config/flow/mail.yaml
```

and subscribe to that topic in the ntfy app.
