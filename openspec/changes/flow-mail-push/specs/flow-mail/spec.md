## ADDED Requirements

### Requirement: Mail to Donald is pushed to his phone without its text

When `~/.config/flow/mail.yaml` has `ntfy:`, `flow-mail` SHALL publish one
push to that URL after a successful `send donald`, and after a successful
`reply <id>` whose thread (`vb read <id> --json`) has `message.channel`
`donald` or an empty or missing `message.by.profile`. A push SHALL NOT be sent
for any other send or reply, nor when `ntfy:` is absent. The push SHALL have
the title `flow-mail #<thread-id>` and a body of the sender profile and the
`repo=`, `change=` and `bead=` labels the command attached, and SHALL NOT
contain the subject, the text, a caller label or an actor id.

`ntfy:` SHALL match `^https://[^[:space:]]+/[A-Za-z0-9_-]{16,64}$`; otherwise
`flow-mail` SHALL print one warning to stderr and send no push. The request
SHALL time out after 3 s. A failed push or a failed thread lookup SHALL print
one line to stderr and SHALL NOT change the exit code or undo the mail. The
`ntfy:` value SHALL NOT appear in any output, and no tracked file SHALL contain
a real topic.

#### Scenario: A message to Donald

- **WHEN** `flow-mail send donald -s "decide X" -m "details"` succeeds with
  `ntfy:` set
- **THEN** exactly one request goes to the `ntfy:` URL, titled with the thread
  id, its body names the profile and labels
- **AND** neither `decide X` nor `details` is in the request

#### Scenario: Mail between agents

- **WHEN** `flow-mail send app …` succeeds, or a reply goes into a thread an
  agent started on channel `app`
- **THEN** no push is sent

#### Scenario: A reply in Donald's thread

- **WHEN** a reply goes into a thread on channel `donald`, or one whose first
  message has no profile
- **THEN** one push is sent, titled with the thread id

#### Scenario: The push fails

- **WHEN** the ntfy request fails or hangs
- **THEN** the mail is posted, stderr has one line, the exit code is 0, and
  the command returns within 3 s of the post

#### Scenario: A bad or missing topic

- **WHEN** `ntfy:` is absent
- **THEN** no request is made and nothing is printed about it
- **AND WHEN** `ntfy:` is `http://…` or has a topic under 16 characters
- **THEN** no request is made and stderr has one warning that does not contain
  the value
