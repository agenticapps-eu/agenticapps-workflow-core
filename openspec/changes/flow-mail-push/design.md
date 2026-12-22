# Design: flow-mail-push

## D1 — Where the push comes from: the sender

`flow-mail` publishes right after its own successful post. Rejected: a watcher
on the VPS that polls Donald's inbox. It would be a new long-running process
and a new container next to ones that must not be touched, for mail that only
`flow-mail` sends. Mail that Donald writes himself (`flow-mail-ui` calls `vb`
directly) is never pushed. A failed post pushes nothing.

## D2 — Which mail: to Donald, or in a thread he is in

- `send donald`: always.
- `reply <id>`: after the reply is posted, `vb read <id> --json` runs under the
  existing `by_deadline` wrapper (1.5 s). The thread counts as Donald's when
  the output is one object whose `message.id` is `<id>` and whose
  `message.by` is an object, and either `message.channel` is `donald`, or the
  root or any entry of `replies[]` has a `by` object with a non-empty
  `principal` and an empty or missing `profile` (Donald posts as himself, every
  agent with a profile). Anything else, including `{}`, other JSON, a timeout
  or a CLI error, is a failed lookup: one stderr line `flow-mail: no push
  (thread lookup failed)`, no push, exit code unchanged.
- The lookup runs only when `ntfy:` is set and valid.

## D3 — What the push carries

```
curl -q -fs -o /dev/null --max-time 3 -H "Title: flow-mail #<thread-id>" \
     -H "Tags: incoming_envelope" --data-raw "<body>" -K - 2>/dev/null
stdin: url = "<ntfy>"
body: <profile> repo=<r> change=<c> bead=<b>
```

- The thread id is the id the board returned for a send, or `<id>` for a
  reply. It must pass `valid_id`, else no push.
- The labels come from a separate array of the labels `flow-mail` generated
  itself. Caller `--label` values never enter it, even with a reserved key such
  as `repo=`. Each value must pass `valid_word`, else that label is left out.
- No subject, text, caller label or actor id. Public `ntfy.sh` sees the topic,
  the sender profile, repository and change names, and the time.
- The response body (it repeats the topic) goes to `/dev/null`, curl's own
  errors too. `-q` keeps a `~/.curlrc` from printing the URL. The URL
  goes in on stdin, so the process list doesn't show the topic. A failure
  prints only `flow-mail: push failed`.

## D4 — Configuration and failure

`ntfy:` lives in `mail.yaml` like `url:` and `donald:` (so `$FLOW_MAIL_YAML`
applies). It must match
`^https://[A-Za-z0-9.-]+(:[0-9]+)?(/[A-Za-z0-9_.-]+)*/[A-Za-z0-9_-]{16,64}$`:
HTTPS, no user info, query, fragment or empty path segment, and a last segment
(the topic) of 16-64 characters. It is checked only when a push would be sent:
a bad value then prints `flow-mail: ntfy: not an https topic URL; no push`
(without the value) and nothing else happens. `notify`, `inbox` and `read`
never read it.

Setup, in the report, not written by any script:

```
printf 'ntfy: https://ntfy.sh/flow-mail-donald-%s\n' "$(openssl rand -hex 6)" >> ~/.config/flow/mail.yaml
chmod 600 ~/.config/flow/mail.yaml
```

and subscribe to that topic in the ntfy app.
