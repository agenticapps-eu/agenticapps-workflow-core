# The installer binds the skills of OpenSpec 2

Linear issue: none. Second of three changes that move the workflow from OpenSpec 1.6.0
to 2.5.0.

## Why

`bind-openspec-tools.sh` generates into its own store with `openspec init --tools <host>`
and links the result into each host. With 2.5.0 that command writes into the user's home
instead: real files in `~/.agents/skills`, links in `~/.claude/skills` and
`~/.vibe/skills`. The store stays empty and the binder reports 0 skills.

The store is also never refreshed. A directory that exists counts as done, so after an
update of the CLI every host keeps the old skills. And the 1.6.0 generator wrote
`~/.codex/prompts/opsx-*.md` into the real home even when the binder was given another.

## What Changes

- The binder generates one set of skills for all hosts, in
  `~/.agenticapps/openspec-tools/skills`, and links it into each host's own directory.
  These are the seven skills of 2.5.0; `openspec` is the new one.
- It generates again on every run. The CLI runs in a scratch home, so it writes nothing
  into the real one. If it fails, the links and the store stay as they were.
- It binds no `/opsx` commands: 2.5.0 has none.
- For each host it binds, it removes what earlier versions left: links into the store
  that no longer belong, the `opsx` command links, the host's old store directory, and
  for Codex the `opsx-*.md` prompts nobody edited. Everything else stays.
- `--check` counts seven skills.
- It needs OpenSpec 2. With 1.6.0 it says so and changes nothing.
- CI runs the binder's test with the pinned CLI.

Not in this change: installing 2.5.0 on this machine, and the texts that name `/opsx`
commands.

## Impact

After the update to 2.5.0 `install.sh` has to run once; until then the old links go on
working. `openspec update` refuses to touch the linked skills and exits 1, so after a
later update of the CLI it is `install.sh` again that refreshes them.
