# Limit how often a session runs tests

Linear issue: none. Donald's order of 2026-12-30.

## Why

The workflow asks for tests at RED, at GREEN and at verification, and says
nothing about how much to run or how often. Sessions fill that gap by running the
full suite after every step and by repeating runs that already passed. That costs
time and shows nothing new.

## What changes

- `agentic-apps-workflow` 4.4.0 -> 4.5.0 gains a short *Test runs* section:
  - during RED and GREEN, only the tests for what changed;
  - the full suite once, at the end;
  - no repeat of a passing run unless something it depends on has changed;
  - benchmarks only for performance work;
  - no upper limit for migrations, security changes and hard-to-reproduce bugs.

## Not in scope

- Gates, reviews, CI and TDD. RED and GREEN stay two observed runs.
- The canonical block of spec section 11, which the skill carries verbatim.
- Whether the rule saves time in this workflow. Nobody has measured that.
