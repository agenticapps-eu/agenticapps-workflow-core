## ADDED Requirements

### Requirement: flow-done asks for the PR in the repository of origin

Every question of `flow-done` to GitHub SHALL name the repository of the remote
`origin`, also the ones of its background process. It SHALL NOT leave the choice to
`gh`. When `origin` has no URL, `flow-done` SHALL treat that as a GitHub that
could not be asked.

#### Scenario: A second remote is the base of gh

- **WHEN** the checkout has a remote `upstream` with `gh-resolved = base` and the PR
  of the branch is in the repository of `origin`
- **THEN** `flow-done` SHALL find that PR

#### Scenario: The other repository has a PR from a branch of the same name

- **WHEN** the repository of `upstream` has a merged PR from a branch of the same
  name and the PR in the repository of `origin` is open
- **THEN** `flow-done` SHALL treat the change as not merged and leave the epic open

#### Scenario: Only the other repository has such a PR

- **WHEN** the repository of `origin` has no PR for the branch and that of `upstream`
  has one
- **THEN** `flow-done` SHALL say that there is no PR, keep the lock and exit 1

#### Scenario: The background process asks

- **WHEN** the background process looks for the merge in such a checkout
- **THEN** it SHALL ask for the PR in the repository of `origin`

#### Scenario: origin has no URL

- **WHEN** the remote `origin` has no URL and `flow-done` gets as far as asking
  GitHub
- **THEN** the lock SHALL be unchanged and the exit code SHALL be 1
