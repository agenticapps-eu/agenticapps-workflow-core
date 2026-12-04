# ADR-0033: Code review leaves out what nobody wrote

**Status:** Accepted
**Date:** 2026-12-04
**Linear:** —
**Change:** `code-review-input`

## Context

The workflow said code review reads "the diff" and nothing more, and the
upstream reviewer runs a bare `git diff`. On 2026-12-04 a fleet branch diff
was about 1.8 MB, of which 1.4 MB were frozen contract fixtures and 79 KB the
OpenSpec change directory plan review had already read. Two vendors reviewed
it; one cut its input at 211 KB and had to be run three times on pieces.

## Decision

A code review reads the diff from the merge base with `origin/main`, without
paths marked `linguist-generated` in the repository's own `.gitattributes`, and
without `openspec/`. The record states the input size and lists what was left
out. A session that adds external vendors sends an input over 200 000 bytes to
one of them. The skill carries the commands; `tools/code-review-input.test.sh`
runs them as written.

`linguist-generated` is the marker because GitHub already reads it: the same
paths collapse in the PR view, so the human reviewer and the agent reviewer skip
the same files by one rule. `git diff` accepts it as an `attr:` pathspec
(checked on git 2.54.0), so no script is needed to build the input.

An `attr:NAME` pathspec matches only the bare form, where the attribute is set;
`linguist-generated=true` is a value and needs its own pathspec. Both forms are
matched, because both are common. Any other spelling stays in the input, where
the reviewer sees it, rather than being dropped.

## Rejected alternatives

- **A per-repository list file read by a core script** (a `.reviewignore` and a
  `build-review-input.sh`). A second surface carrying the same fact
  `.gitattributes` can carry, and a script core would have to publish and pin.
- **A size cap that drops the largest files.** Drops written code as readily as
  generated code, and decides by size what should be decided by origin.
- **`git check-attr` piped into excludes.** The fallback in case `attr:`
  pathspecs were unsupported. They are supported, so it is a loop for nothing.

## Consequences

Each repository must mark its generated paths; one that does not gets a review
of everything outside `openspec/`, which is today's behaviour minus the change
directory. A branch can mark its own code generated, but `.gitattributes` is
never left out and the left-out list is in the record, so the marking reaches
the reviewer. Attributes are read from the checkout, so the commands run in the
change's worktree; the pathspecs are anchored at the repository root, so the
directory they run from does not narrow them.
