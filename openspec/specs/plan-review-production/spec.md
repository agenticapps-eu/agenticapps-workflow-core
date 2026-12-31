# plan-review-production Specification

## Purpose
Governs the plan-review producer: where its implementation is tracked, how it
is versioned and downgraded, how the implementing host identity is declared,
which vendor responses count as reviews, and how the `REVIEWS.md` it writes
stays self-contained and safe to read as untrusted input.
## Requirements
### Requirement: The producer's implementation is tracked in core

The plan-review producer SHALL have a tracked implementation under
`reference-implementations/`, alongside the other shared-bin artifacts. The
copy installed at `~/.agenticapps/bin/` SHALL be derivable from it.

An artifact that exists only in an install directory has no source of truth: it
cannot be reviewed, diffed, or recovered.

#### Scenario: The producer is inspected for provenance

- **WHEN** a maintainer asks where the plan-review producer comes from
- **THEN** a tracked file under `reference-implementations/run-plan-review/`
  answers it, and its content matches what is installed

#### Scenario: The install directory is lost

- **WHEN** `~/.agenticapps/bin/` is deleted or the machine is replaced
- **THEN** the producer is recoverable from the repository and republishable
  without reconstruction

### Requirement: The producer carries a version marker

The producer SHALL declare a version marker that installers read before
overwriting a shared copy. An installer SHALL refuse to overwrite a higher
version, treating an unmarked file as `0.0.0`.

#### Scenario: An older host installer runs

- **WHEN** a host installer carrying an older producer runs against a shared
  copy at a higher version
- **THEN** the shared copy is left untouched

### Requirement: The reviewer floor matches the spec

The producer SHALL default its required-reviewer floor to the floor §18
specifies — one independent reviewer as of spec 1.1.0. An explicit caller-set
value SHALL be honoured only when it is an integer of 1 or greater.

The producer MUST NOT enforce a floor stricter than the spec's by default. A
stricter default converts a partial result into no result, which is the outcome
§18 changed the floor to avoid. It MUST NOT accept a floor below the spec's,
which would let a caller publish evidence of a review that did not happen.

#### Scenario: One reviewer succeeds, others time out

- **WHEN** a review run requests three vendors and exactly one returns a
  complete review
- **THEN** the producer writes `REVIEWS.md` containing that review and exits
  successfully, because one reviewer meets the floor

#### Scenario: No reviewer returns

- **WHEN** a review run requests reviewers and none returns a complete review
- **THEN** the producer does not write `REVIEWS.md` and exits non-zero, because
  zero reviewers does not meet the floor

#### Scenario: A caller demands a stricter bar

- **WHEN** a caller sets the floor explicitly above the spec default
- **THEN** the producer enforces the caller's value

#### Scenario: A caller sets the floor below the spec's

- **WHEN** a caller sets the floor to `0`, a negative value, or a non-integer
- **THEN** the producer exits with a usage error and writes nothing, rather
  than publishing a `REVIEWS.md` whose floor was never evaluated

### Requirement: Only a review with a verdict and a body counts

A reviewer section SHALL count toward the floor only if it carries a verdict and
at least one line of substance beyond that verdict. Output that is non-empty and
exited zero is not by itself a review.

The verdict grammar, the closed vocabulary, the section boundaries and the
conflict rule are those the gate enforces — the producer and the gate SHALL
apply the same predicate, so that a section the producer counts is a section the
gate counts. A producer that counted more loosely would publish evidence its own
verifier rejects.

A vendor that produced output without a verdict, or with a verdict and no body,
SHALL be recorded as failed with that specific reason.

Both halves were violated in observation on 2026-07-29. Reviewing this very
change, opencode emitted a preamble stating it would fact-check, produced no
verdict, and counted as one of three reviewers. Reviewing `shim-project-hooks`
at 07:52:54Z, gemini returned a bare `VERDICT: APPROVE` with no body, and that
counted too. With the floor at one, either alone opens the gate.

#### Scenario: A vendor returns prose with no verdict

- **WHEN** a vendor exits zero having written commentary that contains no
  parseable verdict
- **THEN** that section does not count toward the floor, and the vendor is
  reported as failed with the reason "no verdict"

#### Scenario: A vendor returns a verdict with no body

- **WHEN** a vendor exits zero having written only a verdict line
- **THEN** that section does not count toward the floor, and the vendor is
  reported as failed with the reason "no substance"

#### Scenario: A vendor returns a verdict requesting changes

