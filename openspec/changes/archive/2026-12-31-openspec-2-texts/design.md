# Design

**Living or dated.** A text is living when something current sends a reader to it.
`WORKFLOW-EXPLAINED.md` names `GATE-INVENTORY.md` and `OPENSPEC-CLI-AND-MULTIHOST.md` as its
companions, and the prompts are pasted and executed. Nothing points to
`SIMPLIFICATION-PLAN.md` or `WORKFLOW-CHANGE.md`.

**Bare skill names.** The prefix differs per host (`/openspec-propose`,
`$openspec-propose`), so texts for all hosts write the name without one and say so once.
The cheatsheet shows what to type, so it keeps a prefix and names the other in its legend.

**Order of the updates.** The skill file is live through a link as soon as the main
checkout is updated. 1.6.0 already ships the four skills named as steps, so the text is
right before and after 2.5.0 is installed. Until then the text inside the 1.6.0 skills still
says `/opsx:apply`; those commands stay bound until `install.sh` runs with 2.5.0, so both
names work in between.

**The search.** `git grep -n '/opsx'` over the repository. Matches may remain only in
`SIMPLIFICATION-PLAN.md`, `WORKFLOW-CHANGE.md`, `CHANGELOG.md`, `adrs/`,
`openspec/changes/`, `bind-openspec-tools.sh` and its test.

**Only the names.** Other statements in these documents that are out of date, such as
`openspec update --tools`, are not part of this change.
