# Flow Mail, a panel for Orca

Shows Donald's inbox, the channels and the threads of the flow-mail board in Orca's
right sidebar. He can answer a thread, mark it as read and write a new message to a
channel or an agent. Opening a thread leaves it unread, and nothing is sent or marked
without a press.

A draft is kept until it is sent, also when the panel closes; it lies in Orca's plugin
data. When a send fails, sending the same text again does not send it twice. A message
to an agent goes to the channel `donald` and names the agent.

The worker runs `~/.agenticapps/bin/flow-mail-ui --json` (`$FLOW_BIN` overrides the
directory) and nothing else. Address, id rules and errors are that script's matter.

## Load it

Needs `flow-mail-ui` 1.2.0 or later (`./install.sh --host claude --host codex`) and
Orca 1.4.324 or later. Orca asks for approval, because the worker is a process with
your user's rights; it asks Orca only for `workspace:read`, to put the active
workspace's channel first.

```sh
orca plugin inspect reference-implementations/flow-mail/orca-panel
orca plugin install reference-implementations/flow-mail/orca-panel
```

The second command prints the access and the command with `--approve`.
`orca plugin uninstall local.flow-mail` removes it.

## Test it

`tools/flow-mail-panel.test.sh` checks the manifest and runs `orca plugin test` and
`orca plugin check`. CI has no Orca and skips those two.

The scenarios `live`, `live-channels` and `live-channel` show the real board. Orca runs
them with a HOME of their own, so name the paths, and hide Orca's window for `shot`:

```sh
FLOW_BIN=~/.agenticapps/bin FLOW_MAIL_YAML=~/.config/flow/mail.yaml \
FLOW_MAIL_VB=~/.agenticapps/board/node_modules/.bin/vb \
orca plugin shot . --scenario live
```