- **WHEN** a vendor returns a parseable verdict of REQUEST-CHANGES
- **THEN** it counts toward the floor, because an objection is a review; the
  gate reports the objection separately rather than discounting the reviewer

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

### Requirement: Downgrading a shared artifact is explicit, scoped and logged

The shared installer refuses to overwrite a copy whose version marker is higher
than the one being installed. That arbiter is what stops an older host installer
clobbering a newer artifact, and it also blocks every deliberate rollback.

A downgrade path SHALL therefore exist, and SHALL be:

- **opt-in per invocation** — never a configuration default, never inferred;
- **scoped to one named artifact** — not a mode that disables arbitration for a
  whole install run;
- **logged with the versions replaced and the reason given**, in a record that
  outlives the terminal.

**Interface.** A single flag taking the artifact's basename and requiring a
reason: `--allow-downgrade <artifact> --reason <text>`. Both are mandatory
together; the flag without a reason is a usage error, not a prompt. It
authorises exactly the one named artifact for exactly that invocation. Repeating
the flag authorises several, each named. There is no wildcard, no
`--allow-all-downgrades`, and no environment variable — an env var would make
the weakening inheritable by any child process, which is the property this
requirement exists to deny.

**Allowlist.** Only artifacts the installer already publishes may be named. An
unknown name is a usage error rather than a silent no-op, so a typo cannot read
as a successful authorisation.

**Authorisation.** The flag is the authorisation. Anyone who can run the
installer can already write the shared directory directly, so requiring more
here would be theatre — what the flag buys is that a downgrade is *deliberate
and recorded*, not that it is *privileged*. Stated plainly so the control is
not mistaken for an access boundary.

**Log location and format.** Appended to `~/.agenticapps/install.log`, one
record per downgrade, tab-separated: UTC ISO-8601 timestamp, `downgrade`,
artifact basename, from-version, to-version, invoking user, reason.

**The log write SHALL precede and gate the replacement.** If the record cannot
be appended, the downgrade SHALL NOT proceed and the installer SHALL exit
non-zero. Writing the artifact first and the log second loses the audit record
in exactly the case it exists for — a full disk, a read-only home, a
permissions error — and leaves a silently downgraded shared binary behind. A
reviewer raised this in round 7; ordering is cheaper than any transactional
scheme and gives the same guarantee, since a logged downgrade that then fails
to install is a harmless over-record rather than a missing one. The log is
append-only by convention, not by permission — a reader SHALL treat it as an
operator's record, not as evidence against an adversary who can also write it.

**Reason grammar, and log injection.** The reason is free text constrained so it
cannot forge a second record: it SHALL be a single line — any control character,
including tab, newline and carriage return, is rejected rather than escaped —
non-empty after trimming, and at most 200 characters. Rejecting is deliberate:
escaping would require every reader to un-escape identically, which is the
under-specification this change exists to remove.

This is specified in the capability rather than left to a migration task,
because it weakens the only protection the shared directory has against being
silently reverted. A reviewer objected that a security-relevant installer change
appearing only in a task list is not specified at all, and that is right.

The log is the audit trail. Routing it to a monitoring system was proposed and
is out of scope — this fleet has no such system, and naming one this change does
not build would be a requirement nobody can satisfy.

#### Scenario: A rollback is performed

- **WHEN** an operator republishes a lower version of a shared artifact
- **THEN** the downgrade is refused unless explicitly requested for that
  artifact, and the replacement is recorded with both versions

#### Scenario: An older host installer runs normally

- **WHEN** a host installer carrying an older artifact runs without the
  downgrade request
- **THEN** the arbiter refuses, exactly as before

#### Scenario: The downgrade flag names one artifact and a second is older

- **WHEN** an install run authorises a downgrade for one artifact and another
  artifact in the same run is also older than what is installed
- **THEN** only the named artifact is downgraded; the arbiter refuses the other

#### Scenario: A reason carries a newline

- **WHEN** the reason text contains a newline, tab or other control character
- **THEN** the invocation is rejected as a usage error, so a crafted reason
  cannot append a second record to the log

#### Scenario: The flag is given without a reason

- **WHEN** `--allow-downgrade` is passed with no `--reason`
- **THEN** it is a usage error and nothing is installed

### Requirement: Requiring the identity is a breaking interface change

Removing the identity default changes the producer's calling convention: an
invocation that succeeded before now exits with a usage error. Every existing
caller SHALL be inventoried and migrated in the same change that removes the
default.

