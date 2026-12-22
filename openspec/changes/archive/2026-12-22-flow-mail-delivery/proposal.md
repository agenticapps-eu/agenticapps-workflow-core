# Mail reaches agents without being asked for, and Donald gets a pane

Linear issue: none. The order came as a Notion page (2026-12-21, stage 2 of 2,
started on Donald's word 2026-12-22).

## Why

Measured 2026-12-21 and 2026-12-22, after stage 1 (`flow-mail`, PR #129):

- Mail works in Claude Code, Codex and Raycast Agents, but only when an agent
  thinks to run `bd mail inbox`. Nothing tells a session that mail has arrived,
  so a contract change sent to another repository waits until that session
  happens to look, or until Donald says so.
- Donald reads his mail only through the CLI. He has no view of his inbox.
- Both hosts run a `UserPromptSubmit` hook before every prompt. Claude Code adds
  a hook's plain stdout to the context. Codex 0.172.0 does the same, but as a
  **developer-role** message, which outranks the user, and it fails a hook
  whose output starts like JSON (`[` or `{`). The `[flow-mail]` frame that
  `inbox` prints starts with `[`.
- From this Mac a reachability probe of the board takes 40–100 ms and an unread
  inbox check 200–280 ms. An unreachable host makes the CLI hang 10.8 s.
- ADR-0034 lets the binder write exactly two hook groups per host (SessionStart,
  SessionEnd). A prompt hook is a third.

## What changes

- **A mail notice.** A new `flow-mail notify` verb prints at most a few lines:
  how many unread threads the profile has, and for each its id, sender profile
  and labels. **Never message text**, because Codex injects hook output as a
  developer message. The lines start with `flow-mail:`, never with `[`. It
  probes the board first (at most 1 s), runs the CLI under one deadline that
  keeps the whole call under 1.5 s, and on any failure prints nothing and exits
  0. It never marks anything read.
- **At session start.** `flow-session-start` appends the notice for the repo,
  filtered to the change when one is known. No new hook group.
- **Before every prompt.** A new script `flow-session-prompt --host <h>`, bound
  by `bind-flow.sh` as a third group, `UserPromptSubmit`, for Claude Code and
  Codex. It announces only threads not announced before to this profile, so a
  waiting message is not repeated on every prompt. Like the session-start
  hook, it runs only in a repository with a Beads store and mail not off.
- **ADR-0036** amends ADR-0034: the binder may write three groups per host. A
  `--remove` removes all three.
- **`flow-mail-ui`.** An fzf script for Donald: his inbox, a thread preview, a
  reply and marking read, as himself (no profile). It is published to
  `~/.agenticapps/bin` like every flow script. The lines for
  `~/.config/rex/init.lua` that open it in a Rex pane are proposed in the
  report, not written.
- **Tests** with the existing stubs: the notice's shape and its deadline
  against a hanging stub, the announce-once state, the third hook group and its
  removal, and the UI's commands against the `vb` stub.

## Not in this change

- **Phone push.** Options with a recommendation go to Donald first. That
  decision comes after this proposal.
- **A Stop hook** that lets an agent continue when mail arrives, waking idle
  sessions (`rex send`) and Hermes as a participant. Each is its own decision
  (loops between agents).
- **Hooks for hosts other than Claude Code and Codex.** Raycast Agents keeps
  stage 1: it mails as `raycast-<repo>` and sees mail when it asks.
- Repositories without a Beads store. They can mail, but get no notice.

## Impact

- `flow-mail`: the `notify` verb and `flow-mail-ui`.
- `flow-sessions`: `flow-session-start` shows the notice; the new prompt hook.
- `flow-hook-binding` and `workflow-installation`: the binder's third group.
  `install.sh` itself does not change.
- ADR-0036, amending ADR-0034.
