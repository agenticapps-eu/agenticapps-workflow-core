# Design

- **The prompt states the rule; the script does not read the epic for it.** Whether an
  epic forbids merging is free text in any language. A label for it was rejected: it
  would be a second place to say what the epic already says, and it would be forgotten.
- **A held PR ends with the plain `flow-done`, not `--blocked`.** `flow-done` releases the
  lock, watches the PR for up to 180 minutes and closes the epic after the merge.
  A merge later than that needs another `flow-done`, which it already says.
  `--blocked` would need a new session only to close the epic.
- **The user's yes to the merge gets no bead of its own.** An open `needs-decision` bead
  keeps `flow-done` from closing the epic after the merge. The report carries the question.
- The test can only check the text. Whether a model obeys it shows in real runs.