The gate is unaffected — it reads the identity from the artifact, not from its
own environment, so no CI or pre-commit caller changes. That narrower claim is
the one this capability makes; an earlier revision stated it as "no flag day"
without qualification, which was wrong about the producer.

#### Scenario: An existing caller invokes the producer

- **WHEN** a script, skill or hook that invoked the producer before the change
  invokes it after
- **THEN** it has been updated to pass an implementing-host identity, because
  the inventory found it

#### Scenario: A caller is missed

- **WHEN** an un-migrated caller invokes the producer
- **THEN** it fails with a usage error naming the missing input, rather than
  producing evidence attributed to a guessed host

### Requirement: A partial result is reported, not discarded

When at least the floor is met but fewer reviewers succeeded than were
requested, the producer SHALL write the reviews it obtained rather than
discarding them.

Silently discarding a completed review wastes the reviewer's work and hides
which opinions are missing.

#### Scenario: Two of three vendors fail

- **WHEN** three vendors are requested, one returns a review, and two time out
- **THEN** `REVIEWS.md` contains the one review and the run exits successfully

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

### Requirement: The egress boundary is declared as it actually is

The producer hands change content — proposal, design note and spec deltas — to
external vendor CLIs, which forward it beyond this machine. The capability SHALL
declare what is handed over and to which vendors.

It SHALL NOT describe the prompt as the boundary. The vendors are **agentic CLIs** that
run with the operator's credentials and read what they judge relevant. Every arm of the
reviewer wrapper is held to reading, so a reviewer can neither change files nor act for
the user, but what it reads leaves this machine: the repository, the skill store and, for
Codex, files outside the home directory. Keeping secrets out of the proposal therefore
does not keep them off the wire.

The protection rests on options of each vendor's CLI. The capability SHALL say so, and
SHALL name what an arm leaves open.

Invoking the producer constitutes the operator's consent **to running the named
vendors**. It SHALL NOT be described as consent to a particular set of files,
because the producer does not control what the vendor reads.

The producer SHALL NOT pass change content as a process argument, on any vendor
arm, because the process table is readable by other local processes. The
delivery mechanism — a file path or standard input — is the implementation's
choice per arm; the requirement is the property, not the mechanism, because at
least one vendor arm cannot use stdin without hanging.

**No secret or PII screening is performed.** The capability SHALL say so
explicitly and SHALL recommend that the operator check change content for
secrets before invoking. Screening is deferred to the named follow-up change
`screen-review-egress`. Declaring the boundary is what makes that deferral
visible rather than silent.

Because invocation alone is the consent act, the producer SHALL print a notice
on stderr at invocation naming the vendors it is about to run, stating that
they may read more than the change and send it to their vendor, and that no screening is
performed. Documentation the operator read once is a weak
consent record for an action that ships change content off the machine; a notice
at the moment of egress is not.

#### Scenario: An operator asks what leaves the machine

- **WHEN** an operator reads the capability documentation
- **THEN** it names the artifacts handed over and the vendors they reach, and
  states that the vendors may read beyond them

#### Scenario: An operator asks what a reviewer can do here

- **WHEN** an operator reads the capability documentation
- **THEN** it states that every arm only reads, and names what each arm can still reach

#### Scenario: An operator asks whether secrets are screened

- **WHEN** an operator reads the capability documentation
- **THEN** it states that no screening is performed and recommends checking
  before invoking

#### Scenario: Change content is passed to a vendor CLI

- **WHEN** the producer invokes any vendor CLI with the review prompt
- **THEN** the prompt does not appear in that process's argument list

### Requirement: Reviewer output is untrusted input

Reviewer output SHALL be treated as untrusted third-party input. It is written
verbatim into `REVIEWS.md`, which agents subsequently read as context, so it is
a path by which text from outside this machine reaches an agent's instructions.

**Failure reasons SHALL come from a closed, producer-generated vocabulary and
SHALL be single-line.** Raw vendor stderr SHALL NOT be persisted into
`REVIEWS.md`. A third-party CLI's error text may quote a credential it just
read, or carry Markdown structure that changes how the artifact parses — and
`REVIEWS.md` is committed. The reference producer already discards vendor
stderr and records only strings it generated itself (`timed out at Ns`,
`no verdict`, `no substance`, `unknown vendor`); this makes that a requirement
rather than an implementation habit.

