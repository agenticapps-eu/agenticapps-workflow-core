# Design

`gh -R` takes a git URL as well as `OWNER/REPO`. Checked with gh 2.103.3 for
`https://`, `git@` and `ssh://` URLs of this repository. So the output of
`git remote get-url origin` goes to `gh` as it is, and nothing here parses URLs.

An empty `-R` would make `gh` choose again, which is the bug. A missing URL
is therefore replaced by a text that `gh` refuses with its own error, and the existing
path for a failed `gh` does the rest: lock kept, exit 1, error shown.

Rejected: `gh repo set-default` in the checkout. It changes the user's
configuration, also for their own `gh` calls. Rejected: `GH_REPO`, which does the
same as `-R` but is not visible at the call.

Known limit: an SSH host alias in the URL of `origin` (`git@work:org/repo`) is
not resolved with `-R`. `gh` fails and nothing is released. No repository with a
store uses one.
