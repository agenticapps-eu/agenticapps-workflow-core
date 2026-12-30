# ADR-0042: One reviewer of another vendor, with a fixed order of fallbacks

**Status:** Accepted
**Date:** 2026-12-30
**Linear:** -
**Change:** `single-reviewer-fallback`
**Supersedes:** the recommendation of two reviewers (spec 1.1.0 §18, kept by ADR-0027),
and the 200 000-byte rule of ADR-0033. That reviews are reported and never enforced stays.

## Context

The spec asked for one reviewer and recommended two, and the skill demanded two. Every
vendor has a usage limit that can be used up for days. On 2026-12-30 Gemini and OpenCode
Go were both out until January, so a change waited for a second reviewer that did not
exist. A second opinion does find more: in July 2026 the decisive finding was unique to
one vendor each time.

## Decision

Plan review and code review each need one complete review by a vendor other than the one
that wrote the change. The order is Codex, Gemini, Vibe on a Mistral model, OpenCode Go
on a Qwen model. The next is asked only when one is missing, out of its limit, failing or
timed out. A review that requests changes counts. If all fail, the session stops and asks.
Vibe and OpenCode serve models of several vendors, so the wrapper refuses all others.
Both run read-only, and the settings of the repository under review do not reach them.

## Rejected alternatives

- **Keep two as the target.** It finds more, but it was often not available, and then
  every change needed an exception from the user.
- **Two when available, one otherwise.** Costs a second run on every change and makes the
  bar depend on the day.
- **Claude in the order.** Most changes are written with it. It can be named.
- **Any model of OpenCode Go.** It also sells Claude, GPT and Gemini, so the reviewer
  could be the author's vendor.

## Consequences

- A finding only the second vendor would have made is missed. A caller who wants two
  names two.
- When OpenCode is out of its limit it costs its whole time limit, because it retries
  silently.
- A new model family of either vendor needs a change to the wrapper.
