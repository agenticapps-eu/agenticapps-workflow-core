# gemini-arm-reads-skills

Linear issue: none.

## Why

The `gemini` reviewer arm has returned no review in every plan review and code
review run on 2026-12-18. `reviewer-cli.sh` 1.3.0 lets `agy` read only inside
the repository the wrapper runs in; a read anywhere else is auto-denied in
headless mode and agy ends the turn with an empty response, which the wrapper
turns into exit 1.

The plan-review prompt causes such a read on every run. `run-plan-review.sh`
asks each reviewer to read the `the-pragmatic-programmer` rule set first, and
that skill lives in the shared skill store `~/.agents/skills`, outside every
repository. Measured on 2026-12-18 with agy 1.6.0:

- a prompt that uses no tool: review text, exit 0;
- a prompt that reads `README.md` inside the repository: exit 0;
- a prompt that reads `~/.agents/skills/the-pragmatic-programmer/SKILL.md`:
  no text, exit 1, agy stderr `a tool required the "read_file" permission that
  headless mode cannot prompt for, so it was auto-denied`.

So the second-vendor review the workflow relies on has been Codex alone.

The fix was probed against agy 1.6.0 directly, with the settings this change
writes (`allowNonWorkspaceAccess: false`, reads allowed in the repository and in
one more root, every other tool kind denied), using a fake store with canaries:

- a file inside the allowed store: read, its text returned;
- a symlink inside the store whose target is outside it: denied, no text;
- a sibling directory whose name extends the store's (`store-private`): denied;
- a file outside both roots: denied;
- with the real `~/.agents/skills` allowed, the rule set's `SKILL.md`: read,
  no denial.

agy checks the canonical target of a read, and an allowed root does not match
a longer sibling name, so "the repository, the skill store, nowhere else" holds
without any check of the wrapper's own. A skill in the store that is itself a
symlink to elsewhere stays unreadable; the rule sets the workflow names are
real directories there.

## What changes

- `reviewer-cli.sh` 1.4.0: the gemini arm also allows reads inside the shared
  skill store, `~/.agents/skills` resolved to its real path, when that
  directory exists. Everything else stays: plan mode, a `gemini-*` model, deny
  rules for commands, writes, web, browser, downloads and MCP, and no read
  anywhere else under `$HOME`.
- `tools/reviewer-cli-conformance.sh`: the allow list is the repository plus
  the skill store, and only the repository when the store does not exist.
- Spec `plan-review-production`: the gemini requirement names the skill store
  as the one readable place outside the repository.

## Alternatives rejected

- `--dangerously-skip-permissions`: lets an instruction in the change under
  review read `~/.ssh` or credentials into the review text.
- Dropping the rule-set request for the gemini arm: the lens is lost for one
  vendor only, and any other read outside the repository still empties the
  review.
- A per-prompt list of readable paths passed by the caller: a second interface
  for one caller; the skill store is where every rule set the workflow names is
  installed.

## Not in scope

- Reads of skills that resolve outside `~/.agents/skills` (for example core's
  own `skills/` seen from a worktree). Not observed as a cause; the next failure
  will show its path on stderr.
- Recording a failed reviewer's stderr in `REVIEWS.md`: worth its own change.
