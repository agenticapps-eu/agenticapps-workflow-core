# Tasks

Every test runs against a temporary `HOME` with stubs on `PATH`. Nothing in the
tests writes to the real `~/.config`, `~/.agenticapps` or the VPS. Each test
task covers every scenario of the requirement it names.

## 1. Tests first (RED)

- [x] 1.1 `tools/flow-stubs/vb`: logs every call to `$FAKE_LOG`, answers
      `whoami --json`, `post`, `reply`, `read`, `inbox`, `inbox follow` and
      `inbox mark` from canned output, and fails with `$FAKE_VB_FAIL`.
- [x] 1.2 `tools/flow-mail.test.sh`, provider: the provider is called with
      bd's argv; help; CLI missing; jq missing; unknown verb; text starting
      with `-` goes to stdin; no URL; Donald from whoami, and a failed or empty
      whoami aborting; `mail: off` for the repo (send, read, reply, inbox,
      inbox `--json`) and for the target; project untouched (`--ignored`);
      profile per host, worktree, no host, invalid override; follow once,
      again for another profile, again after a failed follow, again for
      another URL; outside a repository; `send` to a repo, to `ops`, to
      `donald`; hostile targets (`../x`, `--help`, space); empty text; `-m`
      with positional text; stdin body; bad caller label; labels on a change
      branch with one bead, on main with two, detached HEAD, failing `bd`;
      caller labels kept; inbox, `--change`, `--all`; framing line; read then
      mark, failed read not marked; reply; hostile ids; CLI failure passed
      through.
- [x] 1.3 Same file, mail binder (stub `node` and `npm`): fresh machine;
      provider not published; `$HOME` with a space; other keys byte-identical
      after bind and remove; twice is once (no backup, no reinstall); foreign
      delegate exit 1 unchanged, and left by `--remove`; flow-style and
      duplicate `mail:` refused unchanged; quoted value with a comment
      recognised; symlinked file written through with its mode; old Node,
      missing Node and failing npm exit 0 unchanged; `--check` writes nothing;
      backup mode 600; `--remove` round-trip.
- [x] 1.4 Same file, VPS script against a stub `ssh` that runs the remote
      script with stub `docker`, `tailscale`, `ss` and `curl`: listings first
      and last; occupied HTTPS port, existing container and listening port
      refuse without `docker run`; a board that never answers is removed and
      no serve entry added; hostile arguments exit 2 with no SSH call;
      `--remove` touches only a labelled `flow-board` and a serve entry that
      proxies to the port, and keeps the data directory; `--status` changes
      nothing.
- [x] 1.5 Same file: the skill scan; no tracked file names a `ts.net` host
      other than a placeholder, or an IPv4 address in the new files.
- [x] 1.6 `tools/install.test.sh`: the mail binder is called right after
      the flow binder; a failing mail binder makes the install exit
      1; `--check` calls its `--check`; the budget is 221.
- [x] 1.7 Run all of them and see each new case fail for the right reason.

## 2. Implementation (GREEN)

- [x] 2.1 `reference-implementations/flow/flow-mail`.
- [x] 2.2 `reference-implementations/flow-mail/bind-flow-mail.sh` and
      `mail.example.yaml`.
- [x] 2.3 `reference-implementations/flow-mail/board-vps.sh`.
- [x] 2.4 `install.sh`: two lines.
- [x] 2.5 `skills/flow-mail/SKILL.md`.
- [x] 2.6 ADR-0035; `CHANGELOG.md`; `tools/flow-mail.test.sh` in CI.
      `reference-implementations/README.md` has no flow section, so it is
      unchanged.
- [x] 2.7 All tests green, `shellcheck` clean on every new script.

## 3. Live (stage 1 acceptance)

- [x] 3.1 `board-vps.sh` against the VPS: listings before and after, the
      existing serve entries unchanged, the board answering over the tailnet.
      Done 2026-12-21: one container and one serve entry added, nothing else
      changed; `whoami` over the tailnet is Donald, 291 ms.
- [x] 3.2 `bind-flow.sh --host claude --host codex` and `bind-flow-mail.sh` on
      this machine; `mail.yaml` written by hand. Run by Donald 2026-12-21;
      `bind-flow-mail.sh --check` green, the bd config gained only the two
      `mail:` lines.
- [x] 3.3 A real round trip: a Claude session in one repository sends with
      `bd mail send`, a Codex session in another reads with `bd mail inbox` and
      `bd mail read`, and answers with `bd mail reply`; the Claude session sees
      the reply. Done 2026-12-21 with the installed setup: Claude Code in
      `claude-mods` sent #7 to `kontor`, Codex in `kontor` replied #8 as
      `codex-kontor` (labels `repo=kontor`, `change=` from its branch), and the
      reply showed in the `claude-mods` inbox. An earlier simulated run found
      the follow-after-post gap, fixed by backfill.

## 4. Review, archive, ship

- [x] 4.1 Code review of the diff (step 4). Reviewer: codex through
      `reviewer-cli.sh` (Donald's choice over a cleared session, 2026-12-21),
      with the-pragmatic-programmer and refactoring (both read). Input: the
      whole diff without `openspec/`, 62 308 bytes, plus proposal, tasks and
      spec deltas as requirements; nothing withheld. Verdict REQUEST-CHANGES,
      3 HIGH and 5 MEDIUM, all adopted with a test each: VPS inspections that
      fail now refuse instead of reading as free; only direct children of
      `mail:` count; the trusted `notice` is set last; backfill failures leave
      no marker; missing option values exit 2; a failed `serve --bg` removes the
      container; an installed CLI of another version is replaced; the bd config
      is edited file to file so trailing blank lines survive. `cso` not run:
      the plugin security review covered the commits instead.
- [ ] 4.2 `openspec archive flow-mail`; specs folded; validate green.
- [ ] 4.3 PR opened, not merged. Report to Donald; order status "Wartet auf
      Donald"; logbook entry linked in "Ergebnis".
