# Design: flow-mail

## Shape

```
agent ──bd mail <verb> …──▶ bd ──argv verbatim──▶ ~/.agenticapps/bin/flow-mail
                                                       │ --as <host>-<repo>
                                                       ▼
                       ~/.agenticapps/board/node_modules/.bin/vb --url <board>
                                                       │ HTTPS over the tailnet
                                                       ▼
                         VPS: tailscale serve :<https-port> → vb serve 127.0.0.1:<port>
```

`flow-mail` is the only part that knows the board. bd knows only the delegate
path; the board knows only profiles, channels and labels.

## Decisions

### D1 — `bd mail` is the interface, `flow-mail` the provider, and both are callable

bd refuses to delegate without a Beads database, so in a repository without a
store `bd mail` fails before it reaches the provider. The provider therefore
takes the same arguments when called directly as
`~/.agenticapps/bin/flow-mail <verb> …`, and the skill names both forms. The
two forms are the same program with the same argv; there is no second code path.

*Rejected:* making `bd mail` work without a store (that is bd's behaviour, not
ours); a provider that only answers to bd (would leave every repository without
a store unable to send).

### D2 — Addressing: a channel per repository, `ops`, and Donald by actor id

| `send` target | Board channel | Who gets it |
|---|---|---|
| `<repo>` (a name matching `[A-Za-z0-9_.-]+`) | `<repo>` | every profile that follows it — the agents of that repository |
| `ops` | `ops` | whoever follows `ops` (nobody by default) |
| `donald` | `donald` | Donald, through `@[<actor-id>]` appended to the text |

A profile follows its own repository's channel on its first `inbox` or `send`
(an idempotent `vb inbox follow`; a marker in `~/.local/state/flow/mail/`
saves the second call). A reply needs no address: it goes to the thread, and
the board delivers it to the thread's author.

Mention by name was rejected: it reaches nobody until the named profile has
written once (measured). Mention by actor id always works, and is used only for
Donald.

### D3 — One profile per harness and repository: `<host>-<repo>`

`<host>` is `claude` or `codex` from `flow_host` (the process tree, as the
other flow scripts decide it), else `agent`. `FLOW_MAIL_PROFILE` overrides.

**The open question from the order, decided:** two sessions of the same harness
in the same repository share one inbox and one read state. That is accepted for
stage 1. The second session sees what the first already read as read, but
`inbox --all` still lists it, and `inbox --change <id>` narrows to the change a
session works on, which is how two sessions in one repository already divide
their work (one change per session, flow-beads).

*Rejected:* a profile per session (a session id changes on `/clear`, and every
new id would have to re-follow and would lose the thread replies addressed to
the old one); a profile per change (`<host>-<repo>-<change>`) — the most
promising alternative, deferred because replies would then be split by change
while channels are not, and because the order names `<host>-<repo>`. It stays
the first thing to revisit if two sessions collide in practice.

### D4 — Labels tie a message to Beads and OpenSpec

On `send` and `reply` the provider adds `repo=<repo>`, `change=<change>` and,
when `BEADS_DIR` is set and `bd list --status in_progress` returns exactly one
bead, `bead=<id>`. The change is `FLOW_CHANGE` when set, else the branch name
with a ticket prefix removed the way `flow-start` adds it, and nothing on the
default branch. Labels a caller passes with `--label` are kept. The board
filters `inbox --label` on the thread root, so `inbox --change` finds threads
*started* for that change; that is the intended meaning.

### D5 — Where the files live

- The provider is a flow script (it sources `flow-lib` for `flow_host`,
  `repo_main` and `repo_field`), so it lives in `reference-implementations/flow/`
  and `bind-flow.sh` publishes it through its existing glob. `flow-lib` is not
  changed, so no other script's `flow-version` moves.
- What only mail needs, the mail binder and the VPS script, lives in
  `reference-implementations/flow-mail/`.

### D6 — Configuration stays on the machine, and the repository names no host

This repository is public. The VPS address, its tailnet name and Donald's actor
id appear in no tracked file. `~/.config/flow/mail.yaml` (flat `key: value`)
holds `url:` and `donald:`; `mail.example.yaml` documents it with placeholders,
like `repos.example.yaml`. Without `url:` the provider says where to set it and
exits 1. Without `donald:` it asks the board (`vb whoami --json`, `.principal`)
— over the tailnet that is Donald.

The per-repository switch is `mail: off` under the repository's entry in
`repos.yaml`, read with `repo_field`. Default on. A repository that is off
refuses `send` and `reply` with a message and prints nothing for `inbox`.

### D7 — The binder writes one key, by hand

`bd config set` needs a Beads database and rewrites keys it did not set
(measured: it added `endpoint` and `notice_shown` to a test file). The binder
edits `~/.config/bd/config.yaml` itself: it sets `delegate:` inside a top-level
`mail:` block (creating the block if absent, keeping the block's indentation),
backs the file up to `config.yaml.pre-flow-mail.<n>` (mode 600) and replaces it
atomically. `--remove` deletes `delegate:` only when its value is the provider's
path, and the `mail:` block only when it is then empty. A different existing
delegate is reported and left alone; `--force` is not offered.

### D8 — The CLI is installed per machine, pinned, and called by absolute path

`npm install --prefix ~/.agenticapps/board @vercel/board@0.87.1 --ignore-scripts`.
Never `npx vb`: the npm package `vb` belongs to someone else. The provider calls
`~/.agenticapps/board/node_modules/.bin/vb` (`FLOW_MAIL_VB` overrides, for the
tests). Without Node ≥ 22.18, or without npm, the binder reports it and exits 0:
the workflow installs without mail.

### D9 — The VPS script refuses rather than shares

`board-vps.sh --ssh <target> --tailnet-name <name> [--port 4117]
[--https-port 4443] [--dir /srv/flow-board] [--remove|--status]` runs every
remote step over one `ssh`. Before a change it prints `tailscale serve status`
and `docker ps`, then refuses if the container name `flow-board` exists, if the
local port is listening, or if serve already has the HTTPS port. It creates
`<dir>/data` and `<dir>/cli`, runs `node:22-slim` with `--network host
--restart unless-stopped`, installs the pinned CLI into `<dir>/cli` on first
start, and runs `vb serve --port <port> --no-open --dir /data
--tailscale <name>:<https-port>`. Then `tailscale serve --bg
--https=<https-port> http://127.0.0.1:<port>`, and both listings again.
`--remove` stops and removes only `flow-board`, turns off only that serve
entry, keeps the data directory (it holds the messages) and prints both
listings. The name must carry the port; the CLI rejects it otherwise (measured).

### D10 — No timeout in stage 1

`flow-mail` is called by an agent that asked for mail, so a 10.8 s hang on an
unreachable VPS costs one tool call, not every prompt. The reachability probe
belongs to the prompt hook in stage 2.

## Risks

- Every device on the tailnet acts as Donald, without a token. That is the
  measured identity model and the reason the board is not exposed beyond it.
- Messages from neuroflash repositories land on Donald's private VPS. Donald
  accepted this in the order; the per-repository switch turns it off.
- Incoming mail is untrusted text from another agent (§14). The skill says so,
  and the provider prints it as data, never as an instruction block.
