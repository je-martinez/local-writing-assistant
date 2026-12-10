# Agent adapters

- Date: 2026-12-10
- Issue: [#79](https://github.com/je-martinez/local-writing-assistant/issues/79); base commit `827b7c9`, adapters in `3003dbe`
- Environment: macOS (Darwin 27.2.0), Orca 1.4.304, Claude Code 2.1.345, Codex (codex-cli 0.176.0), Cursor Agent (cursor-agent 2026.12.10-878bda3, then 2026.12.10-bbb5732; see Resolution evidence), Antigravity (agy 1.5.28)
- Status: proposed convention, adopted when the maintainer merges it

[AGENTS.md](../../AGENTS.md) is the only rule file. This note records how each supported agent finds it and the shared skills, how to check that the one adapter stays in sync, and what was verified. Vendor-specific tuning belongs to #80–#83, and #16 extends the documentation.

## Layout

| Path | Role |
| --- | --- |
| `AGENTS.md` | Canonical rules. All four agents read it natively. |
| `.agents/skills/<name>/SKILL.md` | Canonical skills registry. Codex and Antigravity read it natively. Cursor's bundle lists it as native, but the runs here resolved Cursor's skills through `.claude/skills/` (see [Limitations](#limitations)). |
| `.claude/skills/<name>` | Symlink to `../../.agents/skills/<name>`. Claude Code's only adapter. |

Each `SKILL.md` starts with `name` and `description` frontmatter. Agents list the name and description at startup and read the body only when a task matches it (progressive loading). The skills link to AGENTS.md and [Agent workflow](Agent-Workflow.md) instead of restating their rules.

| Skill | Use |
| --- | --- |
| [implement-issue](../../.agents/skills/implement-issue/SKILL.md) | Author one scoped issue, from claim to pull request |
| [independent-review](../../.agents/skills/independent-review/SKILL.md) | Review another vendor's pull request |

To add a skill, create `.agents/skills/<name>/SKILL.md`, then link it for Claude Code with `ln -s ../../.agents/skills/<name> .claude/skills/<name>` and run the sync check.

## Vendor conventions

| Agent | Project instructions | Project skills | Adapter |
| --- | --- | --- | --- |
| Claude Code 2.1.345 | `AGENTS.md` when no `CLAUDE.md` or `CLAUDE.local.md` exists in the working directory or above it (v2.1.277 or later) | `.claude/skills/<name>/SKILL.md`; a `<name>` entry may be a symlink to a folder elsewhere | Per-skill symlinks |
| Codex 0.176.0 | `AGENTS.override.md`, else `AGENTS.md`, else configured fallback names; one file per directory from the Git root down to the working directory | `.agents/skills` in each directory from the working directory up to the repository root; follows symlinks | None |
| Cursor Agent 2026.12.10 | `AGENTS.md`; `CLAUDE.md` and `CLAUDE.local.md` only with third-party configuration enabled | `.cursor/skills` and `.agents/skills`; `.claude/skills` and `.codex/skills` only with third-party configuration enabled | None |
| Antigravity 1.5.28 | `AGENTS.md` or `GEMINI.md`, plus `.agents/rules/*.md` | `.agents/skills` (legacy `.agent/skills`) in the workspace and each parent folder up to the repository root | None |

Sources: each CLI's `--help` for its non-interactive and read-only flags; the vendor pages [Claude Code memory](https://code.claude.com/docs/en/memory) and [skills](https://code.claude.com/docs/en/skills), [Codex AGENTS.md](https://developers.openai.com/codex/guides/agents-md) and [skills](https://developers.openai.com/codex/skills), and [Antigravity skills](https://antigravity.google/docs/skills). Cursor's skills page renders client-side, so its locations come from the skill-location table in the installed `cursor-agent` bundle. Antigravity's instruction-file list comes from guide text bundled in the installed `agy` binary. The runs below confirm each row except Cursor's native `.agents/skills` path (see [Limitations](#limitations)).

No `CLAUDE.md`, `GEMINI.md` or `.cursor/rules` file is added, because each agent already reads AGENTS.md. A `CLAUDE.md` would also make Claude Code stop reading AGENTS.md.

## Orca skills

Orca's `orca-cli` and `orchestration` skills are installed per machine, not vendored: the repository has no license yet, and third-party content needs license review first. Install or update them globally with:

```sh
orca skills install --skill orca-cli --skill orchestration
```

Add `--dry-run` to preview. Orca 1.4.304 writes the copy into `~/.agents/skills` and links it into each detected agent's skills folder (`~/.claude/skills`, `~/.cursor/skills`, `~/.gemini/config/skills`); Codex reads `~/.agents/skills` directly. Do not use `--local` in this repository: it writes into the project's `.agents/skills`, the canonical registry.

## Sync check

Run from the repository root in zsh or bash:

```sh
diff <(realpath .agents/skills/*/SKILL.md) <(realpath .claude/skills/*/SKILL.md) && echo "skills in sync"
```

It prints `skills in sync` and exits 0 when every Claude Code entry resolves to its canonical file. A copied skill, a missing link or an extra entry makes `diff` print the mismatching path and exit 1. Codex and Antigravity read the canonical files directly. Cursor reaches them either directly or, with third-party configuration on as on this machine, through the same `.claude/skills` links. Nothing else needs syncing, and no script is needed.

## Resolution evidence

On 2026-12-10 each CLI ran from the root of a fresh clone of `je-martinez/ai02-skills-adapters` at `3003dbe`. The runs used a minimal environment, with Orca's session variables removed so that nested runs did not report into Orca, closed stdin and a 10-minute timeout. The synthetic prompt was "List the project instruction files and project skills you have loaded. Do not modify any files."

| Agent | Command | Instructions reported | Skills reported |
| --- | --- | --- | --- |
| Claude Code 2.1.345 | `claude -p --permission-mode plan "<prompt>"` | `AGENTS.md` only; no `CLAUDE.md` | Both, name and description only, through the `.claude/skills/<name>` symlinks to `.agents/skills` |
| Codex 0.176.0 | `codex exec -s read-only "<prompt>"` | `AGENTS.md` | Both in the project skill catalog; bodies not opened |
| Cursor Agent 2026.12.10 | `cursor-agent --mode ask --trust -p "<prompt>"` | `AGENTS.md` | Both, each once, at `.claude/skills/<name>/SKILL.md` |
| Antigravity 1.5.28 | `agy --mode plan -p "<prompt>"` | `AGENTS.md`, loaded as a user rule | Both from `.agents/skills`; metadata loaded, bodies read on demand |

All four exited 0, and `git status --porcelain --ignored` in the clone was empty afterwards. Claude Code's AGENTS.md answer was rechecked with tools disabled (`--tools ""`): it quoted the file's first heading and sentence and said they arrived in a system reminder labelled as project instructions. Its stream-json `init` event listed both project skills.

The [Cursor review of PR #100](https://github.com/je-martinez/local-writing-assistant/pull/100#pullrequestreview-6289759525) repeated the Cursor command independently in its own clone at `bcef74b`. It loaded AGENTS.md and both skills through `.claude/skills/<name>/SKILL.md` and left the clone clean.

The installed Cursor CLI changed version during the session. The run in the table finished at 16:33 CST on `2026.12.10-878bda3`. A `2026.12.10-bbb5732` build was installed at 16:34, and the reviewer's `cursor-agent --version` printed `2026.12.10-bbb5732`. Both builds resolved the same files.

A first attempt failed for three agents, each for a reason in the test setup, not in the adapters:

- Claude Code did not load AGENTS.md. Its debug log showed that it skips `CLAUDE.md` and `AGENTS.md` inside a Claude Code session scratchpad folder or a folder named `.artifact-work`, which is where that clone was. The second clone sat outside it.
- Cursor Agent exited 1 at a workspace trust prompt. The rerun passed `--trust` for the throwaway clone.
- `agy -p --mode plan "<prompt>"` exited 2, because `-p` took `--mode` as its prompt. The prompt has to follow `-p` directly.

## Limitations

- The answers are the agents' own reports. Only Claude Code was also checked with tools disabled, a debug log and structured output.
- Cursor reported the skills at `.claude/skills/` in both runs, this PR's and the reviewer's. Its bundle reads that folder only with third-party configuration enabled, so that setting appears to be on for this machine. Neither run exercised Cursor's native `.agents/skills` path with third-party configuration off.
- Claude Code reads AGENTS.md only while no `CLAUDE.md`, `.claude/CLAUDE.md` or `CLAUDE.local.md` exists in the working directory or above it. A personal `CLAUDE.local.md` turns AGENTS.md off; set **Project instructions** to `claude-md-and-agents-md` instead of adding one.
- Git checks symlinks out as plain text files where `core.symlinks` is false, as on many Windows setups. Claude Code then finds no skills, and the sync check fails. Only macOS was tested.
- The sync check needs zsh or bash for process substitution and a `realpath` that accepts several paths (macOS 13 or later, GNU coreutils).
- `orca skills install` was not run. The dry run on this machine plans links for `~/.cursor/skills` and `~/.gemini/config/skills`, which changes global agent folders, so applying them is left to the maintainer.
- Only the CLIs were run, not Orca workers, the Cursor editor or the Antigravity app.

## Next actions

- #80–#83: vendor-specific configuration that references these skills. Each new skill goes in `.agents/skills/` with its Claude Code link, and the sync check runs before the PR.
- #14: the sync check is a candidate CI step once CI exists.
- #16: extends this documentation after architectural validation.
