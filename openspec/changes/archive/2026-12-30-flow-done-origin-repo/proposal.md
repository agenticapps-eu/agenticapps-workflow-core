# flow-done looks for the PR in the repository of origin

Linear issue: none. Donald's go-ahead of 2026-12-30.

## Why

`flow-done` calls `gh pr view <branch>` without naming a repository, so `gh`
picks one. In a checkout with a second remote that is marked as the base
(`remote.upstream.gh-resolved = base`), that is the other repository.
`flow-done` then says "no PR" although the PR is merged, and the lock and the
worktree stay. Seen on 2026-12-30 in neuroflash-agent-client-oetinger. If the
other repository has a PR from a branch of the same name, `flow-done` would report
that one and could close the epic for work that is not merged.

## What changes

- `flow-done` passes the URL of `origin` to `gh` as the repository, in both of its
  calls: the one that decides and the one of the background process.
- Without a URL for `origin` it fails like any other `gh` error: nothing is
  released.

`flow-done` is the only flow script that calls `gh`, and none of them pushes. The
others name `origin` in every remote ref they read, so they need no change.

Not in scope: a checkout whose `origin` is a fork with its PRs in the parent
repository.
