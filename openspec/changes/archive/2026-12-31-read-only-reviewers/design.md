# Design: read-only-reviewers

One script changes, `reviewer-cli.sh` (1.6.0). Everything below was run on 2026-12-31 with
Codex 0.180.0 and Claude Code 2.1.358 in a throwaway repository that brought its own
config, hook, MCP server and instruction file, each set to leave a trace.

## D1. Codex

`--sandbox read-only` alone is not enough. Files stayed safe, but Codex still had web
search and 993 connector tools of the signed-in account, Gmail and Slack among them, and
it could list `~/.ssh`. So:

| Setting | What it closes | Seen |
|---|---|---|
| permission profile `reviewer`: `:root` read, home none, repository and skill store read | writes, network, reading the home directory | writes, `curl`, `~/.ssh` and `~/.codex/auth.json` refused; repository and store readable; links from the repository to `~/.ssh` and to a writable directory refused too |
| `--ignore-user-config` | user's sandbox mode, MCP servers, and trust in the repository | the repository's MCP server and hook ran in the control, not here |
| `--disable hooks` | hooks in `~/.codex/hooks.json`, which the flag above leaves on | the user's hook ran without it, not with it |
| `--disable apps`, `--disable plugins`, `--web-search disabled` | connectors, plugin tools, web | no such tool left in the list |
| `--disable browser_use`, `computer_use`, `image_generation`, `--no-subagents` | tools a review does not need | gone from the list |
| `shell_environment_policy.inherit="core"` | the caller's environment | without it `env` listed API keys and tokens, with it none |
| `--ignore-rules` | `.rules` files that allow commands | not probed |
| `project_doc_max_bytes=0` | the repository's `AGENTS.md` | not in the prompt; with the default it is |

`--sandbox` and a profile exclude each other: with both, `--sandbox` wins and the home
directory is readable. The profile is therefore passed alone. A Codex that does not know
one of the options exits with an error, and the next reviewer is asked.

The shell stays. It is how Codex reads files.

**The cost is `git`.** It checks every directory above the repository and fails on the
closed home. Plan review and code review both hand over their text in the prompt, and the
other read-only reviewers have no `git` either.

`--ignore-user-config` also drops the model. Without it Codex took another model at effort
`none`. The wrapper reads `model` and `model_reasoning_effort` from the user's
`config.toml` and passes them on.

Rejected: *`--sandbox read-only`*, which keeps `git` and lets a hidden instruction quote a
private key into `REVIEWS.md`, a file that gets pushed. *A profile on `:minimal`*, which
closes more on paper, but it could write to `/tmp`. *A list of closed directories*, which
misses the next one.

`CODEX_HOME` gets a closed rule of its own, because the repository could contain it. A
repository at or above the home directory is refused, for Claude too.

## D2. Claude

`claude -p --restricted --safe-mode --strict-mcp-config --tools Read,Glob
--permission-prompts none --no-session-persistence --add-dir <skill store>`, started in
the repository root.

`--restricted` ignores user, project and local settings and holds the file tools to the
working directory and `--add-dir`. `--safe-mode` turns off hooks, plugins and `CLAUDE.md`,
`--strict-mcp-config` the MCP servers. Seen: only `Read` and `Glob` in the tool list; a
file outside, a link leading outside and `~/.ssh` refused; the repository's hook and MCP
server ran in the control, not here.

Rejected: *`--bare`*. It does not read the sign-in of a subscription.

## D3. What stays open

- What a reviewer reads goes to its vendor. That is the review.
- Text in the repository can still sway the review. In the real run Codex opened
  `AGENTS.md` by itself and followed its harmless line. It can change what a review says,
  not what the reviewer can do.
- Codex can read outside the home directory, such as `/tmp` and `/etc`.
- The user's own `~/.codex/AGENTS.md` still reaches Codex. It is the user's text, not the
  repository's.
- Settings an administrator installs for the machine still apply. There are none here.
- Claude runs on the account's default model, because the user's settings are not read.
- Both protections are only as good as the vendor's flags. A new version needs a new
  probe. The plan review asked for a version check that refuses the review. Not built: it
  would stop reviews after every update. An unknown option already ends in an error, and if
  Codex ever ignored the profile, it would fall back to its own read-only sandbox, because
  the repository is not trusted.
