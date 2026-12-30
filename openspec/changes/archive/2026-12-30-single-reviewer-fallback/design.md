# Design: single-reviewer-fallback

Three scripts change (`run-plan-review.sh`, `reviewer-cli.sh`, the gate), then text.

## D1. The order stops at the first complete review, named reviewers are all asked

Without names the producer walks `codex gemini vibe opencode`. "Complete" is what counts
today: exit 0, a verdict and a body. Everything else (not installed, limit, crash,
timeout, no verdict) moves on to the next. Claude is not in the order; Donald's list
does not have it.

Named reviewers are all asked, as before. A caller who writes `gemini codex` wants both,
and it is the only way left to get a second opinion on purpose. To ask one, name one.

`MIN_REVIEWERS` stays 1. A caller who sets it to 2 gets a walk that stops at two.

The vendor to skip is the one behind the model, and a host is only its stand-in. For
`claude`, `codex` and `vibe` they agree well enough. OpenCode is started only with
DeepSeek, Qwen, Kimi and GLM (ADR-0041), none of which reviews under another name. Pi can
run on any model; then the caller names both, `pi,codex`, which the option already takes.
A separate field for the provider would change the trailer the gate reads, for one host.

Rejected: *names as an order of their own that also stops at the first*. Then no call
could ask for two opinions without a second setting.

## D2. The Vibe arm

Measured with Vibe 3.2.9 on 2026-12-30:

    VIBE_INCLUDE_PROJECT_CONTEXT=false \
    vibe --workdir <empty directory> --add-dir <repo> [--add-dir <skill store>] \
         --prompt-file <file> --model <mistral-*> --approval-policy ask \
         --enabled-tools read_file < /dev/null

| Check | Result |
|---|---|
| Repository trusted by the user, hostile `.vibe/config.toml` and `AGENTS.md` | both ignored |
| Read inside the repository | works |
| Read outside, or through a link that leads outside | denied, the turn goes on |
| Read in a directory given by `--add-dir` | works; a link leading out of it is denied |
| Write a file, run a shell command | denied, no file appeared |
| Unknown model | exit 1 |
| `~/.vibe/config.toml`, `trusted_folders.toml` | unchanged |

The repository holds the change under review, so its own settings must not configure its
reviewer. The first version ran in the repository without `--trust`. The code review
showed that this is not enough: in a repository the user had trusted before, its settings
opened a file outside and put GLM behind a `mistral-*` name. So Vibe works in an empty
directory, and the repository is only a directory it may read. The prompt gets one line
in front that says where it is. `--approval-policy ask` is explicit because a
user's default could approve everything; nobody can answer in this mode, so asking means
no. The skill store is allowed for the same reason and under the same checks as in the
Gemini arm.

The default model is `mistral-large-4-0`, the one Vibe's catalogue recommends.
`REVIEWER_VIBE_MODEL` may name another `mistral-*`. Vibe also serves DeepSeek and GLM;
those are refused before it starts.

## D3. The OpenCode arm

`opencode run --model opencode-go/qwen4-max`. `REVIEWER_OPENCODE_MODEL` may name another
`opencode-go/qwen*` and nothing else. The provider alone is no guarantee: OpenCode Go
also sells Claude, GPT and Gemini.

The arm could also write and run commands, which matters now that it is in the order. Its
rules are passed in `OPENCODE_CONFIG_CONTENT`, for an agent of its own: everything denied,
then read, glob, grep and list allowed, and outside its directory only the skill store.
General rules are not enough, because the user's rules for the `build` agent outrank them.
`OPENCODE_DISABLE_PROJECT_CONFIG` and `OPENCODE_PURE` keep the repository's config,
`AGENTS.md` and plugins out.

OpenCode judges a path as it is written. It follows a link out of the repository, and on a
disk that ignores case `.ENV` passes a rule against `.env`. So it works in a copy that has
neither. The copy costs a few megabytes for the length of the run and leaves ignored files
out as well.

Checked without a model through `opencode debug agent --tool`, in a repository whose own
config allows everything and ships a plugin, with a user config that allows everything:
shell and write are off, reading, searching and listing outside are refused.

Rejected: *deny rules for each link and `.env` file*. They were built first and fell to a
different spelling of the name.

## D4. A used-up limit has its own exit code, 6

Seen on 2026-12-30: `agy` exits with "Individual quota reached". OpenCode says nothing
and retries until the time limit; the reason stands only in its log ("OpenCode Go usage
limit reached (weekly, ...)"). So the arm runs with `--print-logs --log-level ERROR`, and
the wrapper looks in a **failed** run's stderr for a limit message: the last ten lines,
and only lines the CLI marks as an error. Codex echoes the prompt there, and a change
about quotas must not turn a timeout into a limit. A prompt that ends in a line shaped
like such an error could still mislead it; that misnames a reason and can never count a
review. A successful run is never searched.

OpenCode still costs the whole time limit (180 s) before it drops out. It is the last in
the order, so this happens only when the others are gone too.

Rejected: *watch the log and stop OpenCode early*. It saves three minutes in a rare case
and needs a second process to watch the first.

## D5. The model is reported by the wrapper

When `REVIEWER_MODEL_FILE` is set, the wrapper writes the model there: the one it passed,
or for Codex the `model:` line of its start banner. Claude prints none, so the record
says "model not reported". The producer writes it under the reviewer's heading and in the
list of counted reviewers. The heading itself stays `## Reviewer: <vendor>`, because the
gate reads it. A value with other characters than letters, digits and `. _ : / -` is
dropped.

## D6. The gate stops preferring two

`PREFERRED_REVIEWERS` defaults to 1 instead of 2; a repository that wants the note back
sets it. `vibe` joins the names that count. Both are minor: nothing new blocks.

## D7. Code review

Its reviewer is asked through the same wrapper and in the same order, by the session.
The rule about inputs over 200 000 bytes ("one vendor instead of several") goes, because
it is always one now.

## Not shown by a real run

The OpenCode Go limit is used up until about 2027-01-03. A complete review by Qwen is
only shown with a stand-in program. The real run shows the limit being reported.
