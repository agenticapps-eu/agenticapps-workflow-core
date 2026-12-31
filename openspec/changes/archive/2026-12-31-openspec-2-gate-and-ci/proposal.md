# The gate and CI run with OpenSpec 2.5.0

Linear issue: none. First of three changes that move the workflow from OpenSpec 1.6.0
to 2.5.0.

## Why

CI checks with OpenSpec 1.6.0. The workflow that core publishes for other repositories
installs whatever version is newest, so its verdict can change without a commit. And
nothing tests the gate against a real `openspec`: the conformance harness replaces it
with a stub.

## What Changes

- CI installs OpenSpec 2.5.0 instead of 1.6.0.
- The published workflow `openspec-gate.ci.yml` installs exactly 2.5.0 instead of the
  newest version.
- A new test runs the gate against the installed `openspec`: a sound change passes, a
  change without a scenario is blocked. It also fails when one of the two workflows has
  no exact version or when they differ. CI runs it.

The gate itself does not change. It reads only the exit code of `validate --all`, and
that still means the same. It works with 1.6.0 and 2.5.0.

Not in this change: installing 2.5.0 on this machine, `install.sh` and
`bind-openspec-tools.sh`, and the texts that name `/opsx` commands.

## Impact

2.5.0 is stricter. It fails a change that 1.6.0 passes when a MODIFIED requirement drops
a scenario of the current spec, when a scenario has no body, when a requirement stands
under an unknown section, or when `openspec/config.yaml` is not valid YAML. Repositories
that copy the published workflow meet this in CI. It accepts a requirement
without SHALL and a change that declares `skip_specs: true`, which 1.6.0 refuses.
