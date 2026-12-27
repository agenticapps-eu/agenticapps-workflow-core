# Design: flow-store-link

## D1. A pointer in the repository, not the store

Moving the stores into the main checkouts was the first plan. It would have
touched every flow script, needed a careful move of each store, and put the data
where `git clean -fdx` or deleting a checkout removes it. bd's own backup lies in
the store and would have gone with it. A pointer gives tools the same and holds
no data.

A symbolic link `.beads` works too. The redirect file is bd's own mechanism and
`bd where` names it.

## D2. The ignore rule is the operator's, and it is checked

The rule belongs in the machine's git ignore file (`~/.config/git/ignore`), not
in a repository's `.gitignore`: a tracked file would show Beads to everyone. Flow
does not write it. `flow-store-link` asks git and links nothing without it. An
ignore rule from another source passes as well: the pointer is then hidden too,
and it holds nothing but a path. That path names the operator's home directory;
a build that copies the checkout can pick it up.

## D3. Anything else under `.beads` is not ours

A repository can use Beads itself, tracked or not. Then `.beads` holds more than
a redirect to flow's store, and the script leaves it alone. The flow scripts go
on setting `BEADS_DIR` and never follow what a repository ships.

## D4. Which checkouts

The store's directory name is the repository's. Its checkout is `path` in
`repos.yaml`, else `~/Sourcecode/*/<repo>`, as in `flow-start`; the lookup moves
to `flow-lib`. `flow-store-link` does not guess between two of that name. Linked worktrees need no pointer: bd looks in the main checkout.

After `git clean -fdx` and for a new store the script is run again by hand; the
flow scripts do not need the pointer.
