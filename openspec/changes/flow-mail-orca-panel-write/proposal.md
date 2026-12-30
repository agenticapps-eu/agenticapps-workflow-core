# Proposal: flow-mail-orca-panel-write

## Why

Since 2026-12-28 Donald reads agent mail in Orca. To answer he still needs the fzf
pane in a terminal or the board's web page. Donald released writing from the panel on
2026-12-30.

## What changes

- `flow-mail-ui --json` gets five words: `profiles` lists the agents' profiles, and
  `reply`, `post`, `post-to` and `mark` write as Donald. Text comes on stdin, never
  as an argument. Every send carries a key, so a repeated one posts once.
- The panel gets a reply field and "Mark as read" in a thread, and "New message" to a
  channel or a profile. Drafts survive closing the panel.
- Nothing is sent or marked without Donald's press.

## Impact

- Spec: `flow-mail`: one requirement added, one modified, one renamed and modified.
- Code: `flow-mail-ui` 1.2.0, the plugin 0.2.0, the `vb` stub, both mail tests,
  `CHANGELOG.md`. About 60 lines of script and 200 of panel and worker, plus tests.
- Access stays `workspace:read`. `install.sh` still does not install the plugin.
- Not part of it: an unread counter (Orca offers none for a panel, see design D7),
  delivery into sessions, push, other programs than Orca, removing the fzf pane.
- Linear issue: none. Order: Notion 44492d7ae1e3810490f5f67a1e70abe9.
