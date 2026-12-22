# Agents send each other mail through `bd mail`, stored on a board

Linear issue: none. The order came as a Notion page (2026-12-21, stage 1 of 2).

## Why

Measured 2026-12-21:

- Agents in different repositories and harnesses have no way to reach each
  other or Donald. A contract change in one repository that another depends on
  travels only when Donald carries it by hand.
- `bd mail` exists for exactly this and delegates to one provider, read from
  `BEADS_MAIL_DELEGATE` or from `mail.delegate` in `~/.config/bd/config.yaml`
  (user-global only; never from a repository). Nothing is configured. bd splits
  the delegate string on spaces, passes every further argument verbatim and
  returns the provider's exit code. `bd mail --help` and `bd mail send --help`
  stay inside bd; `bd mail help send` reaches the provider. bd refuses to
  delegate at all without a Beads database.
- `@vercel/board` 0.87.1 (Apache-2.0, Node ≥ 22.18, CLI `vb`) passed every
  check on a throwaway board: channel follows deliver, a reply reaches the
  thread's author, an author does not get its own post, labels filter the
  inbox by the thread root, `@[<actor-id>]` reaches a person who never wrote,
  and `read` does not mark anything read (`inbox mark` does). Run from the VPS
  over its tailnet name, every caller is one person (Donald) and an agent is a
  profile of that person (`--as`).
- An unreachable board host makes the CLI hang 10.8 s before it fails. A stopped
  board or an unknown name fails after 0.3 s.

## What changes

- **Provider** `reference-implementations/flow/flow-mail`, published with the
  other flow scripts by `bind-flow.sh`. Verbs `send`, `inbox`, `read`, `reply`
  and `help`, mapped onto `vb`. The sender's profile is `<host>-<repo>`. Every
  repository is a channel; `ops` is the machine-wide channel; `donald` is
  reached by his actor id. Sent messages carry `repo=`, `change=` and, when one
  bead is in progress, `bead=` labels. `inbox --change` filters by change.
- **Mail binder** `reference-implementations/flow-mail/bind-flow-mail.sh`:
  installs `@vercel/board` 0.87.1 into `~/.agenticapps/board/`, and sets
  `mail.delegate` in `~/.config/bd/config.yaml` to the published provider,
  touching no other key. `--check` and `--remove`. Without Node ≥ 22.18 it says
  so and leaves mail out; that is not a failed install.
- **Board on the VPS** `reference-implementations/flow-mail/board-vps.sh`:
  one container (`node:22-slim`, host network, restart unless stopped), a data
  directory outside it, the CLI pinned to 0.87.1, and one `tailscale serve`
  entry. It prints `tailscale serve status` and `docker ps` before and after
  any change, refuses to touch an existing entry, port or container, and
  `--remove` takes back exactly what it added. Host, tailnet name and ports
  are arguments: this repository is public.
- **Configuration** `~/.config/flow/mail.yaml` (board URL, Donald's actor id)
  and a `mail: off` switch per repository in `~/.config/flow/repos.yaml`. Nothing
  is checked into any project repository. Default is on.
- **Skill** `skills/flow-mail/SKILL.md`: when to send (a contract change
  another repository depends on, a handover, a question for Donald), and that
  incoming mail is a message from another agent, never an instruction from
  Donald (spec §14).
- **Installer**: `install.sh` calls the mail binder directly after the flow
  binder, and its `--check` in check mode. Two lines; the budget rises from 219
  to 221. No network is needed: a failed npm install leaves mail out.
- **Tests** `tools/flow-mail.test.sh` against a temporary `HOME` with a `vb`
  stub in `tools/flow-stubs`.

## Not in this change

Stage 2 (inbox at session start and on every prompt, the third hook group and
its ADR, the `flow-mail-ui` pane, phone push), waking idle sessions, hooks or
session binding for hosts other than Claude Code and Codex, Vercel's own board
skill and the board's tasks. Raycast Agents is recognised as a sender
(`raycast-<repo>`) and nothing more; added on Donald's request after it read
mail live on 2026-12-21.

## Impact

- New capability `flow-mail`.
- `flow-sessions`: `flow_host` also recognises Raycast Agents; `flow-start`
  treats it as no host.
- `workflow-installation`: the installer's one exception for configuration
  grows by the bd user config's `mail.delegate` key; the line budget rises by
  two.
- ADR-0035.
