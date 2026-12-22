## MODIFIED Requirements

### Requirement: Configuration is per machine and no project file is written

`flow-mail` SHALL read the board URL from `url:`, Donald's actor id from
`donald:` and the push topic URL from `ntfy:` in `~/.config/flow/mail.yaml`
(`$FLOW_MAIL_YAML` overrides), a flat `key: value` file. It SHALL pass the URL
to every CLI call with `--url`. Without a URL it SHALL say which file and key to
set and exit 1. Without `donald:` it SHALL use the `principal` of `vb whoami
--json`; that is the one CLI call made without `--as`. A failed lookup or an
empty principal SHALL abort a send to `donald` with exit 1. `ntfy:` is optional
and read only when a push would be sent.

A repository whose `repos.yaml` entry has `mail: off` SHALL refuse `send`,
`read` and `reply` with a message naming the switch and exit 1, and SHALL make
`inbox` print nothing (with `--json`, an object with an empty `items` list) and
exit 0, without a CLI call. A `send` whose target repository has `mail: off` SHALL be refused the same
way.

`flow-mail` SHALL write no file in a project repository. It reads there only
git metadata (common dir, branch, default branch) and, through `bd`, the
Beads store. No tracked file in this repository SHALL contain a board host name,
tailnet name, address, actor id or push topic other than placeholders.

#### Scenario: No URL configured

- **WHEN** `~/.config/flow/mail.yaml` is missing or has no `url:`
- **THEN** `flow-mail inbox` names the file and the key and exits 1 without
  calling the CLI

#### Scenario: Donald's id from the board

- **WHEN** `donald:` is absent and a message is sent to `donald`
- **THEN** the mention uses the `principal` that `vb whoami --json` returns
- **AND** when that call fails or returns no principal, nothing is posted and
  the exit code is 1

#### Scenario: Mail is off for a repository

- **WHEN** the repository's entry in `repos.yaml` has `mail: off`
- **THEN** `send`, `read` and `reply` exit 1 naming the switch, `inbox` prints
  nothing and exits 0, `inbox --json` prints an object whose `items` is empty,
  and no CLI call is made

#### Scenario: Mail is off for the target

- **WHEN** `send app …` runs and `app` has `mail: off`
- **THEN** nothing is posted and the exit code is 1

#### Scenario: The project stays untouched

- **WHEN** any verb runs in a repository
- **THEN** `git status --porcelain --ignored` in that repository is unchanged

## ADDED Requirements

### Requirement: Mail to Donald is pushed to his phone without its text

When `ntfy:` is set, `flow-mail` SHALL publish one push to it after a
successful `send donald`, and after a successful `reply <id>` in a thread that
is Donald's. A thread SHALL be Donald's when `vb read <id> --json`, run within
1.5 s, prints one object whose `message.id` is `<id>` and whose `message.by` is
an object, and either `message.channel` is `donald` or the root message or a
reply has a `by` object with a non-empty `principal` and an empty or missing
`profile`. Any other lookup result SHALL be a failed lookup: one line on
stderr, no push. No push SHALL be sent for any other send or reply, for a
failed send or reply, or when `ntfy:` is absent; then no lookup is made either.

The push SHALL have the title `flow-mail #<thread-id>`, where the id passes the
id rule, and a body of the sender profile and the `repo=`, `change=` and `bead=`
labels that `flow-mail` generated itself, each value matching
`[A-Za-z0-9_.-]+`. It SHALL NOT contain the subject, the text, any caller label
(even one with a generated label's key) or an actor id.

`ntfy:` SHALL match
`^https://[A-Za-z0-9.-]+(:[0-9]+)?(/[A-Za-z0-9_.-]+)*/[A-Za-z0-9_-]{16,64}$`;
otherwise, when a push would be sent, `flow-mail` SHALL print one warning to
stderr and make neither the lookup nor the push. The push SHALL time out after
3 s. A failed push SHALL print exactly one line to stderr. Neither a failed
push nor a failed lookup SHALL change the exit code or undo the mail. The
`ntfy:` value and the server's response SHALL NOT appear in any output.
`notify`, `inbox` and `read` SHALL NOT read `ntfy:`.

#### Scenario: A message to Donald

- **WHEN** `flow-mail send donald -s "decide X" -m "details" --label
  repo=other --label k=v` succeeds with `ntfy:` set
- **THEN** exactly one request goes to the `ntfy:` URL, titled with the thread
  id, and its body names the profile and the generated labels
- **AND** `decide X`, `details`, `repo=other`, `k=v` and `@[` are not in the
  request

#### Scenario: Mail between agents, or no mail

- **WHEN** `flow-mail send app …` succeeds, a reply goes into a thread an agent
  started on channel `app` that Donald never answered, or a send or reply fails
- **THEN** no push is sent and the mail's exit code is unchanged

#### Scenario: A reply in Donald's thread

- **WHEN** a reply goes into a thread on channel `donald`, one whose root has
  no profile, or one where Donald replied
- **THEN** one push is sent, titled with the thread id, not the reply's id, and
  without the reply's text

#### Scenario: The lookup fails

- **WHEN** `vb read <id> --json` prints `{}`, something that is not JSON, an
  error, or does not return within 1.5 s
- **THEN** the reply is posted, stderr has one line, no push is sent, and the
  exit code is 0

#### Scenario: The push fails

- **WHEN** curl is missing, or the ntfy request fails or hangs
- **THEN** the mail is posted, stderr has one line, the exit code is 0, the
  command returns within 3 s of the post, and neither the topic nor curl's
  own message is printed

#### Scenario: A bad or missing topic

- **WHEN** `ntfy:` is absent
- **THEN** no lookup or request is made and nothing is printed about it
- **AND WHEN** `ntfy:` uses `http://`, has a topic under 16 characters, or
  contains `?`, `#`, `@` or an empty path segment
- **THEN** no lookup or request is made and stderr has one warning that does
  not contain the value
