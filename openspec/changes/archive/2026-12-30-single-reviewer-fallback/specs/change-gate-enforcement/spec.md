## ADDED Requirements

### Requirement: One counted reviewer is enough

The gate SHALL by default report no shortfall when one reviewer counts. A repository MAY
raise `PREFERRED_REVIEWERS` to have a smaller number reported; no value of it blocks.

#### Scenario: One reviewer counts

- **WHEN** `validate` is green and one counted reviewer approved the current text
- **THEN** the gate allows the edit and prints no note about the number of reviewers

#### Scenario: A repository prefers two

- **WHEN** `PREFERRED_REVIEWERS=2` is set and one reviewer counts
- **THEN** the gate allows the edit and reports that two are preferred

## MODIFIED Requirements

### Requirement: Reviewers counted toward the floor are independent

The gate SHALL exclude the **implementing host's** own vendor from the count,
and SHALL count a repeated vendor once.

The implementing host is the host that authored the change under review. It is
**not** the host running the gate: CI, a pre-commit hook, or a different agent
routinely evaluates evidence some other host produced. An identity read from the
evaluating process's environment therefore describes the wrong party.

The gate SHALL read the implementing host's identity from `REVIEWS.md` itself,
recorded there by the producer at the time the reviews were obtained. Each
identity SHALL be one of `claude`, `codex`, `gemini`, `opencode`, `pi`,
`vibe` — the union of hosts and reviewer vendors. `pi` is a host with
no reviewer arm and MUST be accepted, or every change made with it reads as
malformed and counts zero reviewers forever.

**The reviewer heading name SHALL be constrained to the vendors that can
actually produce a review** — `claude`, `codex`, `gemini`, `opencode`, `vibe`. This is
the narrower set: a `## Reviewer: pi` section cannot exist, because there is no
pi reviewer arm to write one. A
`## Reviewer:` heading naming anything else — `codex-2`, `gpt`, `anonymous` —
SHALL NOT count, and SHALL be reported as an unrecognised reviewer rather than
ignored. Without this the exclusion rule is defeated by spelling: the
implementing host is excluded by name, so a section headed `codex-2` on a
`codex`-authored change counts as an independent reviewer while being the
implementing host's own output. The heading name and the identity value are
compared **case-sensitively after trimming surrounding whitespace**, both being
lowercase vocabulary members.

This also bounds what the producer may write. The producer names sections from
its own vendor list, which is the same vocabulary, so no legitimate section is
lost; a name outside it means the file was edited by something other than the
producer, which is exactly the case that should not silently count.

**More than one host may be named**, and every named host SHALL be excluded. A
change may be authored across a handoff or by several agents, and a single
identity would then mark a genuine co-author as independent. Naming all of them
costs nothing and removes that case.

It does not remove the general one. The identity describes **agent** authorship
only: a human editing the change directly is invisible to it, and the value is
self-reported by whoever ran the producer. This narrows accidental self-review,
which is the observed failure. It is not an authorship record and SHALL NOT be
presented as one.

**Independence here means a different CLI, not a different model.** The
vocabulary names vendor CLIs, and a CLI is not a model: `opencode` can be
configured to route to the same provider and model as the implementing host, in
which case two counted "independent" reviewers are one model answering twice.
The capability SHALL make that claim in its weaker, true form. Recording
provider and model identity would strengthen it and is not attempted here — the
CLIs do not report it uniformly — so the limitation is documented rather than
closed.

When a vendor is named as an implementing host **and** returns a review, that
section SHALL be reported as excluded rather than silently dropped, so the
exclusion is visible in the artifact that claims independence.

When `REVIEWS.md` records no identity, or records one outside the vocabulary,
the gate SHALL count no reviewers — failing closed. Guessing would silently
admit a self-review as the sole independent opinion, and there is no default
that is correct on more than one host.

The gate SHALL NOT take this identity from an environment variable. Two sources
for one fact is how the producer and the gate came to hold different answers:
the producer defaults it to `claude`, correct on one host of four, while the
gate defaults it to empty, applying no self-exclusion at all.

This binds accidental self-review, which is the observed failure. It does not
resist a deliberate one: the identity is self-reported by the producer and a
hand-written `REVIEWS.md` may name any host.

#### Scenario: The implementing host's own review is present

- **WHEN** `REVIEWS.md` records an implementing host and contains a section from
  that same vendor
- **THEN** that section does not count toward the floor

#### Scenario: The gate runs on a different host than produced the reviews

- **WHEN** CI evaluates a `REVIEWS.md` produced on a developer's host
- **THEN** self-exclusion applies to the host recorded in the artifact, not to
  whatever is running the gate

#### Scenario: The recorded identity is absent or unrecognised

- **WHEN** `REVIEWS.md` carries no implementing-host identity, or one outside
  the closed vocabulary
- **THEN** the gate counts no reviewers, rather than assuming a default, and
  reports the identity as absent or unrecognised. Failing closed here is failing
  closed on the COUNT — it does not block, because no review state does

#### Scenario: Several hosts are named

- **WHEN** `REVIEWS.md` names two implementing hosts
- **THEN** neither vendor's sections count toward the floor

#### Scenario: A vendor appears twice

- **WHEN** the same vendor has two sections
- **THEN** it contributes at most one to the count

#### Scenario: A vendor's two sections carry conflicting verdicts

- **WHEN** one vendor has two well-formed sections, one APPROVE and one
  REQUEST-CHANGES
- **THEN** it contributes one to the count and the gate reports
  REQUEST-CHANGES, because at a floor of one the report is the only signal and
  discarding the objection would be the unsafe resolution

#### Scenario: Vibe is the implementing host

- **WHEN** the trailer of `REVIEWS.md` names `implementing-host: vibe`
- **THEN** the gate counts the reviewers as for any other host
- **AND** a section headed `## Reviewer: vibe` does not count

#### Scenario: Vibe reviewed the change

- **WHEN** `REVIEWS.md` names `claude` as the implementing host and carries a section
  from `vibe` with a verdict and a body
- **THEN** the gate counts one reviewer
