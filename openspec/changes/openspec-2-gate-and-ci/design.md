# Design

**Measured, 1.6.0 against 2.5.0.** The harness gives 98 passed, 0 failed with both on
PATH. The gate on scratch repositories with the real CLI, exit codes of `--ci`:

| Change | 1.6.0 | 2.5.0 |
|---|---|---|
| sound, with and without `config.yaml` | 0 | 0 |
| requirement without a scenario | 1 | 1 |
| no spec delta | 1 | 1 |
| scenario without a body | 0 | 1 |
| requirement under an unknown section | 0 | 1 |
| `config.yaml` is not YAML | 0 | 1 |
| requirement without SHALL | 1 | 0 |
| no delta, `skip_specs: true` | 1 | 0 |

`validate` wrote no file in any of these repositories.

**No change to the gate.** The differences are what OpenSpec counts as an error. The gate
passes that on and has no opinion of its own. Rejected: `--strict`, which would restore
the SHALL error but also fail every requirement over 500 characters, and core has many.

**The new test uses the `openspec` that is installed.** CI has 2.5.0, this machine still
has 1.6.0, so both stay covered until the machine moves. Its two changes are ones on
which both versions agree. Rejected: installing both versions in CI. 1.6.0 goes away
with this series.

**Node stays at `"22"`.** 2.5.0 needs 22.20.0; the runners resolve `"22"` to 22.24.0.
