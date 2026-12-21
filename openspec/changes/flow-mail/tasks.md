# Tasks

Every test runs against a temporary `HOME` with stubs on `PATH`. Nothing in the
tests writes to the real `~/.config`, `~/.agenticapps` or the VPS. Each test
task covers every scenario of the requirement it names.

## 1. Tests first (RED)

- [ ] 1.1 `tools/flow-stubs/vb`: logs every call to `$FAKE_LOG`, answers
      `whoami --json`, `post`, `reply`, `read`, `inbox`, `inbox follow` and
      `inbox mark` from canned output, and fails with `$FAKE_VB_FAIL`.
- [ ] 1.2 `tools/flow-mail.test.sh`, provider: delegation argv (a stub
      `BEADS_MAIL_DELEGATE` round-trip is not needed; the provider is called
      with bd's argv); help; CLI missing; unknown verb; no URL; Donald from
      whoami; `mail: off`; project untouched; profile per host, worktree, no
      host; follow once; `send` to a repo, to `ops`, to `donald`; hostile
      target; empty text; stdin body; labels on a change branch with one bead,
      on main with two, with a failing `bd`; caller labels kept; inbox, inbox
      `--change`, `--all`; read then mark, failed read not marked; reply;
      hostile id; CLI failure passed through.
- [ ] 1.3 Same file, mail binder: fresh machine; other keys byte-identical
      after bind and remove; twice is once (no backup, no reinstall); foreign
      delegate exit 1 unchanged; old and missing Node exit 0 unchanged;
      `--check` writes nothing; backup mode 600; `--remove` round-trip.
- [ ] 1.4 Same file, VPS script against a stub `ssh` that records the remote
      script: listings first and last; occupied HTTPS port, existing container
      and listening port refuse without `docker run`; `--remove` touches only
      `flow-board` and the one serve entry and keeps the data directory;
      `--status` changes nothing.
- [ ] 1.5 Same file: the skill scan; no tracked file outside `openspec/` names
      the VPS host, its address or a `ts.net` name other than placeholders.
- [ ] 1.6 `tools/install.test.sh`: the mail binder is called with and without
      hosts; a failing mail binder makes the install exit 1; `--check` calls
      its `--check`; the budget is 221.
- [ ] 1.7 Run all of them and see each new case fail for the right reason.

## 2. Implementation (GREEN)

- [ ] 2.1 `reference-implementations/flow/flow-mail`.
- [ ] 2.2 `reference-implementations/flow-mail/bind-flow-mail.sh` and
      `mail.example.yaml`.
- [ ] 2.3 `reference-implementations/flow-mail/board-vps.sh`.
- [ ] 2.4 `install.sh`: two lines.
- [ ] 2.5 `skills/flow-mail/SKILL.md`.
- [ ] 2.6 ADR-0035; `CHANGELOG.md`; `reference-implementations/README.md`.
- [ ] 2.7 All tests green, `shellcheck` clean on every new script.

## 3. Live (stage 1 acceptance)

- [ ] 3.1 `board-vps.sh` against the VPS: listings before and after, the three
      existing serve entries unchanged, the board answering over the tailnet.
- [ ] 3.2 `bind-flow.sh --host claude --host codex` and `bind-flow-mail.sh` on
      this machine; `mail.yaml` written by hand.
- [ ] 3.3 A real round trip: a Claude session in one repository sends with
      `bd mail send`, a Codex session in another reads with `bd mail inbox` and
      `bd mail read`, and answers with `bd mail reply`; the Claude session sees
      the reply.

## 4. Review, archive, ship

- [ ] 4.1 Code review of the diff (step 4) and `cso`.
- [ ] 4.2 `openspec archive flow-mail`; specs folded; validate green.
- [ ] 4.3 PR opened, not merged. Report to Donald; order status "Wartet auf
      Donald"; logbook entry linked in "Ergebnis".
