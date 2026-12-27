## ADDED Requirements

### Requirement: A pointer lets bd find the store without BEADS_DIR

`flow-store-link [<repo> ...]` SHALL write `.beads/redirect`, holding the path of
`~/.beads-stores/<repo>`, into the main checkout of each named repository, or of
every repository with a store. It SHALL write nothing where git does not ignore
`.beads` or where `.beads` exists and is not such a pointer, and SHALL name the
reason. `--check` SHALL report and write nothing. `--remove` SHALL remove only a
pointer to flow's store. A symbolic link, and a file git tracks, SHALL count as
not such a pointer. A repository name SHALL be a plain word. Only a main checkout
SHALL be linked, and when several checkouts have the name and `repos.yaml` names
none, none of them. No store SHALL be changed.

The exit code SHALL be 0 when every repository with a checkout is as asked, 1
when one is not, and 2 for a wrong argument.

#### Scenario: bd without BEADS_DIR

- **WHEN** a repository is linked and `bd` runs without `BEADS_DIR` in its main
  checkout, a directory of it or a linked worktree
- **THEN** it SHALL use `~/.beads-stores/<repo>`, and git SHALL show no change

#### Scenario: Linked twice

- **WHEN** `flow-store-link` runs again
- **THEN** it SHALL change nothing and exit 0

#### Scenario: The ignore rule is missing

- **WHEN** git would show `.beads/redirect` as untracked
- **THEN** nothing SHALL be written, the rule SHALL be named and the exit code
  SHALL be 1

#### Scenario: The repository uses Beads itself

- **WHEN** `.beads` holds anything but a pointer to flow's store
- **THEN** it SHALL be left as it is, also with `--remove`

#### Scenario: A checkout is not found

- **WHEN** a store has no main checkout on this machine
- **THEN** it SHALL be named and skipped, and the others SHALL be linked
