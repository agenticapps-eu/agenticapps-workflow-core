## MODIFIED Requirements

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
