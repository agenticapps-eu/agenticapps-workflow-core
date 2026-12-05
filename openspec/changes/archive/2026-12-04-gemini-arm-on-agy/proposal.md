# Run the gemini reviewer on the Antigravity CLI

Linear issue: none.

Since 2026-06-18 the Gemini CLI refuses personal Google accounts (free, AI Pro,
Ultra): `This client is no longer supported for Gemini Code Assist for
individuals`. The `gemini` arm of `reviewer-cli.sh` calls that CLI, so on a
machine signed in with a personal account the vendor cannot review. Google's
replacement is the Antigravity CLI, `agy`.

`agy` is not a drop-in. Measured on 2026-11-29 with agy 1.5.20:

- In text mode it ignores stdin. `agy -p "<hint>" < prompt` answers the hint
  alone and exits 0.
- It auto-approves tool calls by default.
- A tool call that headless mode cannot approve ends the turn with an empty
  response and exit 0.
- It serves Claude and GPT-OSS models next to Gemini ones.

## What changes

- `reviewer-cli.sh` 1.2.0 → 1.3.0. The `gemini` arm runs `agy`: prompt on stdin
  as one stream-json user message, review read from the final result event.
  It always passes a `gemini-*` model (`REVIEWER_GEMINI_MODEL`, default
  `gemini-4-neon-high`) and refuses any other name. It runs in plan mode, reads
  only inside the repository it runs in, and every other tool kind is denied by
  rule. No review text is exit 1.
  The arm needs `jq`.
- `run-plan-review.sh` 1.3.1 → 1.3.2. The installed-check for the `gemini`
  vendor looks for `agy`. The default reviewer set becomes `gemini`, `codex`,
  `claude` minus the implementing host. `opencode` leaves the default at the
  operator's word (2026-11-29); its arm stays and it runs when named.
- `tools/reviewer-cli-conformance.sh` gets section F, 7 rows.
  `tools/run-plan-review-conformance.sh` stubs `agy` where it stubbed `gemini`
  and gets two rows for the default set.

## Not in scope

The vendor name. It stays `gemini` in the wrapper, the producer, the gate and
every `REVIEWS.md`. Making the vendor list configuration is a separate change.
