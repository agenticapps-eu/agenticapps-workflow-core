## ADDED Requirements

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

## MODIFIED Requirements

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
