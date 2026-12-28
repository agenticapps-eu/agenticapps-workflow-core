# Proposal: flow-mail-orca-panel

## Why

Donald works in Orca since 2026-12-27. Mail from agents reaches him through
`flow-mail-ui`, an fzf pane that needs a terminal, or the board's web page. He
wants to see it in Orca itself: his inbox, the channels and the threads.

An existing plugin (`orca-board-status`) was checked and rejected: it does not
show the board but posts agent status into channels named like the mail channels.

## What changes

- `flow-mail-ui` gets `--json`: inbox, channels, one channel, one thread, each as
  one small JSON object, with a 1 s reachability probe and a deadline.
- A new Orca plugin in `reference-implementations/flow-mail/orca-panel/`: a
  sidebar panel and its worker. The worker runs `flow-mail-ui --json` and nothing
  else.
- This change only reads. Answering, marking as read and new messages follow in a
  later change, after Donald has seen this one.

## Impact

- Spec: `flow-mail`, two added requirements.
- Code: `flow-mail-ui`, the plugin folder, `tools/flow-mail.test.sh`, a new
  `tools/flow-mail-panel.test.sh`, one CI line, `CHANGELOG.md`.
- `install.sh` does not install the plugin. Donald loads it by hand, because a
  plugin with a worker needs his approval.
- Access: Orca runs a worker as a normal process of the user. The listed
  capability (`workspace:read`) limits what it may ask Orca for, not what the
  process could do on the machine.
- Not part of it: agent status on the board, delivery into sessions, push, other
  programs than Orca. The fzf pane stays.
- Linear issue: none. Order: Notion 44492d7ae1e3810490f5f67a1e70abe9.
