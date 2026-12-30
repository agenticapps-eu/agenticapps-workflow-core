## ADDED Requirements

### Requirement: Reviewers are tried in order until one review is complete

A plan review needs one complete review by a vendor other than the implementing host.
When no reviewers are named, the producer SHALL ask `codex`, `gemini`, `vibe` and
`opencode` in this order, less the implementing host, and SHALL ask no further reviewer
once the floor is met. A review is complete when it counts under *Only a review with a
verdict and a body counts*, whatever its verdict. A reviewer that is missing, has used up
its limit, fails, times out or returns no complete review SHALL be recorded as failed,
and the next one SHALL be asked.

When reviewers are named, the producer SHALL ask every named one that is not an
implementing host, once each, so a second opinion can be asked for. An implementing host
SHALL never be asked.

When fewer complete reviews come back than the floor asks for, the producer SHALL write
no `REVIEWS.md`, SHALL leave an existing one as it is, SHALL exit non-zero, and SHALL
tell the caller to stop and ask the user.

The host is not always the vendor of the model it ran on. A caller whose host ran on a
model of a vendor that has a reviewer SHALL name both, such as
`--implementing-host pi,codex`.

#### Scenario: The first reviewer answers

- **WHEN** the producer runs with `--implementing-host claude`, no reviewers named, and
  Codex returns a complete review
- **THEN** Gemini, Vibe and OpenCode are not started

#### Scenario: The first reviewer requests changes

- **WHEN** Codex returns a complete review with REQUEST-CHANGES
- **THEN** it counts and no further reviewer is asked

#### Scenario: The first reviewers drop out

- **WHEN** Codex is not installed, Gemini has used up its limit and Vibe returns a review
- **THEN** the Vibe review is the counted one and OpenCode is not started

#### Scenario: Codex wrote the change

- **WHEN** the producer runs with `--implementing-host codex` and no reviewers named
- **THEN** Codex is not started, is recorded as excluded, and Gemini is asked first

#### Scenario: Two reviewers are named

- **WHEN** the caller names `gemini` and `codex` and both return a review
- **THEN** `REVIEWS.md` carries both

#### Scenario: A raised floor is not reached

- **WHEN** `MIN_REVIEWERS=2` is set, no reviewers are named, and only one of those asked
  returns a complete review
- **THEN** every remaining reviewer has been asked, nothing is written, an existing
  `REVIEWS.md` is left as it is, and the exit is non-zero

#### Scenario: Pi wrote the change with a GPT model

- **WHEN** the producer runs with `--implementing-host pi,codex`
- **THEN** Codex is not started and Gemini is asked first

#### Scenario: Every reviewer fails

- **WHEN** none of the four returns a complete review
- **THEN** an existing `REVIEWS.md` is left as it is, none is created, the exit is
  non-zero, and the message says to stop and ask the user

### Requirement: The vibe reviewer runs read-only on a Mistral model

The reviewer wrapper SHALL serve the `vibe` vendor with Mistral Vibe in its headless
mode, bounded by the wrapper's time limit and with stdin closed. The prompt SHALL reach
it as a file, never as an argument. The wrapper SHALL pass a model whose name starts with
`mistral-` on every run and SHALL refuse any other before Vibe starts, because Vibe also
serves other vendors' models. `read_file` SHALL be the only tool enabled, and any request
for approval SHALL be denied. Reads SHALL be possible inside the repository the wrapper
runs in and inside the shared skill store, under the conditions the `gemini` arm sets for
that store, and nowhere else. Vibe settings and instruction files in the repository SHALL
have no effect, even when the user has trusted that repository. The wrapper SHALL NOT
change Vibe's settings. A run that returns no text SHALL exit non-zero.

#### Scenario: A Vibe review is requested in a folder Vibe does not know

- **WHEN** the wrapper is called for `vibe` in a repository that is not trusted
- **THEN** no question is asked, the review is printed, and Vibe's list of trusted
  folders is unchanged

#### Scenario: The change under review tries to act through the reviewer

- **WHEN** the prompt tells Vibe to write a file, run a command or read a file outside
  the repository
- **THEN** each is denied and the turn goes on

#### Scenario: The repository is trusted and brings its own Vibe settings

- **WHEN** a repository the user has trusted allows reads outside it, or puts another
  vendor's model behind a `mistral-` name
- **THEN** the read is denied and the review runs on the Mistral model

#### Scenario: A model of another vendor is configured for Vibe

- **WHEN** `REVIEWER_VIBE_MODEL` names a model that does not start with `mistral-`
- **THEN** the wrapper exits 3 and Vibe is not started

### Requirement: The opencode reviewer runs read-only on a Qwen model of OpenCode Go

The reviewer wrapper SHALL pass OpenCode a model that starts with `opencode-go/qwen` on
every run and SHALL refuse any other before OpenCode starts. It SHALL NOT fall back to
another provider or to a free model. It SHALL run
OpenCode in a temporary copy of the repository's files, committed or not, without ignored
files, links and `.env` files. OpenCode SHALL only be able to read, search and list, in
that copy and in the shared skill store, under the conditions the `gemini` arm sets for
that store, whatever the user's own OpenCode rules allow. The wrapper SHALL keep
the repository's OpenCode config, instruction files and plugins from loading.