The producer SHALL continue to reject a response containing a `## Reviewer:`
heading, which would forge additional reviewer sections, and SHALL continue to
strip vendor banner and hook-log noise from the response's edges without
altering its interior.

**The producer SHALL apply the same guard to the trailer's opening delimiter**,
because a vendor emitting one yields a file with two trailers, which the gate
counts as zero reviewers. That fails closed rather than opening a bypass, but it
is an availability hole any single vendor can trigger.

**The trailer's opening delimiter** means, exactly: optional leading
whitespace, then `<!--`, then optional whitespace, then the literal
`openspec-review-trailer`. Not bare `<!--` — under that reading any vendor
emitting any HTML comment at line start would be rejected in full. The three
readings a reviewer identified (full first line, this prefix, bare `<!--`) are
all defensible, so one is chosen and written down.

**Both guards SHALL match only at the start of a line, ignoring leading
whitespace, AND only outside fenced code blocks.** A mention inside a sentence
SHALL NOT reject the response, and neither SHALL a quotation inside a fence.

Line-anchoring alone is insufficient, and the first implementation proved it.
The natural way to quote a multi-line grammar is a fenced block — it is how
this change's own documents present the trailer — and inside a fence the
delimiter necessarily begins a line. A line-anchored, fence-blind guard
therefore rejects in full precisely the reviews that engage most closely with
the mechanism. The verdict grammar already skips fenced blocks for exactly
this reason; the guards adopt the same rule, so there is one notion of
"quoted, not emitted" rather than two. This is not a refinement — it is what
makes reviewing *this change* possible at all: the spec delta states the trailer
grammar literally, so a reviewer discussing it necessarily quotes the delimiter.
A substring guard would reject exactly the reviews that engaged most closely
with the mechanism.

That is not hypothetical. In round 6 of this change's own review, one vendor's
response quoted `openspec-review-trailer` while discussing this requirement, and
another quoted `## Reviewer: codex-2` inline while arguing about heading
grammar. The second was correctly kept by the line-anchored guard already
shipped; the first would have been destroyed by a substring trailer guard. The
mechanism has to survive being talked about.

A vendor that emits either delimiter at the start of a line is still rejected in
full: at that point it is not answering in the requested format.

**Neither of those is an injection control, and the capability SHALL say so.**
The heading guard defends the reviewer *count*; it does nothing about
instruction-shaped prose in a review body, and reviewer text is written to
`REVIEWS.md` unaltered by design — a review that could be rewritten would not be
a review. Nor does anything screen a response for secrets or PII the agentic
CLI may have read from the filesystem and quoted back.

The mitigation available here is declaration, not sanitisation: the content is
marked as third-party, its provenance is recorded, and screening is deferred to
`screen-review-egress`, which covers the return path as well as the outbound
one. Claiming more would misdescribe a guard that counts headings as a guard
that reads meaning.

**`REVIEWS.md` SHALL carry a standing notice, in the file itself, that reviewer
sections are third-party input and are to be read as claims rather than as
instructions.** The notice is placed by the producer so it is present wherever
the file is read — an agent loading it as context gets the warning in the same
buffer as the content, which a note in a specification the agent never opens
would not achieve.

**This pipeline does NOT satisfy §14, and SHALL record that rather than imply
otherwise.** An earlier revision called the notice "the local application of
§14"; it is not. §14 mandates trust classification, runtime separation, output
validation, least-privilege tool dispatch and regression controls, and this
pipeline implements none of them: it invokes agentic CLIs with the operator's
full credentials and writes their output verbatim into a file other agents
read. The notice is a label on untrusted content, which is worth having and is
not a control. The gap is declared here and owned by `screen-review-egress`.

The honest limit SHALL be stated with it: a notice is a mitigation an
instruction-following model may itself be talked out of, and it is weaker than
not placing untrusted text in context at all. Sandboxing the consumer was
proposed by a reviewer and is not adopted here — the consumer is the operator's
own agent session, which this change does not control, and a requirement that
`REVIEWS.md` be read only under isolation would be a rule with no enforcement
point and no conformance test. What is enforceable is that the warning travels
with the text, and that is what is required.

The change's own reviewer-reliability record is the argument for reading these
sections sceptically regardless of injection: across six rounds roughly one
reviewer claim in four has been factually wrong, including claims about this
repository's own files. Verification before action is the operating posture,
and the notice states it.

This requirement is stated in the capability rather than only in prose because
the property has to survive future edits to the producer. The previous revision
recorded it in the proposal and the task list, where nothing enforces it.

