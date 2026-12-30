# One reviewer of another vendor, with a fixed order of fallbacks

Linear issue: none. Donald's order of 2026-12-30.

## Why

The workflow asks for two reviewers of other vendors at plan review. The vendors' limits
run out for days at a time, so changes wait for a second opinion or go ahead by
exception. Donald decided: plan review and code review need **one** reviewer of another
vendor each. What matters is that there is always a next one to ask.

## What changes

- `run-plan-review.sh` without named reviewers asks Codex, Gemini, Vibe and OpenCode in
  this order and stops at the first complete review. The vendor that wrote the change is
  skipped. A review that requests changes counts and ends the search. Today it asks
  Gemini, Codex and Claude, all of them.
- `reviewer-cli.sh` can run Vibe, on a Mistral model and read-only. Its OpenCode arm
  is read-only too and always runs a Qwen model of OpenCode Go; today it may write and run
  commands, on whatever model OpenCode used last.
- A used-up limit is named as the reason a reviewer dropped out.
- `REVIEWS.md` says which model reviewed and which reviewers were not needed.
- The gate counts a review by Vibe and no longer says that two are preferred. It still
  blocks only on a red `validate`.
- Skills, spec and living documents state the new rule. ADR-0042 records it.

If every reviewer fails, nothing is written, and the session stops and asks.

Not in this change: the hand-made procedure of the plan-review skill
(`workflow-skills-match-tooling`), the `flow-*` scripts, and write protection for the
Codex and Claude arms.
