# Antigravity research and QA workflows

- Date: 2026-12-10
- Issue: [#83](https://github.com/je-martinez/local-writing-assistant/issues/83); base commit `5a3c374`, skills and symlinks in `2bf5349`
- Environment: macOS (Darwin 27.2.0), Orca 1.4.304, Antigravity (`agy` 1.5.28), markdownlint-cli2 0.24.2, lychee 0.24.2, gitleaks 8.30.1
- Status: proposed convention, adopted when the maintainer merges it

[AGENTS.md](../../AGENTS.md) stays the only rule file and [Agent workflow](Agent-Workflow.md) holds the operational protocol. As established in [Agent adapters](Agent-Adapters.md), Antigravity reads `AGENTS.md` and `.agents/skills/` natively, so no `GEMINI.md` or vendor-only rule file is added.

## Skills and adapters

Documentation work is covered inside two canonical, vendor-neutral skills rather than adding a third skill:

| Skill | Adapter symlink | Role and output destinations |
| --- | --- | --- |
| [research](../../.agents/skills/research/SKILL.md) | `.claude/skills/research` -> `../../.agents/skills/research` | Public-safe research briefs and technical documentation updates; cites primary sources, separates validated findings from hypotheses, and routes results to GitHub issue comments, `vault/07-Research-Results/` (following [vault/README.md](../README.md)), or `docs/strategy/` PRs. |
| [qa-check](../../.agents/skills/qa-check/SKILL.md) | `.claude/skills/qa-check` -> `../../.agents/skills/qa-check` | Verifies deliverables, documentation changes, or PRs against GitHub issue acceptance criteria, runs or records local checks, and formats evidence handoffs per [Agent workflow section 8](Agent-Workflow.md#8-verification-and-limitations). |

Both skills follow the frontmatter (`name`, `description`) and link-first index structure of `implement-issue` and `independent-review`. The `.claude/skills/` symlinks keep Claude Code in sync with `.agents/skills/`, verified by the [sync check](Agent-Adapters.md#sync-check).

## Synthetic QA validation

On 2026-12-10, `agy` 1.5.28 was validated in a fresh throwaway clone (`<throwaway-clone>`) of branch `je-martinez/ai06-antigravity-research-qa` at `2bf5349`, with `origin` set to the repository URL, closed stdin (`</dev/null`), and a minimal environment (`env -i` keeping only `HOME`, `USER`, `PATH`, `SHELL`, `TMPDIR`, and `LANG`, stripping `ORCA_*` and `ANTIGRAVITY_*` session variables). Nothing was posted to GitHub and no tracked files were modified.

### Skill discovery

Running `agy --mode plan -p "List the project instruction files and project skills you have loaded. Do not call any tools and do not modify any files."` exited 0 and reported `AGENTS.md` plus all four project skills natively from `.agents/skills/<name>/SKILL.md` (`implement-issue`, `independent-review`, `qa-check`, `research`), with metadata loaded and bodies deferred until requested.

### Headless permission behavior observed

Four initial headless runs of `agy --mode plan -p "<prompt>"` revealed how `agy` 1.5.28 handles tool permissions non-interactively:

1. Asking `agy --mode plan -p "<prompt>"` to run `qa-check` against `#76` Part 1 (which involves `gh issue view 76` and local checks) exited 0 with `jetski: no output produced — a tool required the "command" permission that headless mode cannot prompt for, so it was auto-denied.`
2. Providing `#76` Part 1 criteria inline and instructing `agy` to read files without shell commands (tested from `/tmp/...` and canonical `/private/tmp/...`) exited 0 with the same auto-deny message for `"read_file"`.
3. Passing a session-only allow-rule with a glob (`--settings '{"permissions":{"allow":["read_file(<throwaway-clone>/**)"]}}'`) still auto-denied `"read_file"`. [Antigravity agent permissions](https://antigravity.google/docs/permissions) documents `read_file(/path)` as recursive directory matching without a `/**` glob.

`--dangerously-skip-permissions` was not used because widening a permission bypass outside Orca requires the three-question gate in [Agent strategy](../../docs/strategy/Agent-Strategy.md#orca--primary-agent-entry-point).

### Passing read-only QA handoff run

Running `agy` with a session-only, clone-scoped read-only allow-rule (never saved, still `--mode plan`, with no `command` or `write_file` permissions):

```sh
agy --mode plan --settings '{"permissions":{"allow":["read_file(<throwaway-clone>)"]}}' -p "<prompt>" </dev/null
```

The prompt asked Antigravity to use `qa-check` to check `docs/strategy/Checkpoint-Template.md` against the acceptance criteria of issue `#76`, Part 1 (provided inline), report whether the skill loaded and from what path, avoid shell commands and file edits, and never post to GitHub.

- **Execution:** exited 0 in 1m39s; `git status --porcelain --ignored` in `<throwaway-clone>` was empty afterwards, and the throwaway clone was deleted after recording the output.
- **Skill loaded:** yes — Antigravity reported loading `qa-check` directly from `.agents/skills/qa-check/SKILL.md` and read `AGENTS.md`, `SPEC.md`, `vault/06-Conventions/Agent-Workflow.md`, `docs/strategy/Checkpoint-Template.md`, `docs/strategy/Knowledge-Management.md`, `docs/strategy/Home.md`, `docs/strategy/Checkpoint-000.md`, `docs/strategy/Decision-Journal.md`, `docs/strategy/Roadmap.md`, `.markdownlint-cli2.jsonc`, and `.git/HEAD` plus the branch ref (`2bf5349`).
- **Summarized handoff produced (Agent workflow section 8 format):**
  - **1. Claim against deliverable:** Checked `docs/strategy/Checkpoint-Template.md` and the single link in `docs/strategy/Knowledge-Management.md` (line 13) against `#76` Part 1 on `2bf5349`; noted `docs/strategy/Home.md` (line 19) also links the template (flagged as unverified against PR `#98` without `git`/`gh`) and cited `Agent-Workflow.md` lines 23–24 on `#76`'s partial claim and `Refs #76`. Evaluated both Part 1 technical requirements as **Pass**, AC 2 (verification steps and limitations) as **Pass**, and AC 1 (sample subsequent checkpoint) as **Open (deferred to Part 2)**.
  - **2. Review status:** Recorded live `gh api` review inspection as not run, cited `Agent-Workflow.md` lines 85–93 for PR `#98`'s prior Claude Code review and follow-up (noting the follow-up reported author check results without rerunning them), and gave a Part 1 deliverable verdict.
  - **3. Checks and limitations:** Separated manual read-only inspections (13 relative link occurrences across 5 unique targets verified, Markdown structure and public-safety review) from unrun shell/GitHub checks (`gh`, `markdownlint-cli2`, `lychee`, `gitleaks`, `git diff --check`, sync check) and unavailable CI (`#14`), followed by explicit limitations and next actions.

## Verification steps

Run these checks from the repository root before opening or updating a PR that adds or edits skills or documentation:

```sh
npx --yes markdownlint-cli2@0.24.2 "**/*.md"
lychee --offline --no-progress --include-fragments "**/*.md" ".agents/**/*.md"
gitleaks dir --no-banner --redact .
diff <(realpath .agents/skills/*/SKILL.md) <(realpath .claude/skills/*/SKILL.md) && echo "skills in sync"
git diff --check
```

To re-verify Antigravity skill discovery and read-only QA execution in a clean checkout, create a throwaway clone of the branch outside the worktree, strip `ORCA_*` and `ANTIGRAVITY_*` variables, pass the prompt directly after `-p`, and check `git status --porcelain --ignored` afterwards. For headless `--mode plan` runs that need file reads without widening command or write permissions, scope `--settings '{"permissions":{"allow":["read_file(<throwaway-clone>)"]}}'` to the clone path.

## Limitations

- **Silent exit 0 on headless permission denial:** `agy` 1.5.28 returned exit code 0 when headless `--mode plan -p` auto-denied `command` and `read_file` with `jetski: no output produced...`. Any wrapper or future CI step calling `agy -p` must inspect stdout rather than trusting exit code 0 alone.
- **No shell checks inside headless `--mode plan`:** Because headless `--mode plan` auto-denies `command` without an explicit allow-rule, running `gh` queries and CLI linters inside Antigravity requires an interactive session, an Orca worker session under the standing configuration, or explicit scoped command allow-rules. The synthetic run verified `Checkpoint-Template.md` statically via `read_file` with `#76` Part 1 criteria provided inline.
- **`research` skill execution not separately run:** `research` was verified for native discovery in `.agents/skills/research/SKILL.md`, symlink sync in `.claude/skills/research`, Markdown lint, link checks, and secret scan, but was not exercised end-to-end with a second synthetic `agy` prompt.
- **Environment and tool coverage:** Only `agy` 1.5.28 CLI on macOS was tested (not the Antigravity desktop app or IDE extension, and not Windows symlink behavior). `lychee` ran offline (external URLs excluded), and CI (`#14`) is not yet configured.

## Next actions

- Independent review of this PR by Claude Code before maintainer merge decision.
- `#95`: document how Antigravity permissions behave inside Orca full-access sessions compared with standalone headless CLI runs.
- `#14`: include the skill sync check alongside Markdown lint, link check, and secret scan when CI is configured.
- `#16`: consolidate vendor workflow notes after M00 validation.
