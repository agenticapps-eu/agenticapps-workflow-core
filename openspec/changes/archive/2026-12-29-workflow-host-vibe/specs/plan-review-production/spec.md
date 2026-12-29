## MODIFIED Requirements

### Requirement: The implementing host is declared, never defaulted

The producer SHALL require the implementing host's identity as an explicit
input, supplied as `--implementing-host <vendor>[,<vendor>...]`. It SHALL NOT
supply a default. When the identity is absent or outside the vocabulary, the
producer SHALL exit with a usage error and write nothing. An implementation MAY
additionally honour an environment variable, but SHALL NOT give it a default
value.

**The vocabulary is `claude` | `codex` | `gemini` | `opencode` | `pi` | `vibe` — the
UNION of hosts and reviewer vendors, which are not the same set.**

| set | members |
|---|---|
| hosts that author changes | `claude` · `codex` · `opencode` · `pi` · `vibe` |
| vendors with a reviewer arm | `claude` · `codex` · `gemini` · `opencode` |

`pi` and `vibe` are hosts with no reviewer arm; `gemini` is a reviewer vendor
that is not a host. A previous revision of this requirement named the reviewer set alone,
which would have **locked `pi` out of the workflow entirely**: the producer
refuses the identity, and a hand-written trailer reads as malformed, so the
gate counts zero reviewers on every pi-authored change, permanently. One of the
four hosts, blocked outright, by a vocabulary that looked obviously right.

Naming a host that has no reviewer arm excludes nothing — there is no `pi`
review to discount — which is correct and costs nothing. Six review rounds
across three vendors did not catch this; the conformance harness did, on the
first run that seeded `implementing-host: pi`.

The implementing host's own vendor SHALL NOT count toward the floor, and a
vendor named more than once SHALL count once. At a floor of one, this is what
distinguishes an independent opinion from the implementer marking their own
work.

The producer SHALL record the identity in `REVIEWS.md`, because the party that
later evaluates the evidence is frequently not the party that produced it. CI, a
pre-commit hook, or another agent reads the artifact without any knowledge of
the host that wrote it.

A default is not a lesser version of this rule; it is the defect. The producer
today defaults to `claude` (`AGENT_SELF:-claude`), which is wrong on every
host but one, and the gate defaults to empty, which applies no self-exclusion
at all.

**Two sources, one precedence, no default.** The identity MAY be supplied by the
`--implementing-host` flag or by the `AGENT_SELF` environment variable. **The
flag wins whenever it is present**; `AGENT_SELF` is consulted only in its
absence; and if neither supplies a value the producer exits with a usage error.
There is no third case and no fallback host.

Precedence is stated because "two sources" is how the original defect was built,
and an undefined precedence would rebuild it. What made `AGENT_SELF:-claude`
dangerous was not that an environment variable existed, but that it silently
supplied a *wrong answer* when nothing was set. An environment variable that can
only be overridden, never invented, does not have that property. It is retained
for callers that already export it; the flag is the interface.

#### Scenario: Both sources supply an identity

- **WHEN** `--implementing-host` and `AGENT_SELF` are both set, to different
  values
- **THEN** the flag's value is used, and the environment value is ignored
  without error

#### Scenario: The identity is not supplied

- **WHEN** the producer is invoked with neither `--implementing-host` nor
  `AGENT_SELF`
- **THEN** it exits with a usage error and writes no `REVIEWS.md`, rather than
  assuming the host it was first written on

#### Scenario: The identity is outside the vocabulary

- **WHEN** the producer is given an identity that is not one of the six accepted
  **identities** — `claude`, `codex`, `gemini`, `opencode`, `pi`, `vibe`
- **THEN** it exits with a usage error and writes nothing

The set is the union of hosts and reviewer vendors, and the two are different
sets. `pi` and `vibe` are hosts with no reviewer arm; `gemini` is a reviewer
vendor with no host. An
earlier revision of this scenario said "the four known vendors", which would
have made every pi-authored change permanently unreviewable — the producer
would refuse the only correct identity for it. That is the same defect the
round-6 review caught in the implementation, reintroduced in the prose
describing it, and it is the concrete cost of keeping this vocabulary in three
places rather than one. The implementation is correct; this text was not.

#### Scenario: The implementing host is among the requested reviewers

- **WHEN** the declared implementing host's vendor is among those requested and
  returns a review
- **THEN** that section does not count toward the floor, and is recorded as
  excluded rather than failed

#### Scenario: The same vendor is requested twice

- **WHEN** a caller names the same vendor more than once
- **THEN** it contributes at most one toward the floor

#### Scenario: The evidence is read on another host

- **WHEN** a `REVIEWS.md` produced on one host is evaluated on another
- **THEN** the implementing host is recoverable from the artifact, so
  self-exclusion applies to the host that authored the change

#### Scenario: The change was authored across a handoff

- **WHEN** more than one agent authored the change
- **THEN** the producer accepts and records every implementing host, and each is
  excluded from the floor

#### Scenario: A change was made with Vibe

- **WHEN** the producer runs with `--implementing-host vibe` and a reviewer
  returns a review
- **THEN** it records `implementing-host: vibe`, and the gate counts that review

#### Scenario: Vibe is named as a reviewer

- **WHEN** a caller names `vibe` among the reviewers
- **THEN** it adds no counted review, because there is no Vibe reviewer arm