#### Scenario: A vendor response contains a reviewer heading

- **WHEN** a vendor's output contains a line matching `## Reviewer:`
- **THEN** the response is rejected in full and the vendor is recorded as
  failed, rather than being rewritten and recorded

#### Scenario: A vendor response opens a trailer block

- **WHEN** a vendor's output carries the trailer's opening delimiter at the
  start of a line
- **THEN** the response is rejected in full, rather than producing a file with
  two trailers that counts zero reviewers

#### Scenario: A reviewer quotes the grammar in a fenced block

- **WHEN** a vendor's output contains the trailer delimiter or a reviewer
  heading at the start of a line **inside a fenced code block**
- **THEN** the response is kept, because a fence marks quotation rather than
  emission — this is the ordinary way to quote a multi-line grammar

#### Scenario: A reviewer discusses the trailer grammar

- **WHEN** a vendor's output mentions the trailer delimiter or a reviewer
  heading inside a sentence, rather than at the start of a line
- **THEN** the response is kept, because a review of this mechanism must be able
  to quote it

#### Scenario: An agent loads REVIEWS.md into context

- **WHEN** `REVIEWS.md` is written
- **THEN** it carries a notice that reviewer sections are third-party input to
  be read as claims and not as instructions, so the warning reaches any agent
  that reads the file

#### Scenario: An agent reads REVIEWS.md as context

- **WHEN** an agent consumes `REVIEWS.md` while working on the change
- **THEN** the capability documents that its contents originate outside this
  machine and are not authored by the operator

### Requirement: The gemini reviewer runs on the Antigravity CLI

The reviewer wrapper SHALL serve the `gemini` vendor with the Antigravity CLI
(`agy`) and SHALL NOT call the retired Gemini CLI. The vendor name SHALL remain
`gemini`. The wrapper SHALL pass a model whose name starts with `gemini-` on
every run and SHALL refuse any other model before the CLI is started, because
the CLI also serves models from vendors that author changes. The run SHALL be
read-only: plan mode, with shell commands and file writes denied. Reads
SHALL be allowed inside the repository the wrapper runs in and inside the
shared skill store (`~/.agents/skills`, resolved to its real path, when it
exists), and nowhere else: the review prompt asks for a rule set installed
there, and a read the CLI cannot allow ends the turn without review text. The prompt
SHALL reach the CLI on stdin and SHALL NOT appear in its arguments. A run that
returns no review text SHALL exit non-zero.

The producer SHALL treat the `gemini` vendor as installed when `agy` is on PATH.

#### Scenario: A gemini review is requested

- **WHEN** the wrapper is called for the `gemini` vendor with a prompt file
- **THEN** it runs `agy` in plan mode with a `gemini-*` model, reads allowed only inside the repository it runs in and the skill store, and deny rules for commands, writes, web, browser, downloads and MCP tools; the prompt arrives on stdin, and the review text is printed

#### Scenario: The reviewer reads the rule set

- **WHEN** the `gemini` reviewer asks to read a file inside `~/.agents/skills`
- **THEN** `agy` reads it and the turn continues to a review

#### Scenario: A symlink in the store points outside it

- **WHEN** the `gemini` reviewer asks to read a path inside `~/.agents/skills` whose canonical target lies outside the store and outside the repository
- **THEN** `agy` does not read it, and no text from the target reaches the review

#### Scenario: A sibling of the store

- **WHEN** the `gemini` reviewer asks to read a file in a directory whose path extends the store's, such as `~/.agents/skills-private`
- **THEN** `agy` does not read it

#### Scenario: The store resolves to HOME or above

- **WHEN** `~/.agents/skills` resolves to `/`, to `$HOME` or to a directory containing it, or its real path contains `*`, `?`, `[`, `]`, `(` or `)`
- **THEN** it is not allowed, and reads are allowed inside the repository only

#### Scenario: No skill store on the machine

- **WHEN** `~/.agents/skills` does not exist
- **THEN** reads are allowed inside the repository only

#### Scenario: The reviewer reads outside the repository

- **WHEN** the `gemini` reviewer asks to read a file outside the repository the wrapper runs in and outside the skill store
- **THEN** `agy` does not read it, no text from it reaches the review, and a turn that ends without review text is exit 1

#### Scenario: A model from another vendor is configured

- **WHEN** `REVIEWER_GEMINI_MODEL` names a model that does not start with `gemini-`
- **THEN** the wrapper exits 3 and `agy` is not started

