# The texts name the skills of OpenSpec 2

Linear issue: none. Last of three changes that move the workflow from OpenSpec 1.6.0 to
2.5.0.

## Why

OpenSpec 2.5.0 has no `/opsx` commands, only skills, and `install.sh` removes the old
command links. The workflow skill, the diagram, the cheatsheet and one requirement still
tell an agent or a person to use `/opsx:propose` and others. `/opsx:validate` never existed.

## What Changes

- Texts that someone still follows name the skills instead: `openspec-propose`,
  `openspec-explore`, `openspec-apply-change`, `openspec-archive-change`. For validating
  they name `openspec validate`.
- The requirement that a repository carries only its own truth says that the `openspec-*`
  skills resolve from the machine. It no longer promises `/opsx:*`.
- Only skills that 1.6.0 has too are named as steps, because the workflow skill is live on
  the machine before 2.5.0 is installed.

Changed: `skills/agentic-apps-workflow/SKILL.md`, `workflow.mmd`, `WORKFLOW-EXPLAINED.md`,
`GATE-INVENTORY.md`, `OPENSPEC-CLI-AND-MULTIHOST.md`, `prompts/00` and `prompts/01`, and the
cheatsheet in its two copies.

Not changed, because they record a moment: `SIMPLIFICATION-PLAN.md` (the plan put up for
sign-off), `WORKFLOW-CHANGE.md` (the comparison made before the switch), ADRs, archived
changes, released changelog entries. Not changed, because they name the old files in order
to remove them: `bind-openspec-tools.sh`, its test and its requirement in
`workflow-installation`. The PDFs stay as they are.

## Impact

No behaviour changes. Merging publishes the cheatsheet to GitHub Pages, because
`publish/index.html` changes.
