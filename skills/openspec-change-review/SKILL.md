---
name: openspec-change-review
version: 2.1.0
implements_spec: 1.0.0
description: |
  Step 2b of the workflow. Runs one adversarial reviewer of ANOTHER vendor over
  an OpenSpec change BEFORE any code is written, and writes REVIEWS.md. Invoke
  after `openspec validate --all` is green and before the first code edit.
---

# OpenSpec change review — adversarial, before code

Host-neutral. Nothing here names a host; the one host-specific fact — which
vendor is *yours* — you already know, and rule 2 below is how you use it.

## Why this exists when `validate` already runs

`openspec validate --all` is a schema and structure check. It confirms every
requirement has a scenario. It cannot tell you the delta describes the **wrong
behaviour**, that the problem is imagined, or that the solution is merely
plausible. That is what a reader is for, and this runs *before code exists*,
where a fix is cheapest.

The §18 gate does **not** enforce this. It blocks only on validation being red.
Reviewer count and verdicts produce `NOTE` lines and nothing more. So this step
is a discipline you keep — the machine will let you skip it.

## The rule

1. **One complete review by another vendor.** Ask in this order and stop at the
   first complete review: `codex`, `gemini`, `vibe` (a Mistral model), `opencode`
   (a Qwen model of OpenCode Go). REQUEST-CHANGES is a complete review: act on it,
   do not ask another vendor instead.
2. **Never your own vendor.** A host must not review its own change. That
   exclusion is *this skill's* job: `reviewer-cli.sh` is one file shared by every
   host and ships every arm, including the one you must not call.
3. **Go on to the next only when one is missing, has used up its limit, fails or
   times out.** It does not count; say so in `REVIEWS.md` with the reason. If all
   four drop out, stop and ask the user, and write no `REVIEWS.md`.
4. **Record the resolved model, not just the CLI name.** `opencode` and `vibe`
   serve models of several vendors; the wrapper refuses the wrong ones.

## Procedure

### 1. Resolve the change, and validate it first

```bash
openspec list                       # or: ls -d openspec/changes/*/ | grep -v archive
openspec validate --all
```

Work on exactly one change. Reviewing a change that does not parse spends a paid
reviewer call on a problem `validate` reports for free.

### 2. Build the prompt in a file

It is long; passing it as an argument inline runs into quoting limits.

```bash
CHANGE=openspec/changes/<name>
{
  echo "You are reviewing a proposed software change BEFORE any code is written."
  echo "Be adversarial and specific. Your job is to find what is WRONG."
  echo
  echo "Return, in this order:"
  echo "  1. VERDICT: APPROVE | REQUEST-CHANGES"
  echo "  2. Findings, each as: [SEVERITY HIGH|MEDIUM|LOW] <file/section> — <the problem> — <the fix>"
  echo "  3. Anything the proposal ASSUMES but does not state."
  echo
  echo "Judge: is the problem statement real? Is this solution right, or merely"
  echo "plausible? What breaks that the proposal has not considered? Is the spec"
  echo "delta consistent with the stated intent? Are the tasks sufficient?"
  echo
  echo "=== PROPOSAL ==="; cat "$CHANGE/proposal.md"
  [ -f "$CHANGE/design.md" ] && { echo "=== DESIGN ==="; cat "$CHANGE/design.md"; }
  [ -f "$CHANGE/tasks.md" ]  && { echo "=== TASKS ===";  cat "$CHANGE/tasks.md"; }
  echo "=== SPEC DELTA ==="; find "$CHANGE" -name '*.md' \
      ! -name proposal.md ! -name design.md ! -name tasks.md ! -name REVIEWS.md -exec cat {} +
} > /tmp/change-review-prompt.txt
```

### 3. Run the reviewer through the wrapper

Never call a vendor CLI directly. Start with the first vendor that is not yours:

```bash
REVIEWER_MODEL_FILE=/tmp/review-model.txt \
  ~/.agenticapps/bin/reviewer-cli.sh codex /tmp/change-review-prompt.txt > /tmp/review-codex.txt
```

`run-plan-review.sh <change> --implementing-host <yours>` walks the whole order by
itself.

The wrapper is not ceremony. Some vendor CLIs read stdin and **hang** without
`</dev/null`. The wrapper pins stdin and bounds the call with `timeout`
(`REVIEWER_TIMEOUT`, default 300s) — *provided a bounding binary exists*. With
neither `timeout` nor `gtimeout` on PATH it warns and runs unbounded, which is
stock macOS; `brew install coreutils` before relying on the bound.

Exit codes: **3** unavailable · **4** timed out · **5** unknown vendor · **6**
usage limit reached · anything else is the vendor CLI's own code. Treat *any* non-zero as not counted, and
distinguish 3 from 4 in what you write — "unavailable" sends someone to check
PATH for a CLI that was present and merely slow.

Vendor CLIs print banners and hook logs to stdout, inline with the review.
Sanitising that is **this skill's** job, not the wrapper's.

### 4. Write `REVIEWS.md`

To `$CHANGE/REVIEWS.md`. Writes under `openspec/**` are exempt from the gate, so
this works while the gate is engaged.

```markdown
---
reviewers: [gemini]
models: [<model>]
verdicts: [REQUEST-CHANGES]
reviewed_artifacts_sha: <sha of the concatenated prompt>
---

# Change review — <slug>

## Reviewer: gemini
Model: <model>
VERDICT: REQUEST-CHANGES
[HIGH] spec delta — <problem> — <fix>

## Not counted
- codex — exit 6, usage limit reached.

## Resolution
<For each HIGH and MEDIUM: what you changed, or why you are not changing it.>
```

### 5. Then proceed

A `REQUEST-CHANGES` verdict opens the gate exactly as an approval does —
nothing here blocks. So the resolution section is the whole value: an
unaddressed HIGH finding that you recorded and ignored is a decision; an
unaddressed HIGH finding you never read is an accident.

## What this is NOT

- **Not** the code review. That is step 4 and it reads the diff.
- **Not** a substitute for `validate`, nor satisfied by it.
- **Not** a gate the machine enforces. See above.
- **Not** something to run again after code exists — its value is that it is
  cheap to act on now.
