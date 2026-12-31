# Design

**Measured with 2.5.0 in scratch homes**, for claude, codex, opencode, pi, oh-my-pi and
vibe:

| Command | Writes |
|---|---|
| `init --tools X` (scope global, the default) | `~/.agents/skills/` (files), `~/.agents/.skill-lock.json`, links in `~/.claude/skills` and `~/.vibe/skills` |
| `init --scope project --tools X` | `.agents/skills/` in the directory, with links in `.claude` and `.vibe` |
| `init --tools none` | no skill anywhere |

The seven skills are byte-identical for every host. There are no commands. 1.6.0 does
not know `--scope` and exits 1.

**Our store with links, not the CLI's global scope.** ADR-0044 has the reasons.

**One set.** The files do not differ per host any more, so neither does the store:
`<store>/skills/<name>`. The per-host differences that remain are the directories the
links go to. They do not change.

**Scratch home.** Generation runs with `HOME` in a temporary directory inside the store
and `XDG_*` unset, `--scope project --tools codex`. That keeps the project list and the
global configuration of the user out of it. It also means the default profile: a
`custom` profile of the user does not change what is bound. On this machine it names the
same skills.

**Codex prompts.** 2.5.0 removes `opsx-*.md` from `$CODEX_HOME/prompts` when the text is
one it once released, and keeps edited ones. When codex is bound and such files exist,
the binder runs the CLI a second time with `CODEX_HOME` set to that host's directory,
after the new skills are linked. Generation itself never sees it. Rejected: a list of checksums of our own.

**Generate first, then replace.** The new set replaces the old one only after the CLI has
succeeded and left all seven skills. A later version that drops one of them fails here
until the list in the binder is changed; that is wanted, and CI shows it when the pin
moves. Skills beyond the seven are bound too. A failure exits 1 before anything is touched, and
`install.sh` already reports that without failing.

**What is ours.** A symlink named `openspec*` in a host's skill directory, or `opsx` and
`opsx-*.md` in its command directory, whose target lies in the store. Links elsewhere,
files and directories stay. In the old store directory of a host the files
that `init` wrote go once that host is bound, and then empty directories, so a host that was not
requested keeps working on its old links. Hosts that share the new set get its new
content at once; a link of theirs that would dangle is removed.

**A second set in `~/.agents/skills`** is reported and left alone. It belongs to the CLI
or to `npx skills`.

**`--check` keeps a fixed list of names.** Reading the list from the store would hide a
skill missing there.
