# Tests clean up what killed runs leave behind

Linear issue: none. Donald's order of 2026-12-31.

## Why

Some tests create things outside their own process: a database, a login, a
container, a simulator. They remove them in a teardown. After a hard kill no
teardown runs, so the things stay and pile up. The workflow says nothing about it.

## What changes

- `agentic-apps-workflow` 4.8.1 -> 4.9.0: one bullet in *Test runs*. A later run
  recognises what killed runs left and deletes it, without disturbing parallel runs.
  The bullet names one way to do it and an example, neuroflash-agent #895.
- `test-runs` gains the matching requirement.

## Not in scope

- A gate, a script or a check in the flow scripts, and a shared cleanup tool.
- Changes in project repositories.
