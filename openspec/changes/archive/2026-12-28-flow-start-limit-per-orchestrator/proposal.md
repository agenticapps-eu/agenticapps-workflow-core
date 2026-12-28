# flow-start's session limit counts per orchestrator

Linear issue: none. Donald's order of 2026-12-28: three sessions per
orchestrator, not three in all of Orca.

## Why

`flow-start --new-session` refuses a start once three flow sessions run on the
machine. Two orchestrators working on two repositories take each other's places:
the second one cannot start anything while the first one is busy.

## What changes

- Called by an orchestrator (an agent in Orca the new session reports to),
  `flow-start --new-session` counts only the sessions that report to it, in all
  repositories, running or just starting.
- Called by anyone else, it counts only the sessions that report to nobody.
  They have a limit of their own.
- `flow-panes` names the orchestrator of each session in a fourth column.
- The refusal says which sessions it counted.

The default stays 3 and `FLOW_MAX_SESSIONS` still sets it, for both limits. Every
other refusal is unchanged. There is no limit on the machine as a whole any more:
two busy orchestrators may run six sessions.
