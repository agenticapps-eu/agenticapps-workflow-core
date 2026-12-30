# Design: workflow-skills-match-tooling

## D1. The skill calls the producer and describes nothing it does

The alternative was to keep the handmade steps and add the trailer to the template. A
trailer typed by hand claims that a reviewer read bytes nobody checked, and the steps
would remain a second copy of the script. The skill keeps what the script cannot do:
validate first, name the implementing host, act on the findings, stop when nobody
answered.

## D2. The resolution stands above the trailer

The gate reads a trailer followed by any other content as `trailer-not-final` and
counts no reviewer. Above the trailer the text belongs, for the gate, to the last
reviewer's section. It must therefore hold no verdict line, no `## Reviewer:` heading and
no unclosed code fence. A later code-review record goes in the same place.

Repairs to the proposal, design or spec deltas change the digest. The gate then notes
that the artifacts changed since the review. That is true and stays: the trailer is
never edited, and the review is not repeated for it.

## D3. No automated test

Both files are instructions to an agent. A test that greps them for their own words
would only repeat them. The one claim about a machine, D2, is checked against the
real gate with this change's own `REVIEWS.md`.
