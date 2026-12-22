## MODIFIED Requirements

### Requirement: SessionStart prints the change state as plain text

`flow-session-start` SHALL print plain text on stdout: the store, the current
change's epic, in-progress, ready and waiting beads, open needs-decision beads
and the memories. It SHALL tell the session how `BEADS_DIR` is set. With
`CLAUDE_ENV_FILE` set it SHALL export it there; otherwise it SHALL print the
prefix rule. It SHALL mark the pane fresh on `source` `startup` or `clear`.
It SHALL then append the output of `flow-mail notify` for the profile
`<host>-<repo>`, with `--change` when the change is known; that notice adds
at most 1.5 s and nothing when mail is off, unconfigured or unreachable.

#### Scenario: A host with an environment file

- **WHEN** `CLAUDE_ENV_FILE` is set
- **THEN** `BEADS_DIR` SHALL be appended to it as an export line

#### Scenario: A host without one

- **WHEN** it is not set
- **THEN** the output SHALL tell the session to prefix every `bd` call with
  `BEADS_DIR=<store>`

#### Scenario: Unread mail at session start

- **WHEN** a session starts in a repository with a store and the profile has
  an unread thread for the current change
- **THEN** the output ends with lines beginning `flow-mail:` that name it

## ADDED Requirements

### Requirement: Before each prompt, new mail is announced

`flow-session-prompt --host <claude|codex>` SHALL be the `UserPromptSubmit`
hook. It SHALL read the payload's `cwd` from stdin and do nothing else with the
payload. In a repository with a store, it SHALL print the output of
`flow-mail notify --new` for the profile `<host>-<repo>`. Anywhere else it SHALL
print nothing. It SHALL never print a decision that blocks the prompt, SHALL
print nothing that begins with `[` or `{`, and SHALL always exit 0.

#### Scenario: New mail

- **WHEN** a prompt is submitted in a repository with a store and an unread
  thread not announced before
- **THEN** the hook prints the notice and exits 0

#### Scenario: Nothing new

- **WHEN** the same thread is still unread at the next prompt
- **THEN** the hook prints nothing

#### Scenario: No store

- **WHEN** a prompt is submitted in a repository without a store
- **THEN** the hook prints nothing, calls no board and exits 0