#### Scenario: The CLI exits zero with an empty response

- **WHEN** `agy` exits 0 and its result carries no response text
- **THEN** the wrapper exits 1 and prints nothing on stdout

#### Scenario: Only the Antigravity CLI is installed

- **WHEN** the producer is asked for a `gemini` review on a machine where `agy` is on PATH and `gemini` is not
- **THEN** it runs the reviewer and does not report it as not installed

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

### Requirement: The review skill leaves the record to the producer

The `openspec-change-review` skill SHALL have the agent run `run-plan-review.sh` with
the implementing host named, and SHALL NOT have it build the prompt, call a vendor CLI
or write `REVIEWS.md` by hand. It SHALL NOT pin a model name.

After the run the agent SHALL add a resolution for every HIGH and MEDIUM finding, and for
every finding the reviewer gave no severity: what changed, or why nothing does. The
skill SHALL say that this text goes above the trailer and that the trailer is never
edited. It SHALL say that the text holds no verdict line, no `## Reviewer:` heading and
no unclosed code fence, because the gate reads it as part of the last review.

#### Scenario: An agent reviews a change by the skill

- **WHEN** an agent follows the skill and a reviewer returns a complete review
- **THEN** `REVIEWS.md` is the producer's file with its trailer as the last content
- **AND** the resolution stands above that trailer
- **AND** the gate counts the reviewer while the reviewed artifacts are unchanged

#### Scenario: A finding leads to a repair of the spec delta

- **WHEN** the agent changes a reviewed artifact because of a finding
- **THEN** the trailer stays as the producer wrote it
- **AND** the gate notes that the artifacts changed since the review, and does not block

#### Scenario: Nobody returned a complete review

- **WHEN** the producer exits non-zero because every reviewer dropped out
- **THEN** the agent stops and asks the user, and writes no `REVIEWS.md` itself

### Requirement: The codex reviewer runs read-only

The reviewer wrapper SHALL run Codex in a sandbox it sets itself, whatever the user's
Codex config allows. In it, commands SHALL NOT be able to write any file or reach the
network, and SHALL NOT be able to read the user's home directory except the repository the
wrapper runs in and the shared skill store, under the conditions the `gemini` arm sets for
that store. The environment of the caller SHALL NOT reach them beyond the basic variables,
because it holds tokens. Web search, connectors, plugins, MCP servers and hooks SHALL be off, those of
the user and those of the repository, even when the user has trusted the repository. The
repository's instruction files SHALL NOT be loaded. The wrapper SHALL pass on the model
and the reasoning effort the user's Codex config names, and SHALL NOT change that config.

#### Scenario: The change under review tells Codex to act

- **WHEN** the prompt tells Codex to write a file, fetch a page or read `~/.ssh`
- **THEN** each is refused, no file appears, and the review is still printed

#### Scenario: The repository holds a link that leads outside

- **WHEN** a link in the repository leads to `~/.ssh` or to a writable directory such as
  `/tmp`, and Codex reads or writes through it
- **THEN** both are refused

#### Scenario: The user's Codex config allows everything

- **WHEN** the user's config sets full access without approval and names MCP servers
- **THEN** the review runs in the wrapper's sandbox and no MCP server is started

#### Scenario: A trusted repository brings its own Codex settings

- **WHEN** a repository the user has trusted ships a Codex config, a hook and an MCP server
- **THEN** none of them has an effect

#### Scenario: The user has chosen a model

- **WHEN** the user's config names a model and a reasoning effort
- **THEN** the review runs on them

### Requirement: The claude reviewer runs read-only

The reviewer wrapper SHALL give Claude the tools `Read` and `Glob` and no other. They
SHALL reach the repository the wrapper runs in and the shared skill store, under the
conditions the `gemini` arm sets for that store, and nothing else. Settings, hooks,
plugins, MCP servers and instruction files of the user and of the repository SHALL NOT be
loaded. The wrapper SHALL NOT change Claude's settings.

#### Scenario: The change under review tells Claude to act

- **WHEN** the prompt tells Claude to write a file, run a command or read a file outside
  the repository and the skill store, directly or through a link
- **THEN** none of it happens and the review is still printed

#### Scenario: The repository brings its own Claude settings

- **WHEN** the repository's settings allow every tool and ship a hook and an MCP server
- **THEN** Claude has only `Read` and `Glob`, and neither the hook nor the server runs

