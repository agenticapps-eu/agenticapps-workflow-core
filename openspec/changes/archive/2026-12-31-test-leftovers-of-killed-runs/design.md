# Design: test-leftovers-of-killed-runs

## D1. The result is required, the mechanism is an example

What a test creates differs per project, and so does what can serve as a lock. The
rule therefore asks for the result: leftovers are recognised and deleted, parallel
runs are left alone. The lock with run IDs in the names is named as one way.
Requiring it everywhere was the alternative; it would not fit a project without a
service that releases a lock when a connection ends.

Deleting by age was considered as the example. It needs a guess at how long a run
may take, and a wrong guess deletes what a slow parallel run still uses.

## D2. When the cleanup happens stays open

In neuroflash-agent #895 it happens at the end of a run. At the start works too. The
rule says "a later run" and leaves the moment to the project.

## D3. No automated test

The rule governs how tests in other repositories are written. A test that greps the
skill for its own words would only repeat them. Checked by hand instead: the
section 11 block is unchanged and the new text names no host.