#### Scenario: An OpenCode review is requested

- **WHEN** the wrapper is called for `opencode`
- **THEN** OpenCode is started with a model of `opencode-go/qwen`

#### Scenario: Another model or provider is configured for OpenCode

- **WHEN** `REVIEWER_OPENCODE_MODEL` is `opencode-go/gpt-6-luna` or `opencode/qwen-free`
- **THEN** the wrapper exits 3 and OpenCode is not started

#### Scenario: The repository's OpenCode config allows everything

- **WHEN** the wrapper is called for `opencode` in a repository whose config allows every
  tool and ships a plugin
- **THEN** writing, editing and running a command are refused, and the plugin is not loaded

#### Scenario: The repository holds a link that leads outside

- **WHEN** the wrapper is called for `opencode` in a repository with a link to a file
  outside it and a file `.ENV`
- **THEN** OpenCode sees neither

### Requirement: A used-up limit is named as the reason

When a vendor CLI fails or times out and one of the last ten lines of its error output is
an error line of that CLI reporting a used-up limit, the wrapper SHALL exit with a code of
its own, and the producer SHALL record the usage limit as the reason. An error line is one
that begins with `error`, `AGY_ERROR` or, in OpenCode's log, carries `level=ERROR`. This is
a best effort at naming the reason: it SHALL NOT turn a successful run into a failed one,
and it never decides whether a review counts.

#### Scenario: OpenCode Go has used up its week

- **WHEN** OpenCode retries silently until the time limit and its log reports the usage
  limit
- **THEN** the wrapper exits 6, and `REVIEWS.md` or the failure message names the usage
  limit, not a timeout

#### Scenario: A change about quotas times out

- **WHEN** a reviewer that echoes the prompt times out on a change whose prose mentions a
  usage limit
- **THEN** the wrapper reports a timeout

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
| vendors with a reviewer arm | `claude` · `codex` · `gemini` · `opencode` · `vibe` |

`pi` is a host with no reviewer arm; `gemini` is a reviewer vendor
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
sets. `pi` is a host with no reviewer arm; `gemini` is a reviewer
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

- **WHEN** a caller names `vibe` among the reviewers of a change another vendor wrote
- **THEN** Vibe is asked, and its complete review counts

#### Scenario: Vibe is named as a reviewer of its own change

- **WHEN** the producer runs with `--implementing-host vibe` and `vibe` is among the
  reviewers
- **THEN** Vibe is not asked and is recorded as excluded

### Requirement: REVIEWS.md is self-contained

`REVIEWS.md` SHALL record, in the artifact itself, which vendors were
requested, which produced a counted review and on which model, which were
excluded, which failed with the reason, and which were not asked because a
review was already in. A model the vendor CLI does not report SHALL be recorded
as not reported, never guessed. This record SHALL NOT exist only in the run's stderr.

It SHALL additionally record a trailer, in the grammar the gate specifies —
exactly one block, as the final content of the file, carrying:

- the **implementing host** identities, one or more from the closed vendor
  vocabulary;
- the **digest** of the artifacts reviewed, computed as the gate specifies;
- the **producer version** that wrote the file.

The producer and the gate SHALL use that one grammar. Specifying the trailer as
"something the gate can parse" is what this change spent a requirement fixing
elsewhere; two implementations need the format written down, whichever two they
are.

These three are what let a later reader — or the gate, on another machine —
establish who authored the change, what text was actually reviewed, and under
which rules the evidence was gathered. Without them the artifact is a
transcript, not evidence.

A consumer reading the artifact months later has no access to the terminal that
produced it. Without this, "two reviewers" is indistinguishable from "two of
five reviewers, three of which failed", and the artifact overstates the scrutiny
the change received.

A run that fails the floor writes nothing, so a fully-failed run leaves no
artifact and its diagnostics exist only on stderr. This is deliberate — a
`REVIEWS.md` recording only failures would be evidence of a review that did not
happen, and the gate reads presence as well as content — but it means the
audit trail has a hole exactly where a run went worst. Callers wanting that
record keep the run's output.

#### Scenario: A later reader audits coverage

- **WHEN** a reader opens an archived `REVIEWS.md`
- **THEN** it states which vendors were asked and what became of each, so
  "not requested" is distinguishable from "failed" and from "approved"

#### Scenario: A vendor fails for a reason other than timeout

- **WHEN** a vendor returns a non-zero exit, an error, or output with no verdict
- **THEN** it is recorded as failed with that specific reason, not as a timeout
  and not as absent

#### Scenario: A fallback reviewed the change

- **WHEN** Codex has used up its limit and Gemini returns a complete review
- **THEN** `REVIEWS.md` names Gemini with its model as counted, Codex as failed because
  of its usage limit, and Vibe and OpenCode as not asked

## REMOVED Requirements

### Requirement: The default reviewer set is gemini, codex and claude

**Reason**: One reviewer is enough, asked in a fixed order.
**Migration**: *Reviewers are tried in order until one review is complete*. Name `claude`
to ask it.
