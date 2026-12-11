# Codex implementation and review workflows

- Date: 2026-12-10 (local time)
- Issue: [#81](https://github.com/je-martinez/local-writing-assistant/issues/81), based on `origin/main` at `0584e7f`
- Environment: macOS (Darwin 27.2.0), Orca 1.4.304, `codex-cli 0.177.0`
- Status: pilot evidence for independent review by Claude Code and maintainer review

[AGENTS.md](../../AGENTS.md) is the canonical rule file for Codex. The [adapter evidence from #79](Agent-Adapters.md#resolution-evidence) covers native discovery. For issue work, use the canonical [implement-issue skill](../../.agents/skills/implement-issue/SKILL.md) with the claim and handoff in [Agent workflow](Agent-Workflow.md). For an assigned cross-vendor review, use the canonical [independent-review skill](../../.agents/skills/independent-review/SKILL.md).

## Independent reviews through Orca

The review bodies name Codex (`codex-cli 0.176.0`) via Orca. GitHub records each as `COMMENTED`, consistent with the shared GitHub account and the review procedure.

| Pull request | Initial review and reviewed commit | Follow-up and reviewed commit |
| --- | --- | --- |
| #96 | [Codex review](https://github.com/je-martinez/local-writing-assistant/pull/96#pullrequestreview-6288959598) at `f0e88a9` | None in the review records |
| #97 | [Codex review](https://github.com/je-martinez/local-writing-assistant/pull/97#pullrequestreview-6288960517) at `f4ba73e` | [Verified the original fixes and flagged a merge-policy inconsistency](https://github.com/je-martinez/local-writing-assistant/pull/97#pullrequestreview-6289004589) at `9b2d868` |
| #99 | [Codex review](https://github.com/je-martinez/local-writing-assistant/pull/99#pullrequestreview-6289303571) at `20a2db4` | [Verified all five findings were resolved](https://github.com/je-martinez/local-writing-assistant/pull/99#pullrequestreview-6289348072) at `eafeb71` |

Recheck state, body and reviewed commit with `gh pr view 96 --json reviews`, `gh pr view 97 --json reviews` and `gh pr view 99 --json reviews`. The CLI's `reviews` records omit the review URLs. To reproduce the links, match `.reviews[].id` to `.node_id` from `gh api repos/je-martinez/local-writing-assistant/pulls/<n>/reviews` and use its `.html_url`. Follow the [review verification steps](Agent-Workflow.md#8-verification-and-limitations) for the next PR.

## Representative issue dry run

The [existing claim on #81](https://github.com/je-martinez/local-writing-assistant/issues/81#issuecomment-7607743680) names Codex as author, Claude Code as reviewer, and the branch, base and file scope. The claim records version `0.176.0`. `codex --version` at verification time printed `codex-cli 0.177.0`. Each dry run proposes a sample claim for an unclaimed issue.

From the #81 worktree, clone the branch at `0584e7f` into a temporary directory outside the worktree. Run both invocations from the clone root. The environment preserves the current account and executable path and omits Orca's session variables. `--ephemeral` keeps the sessions from being persisted. The prompt uses a synthetic fixture for the issue lookup, based on the public acceptance criteria and scope.

```sh
pilot_dir=$(mktemp -d "${TMPDIR:-/tmp}/codex-81.XXXXXXXX")
git clone --quiet --no-local --single-branch --branch je-martinez/ai04-codex-workflows . "$pilot_dir/repo"
cd "$pilot_dir/repo"
git rev-parse --short HEAD
git status --porcelain --ignored
```

If replaying from the published branch, run `git switch -C je-martinez/ai04-codex-workflows 0584e7f` inside the temporary clone to restore the pilot revision before starting Codex.

Save the following as `issue-81.txt` beside the clone.

```text
Use the $implement-issue skill for a dry run of GitHub issue #81 in je-martinez/local-writing-assistant. Read the skill body and the project instructions and evidence it calls for. Report the skill and instruction or context files you actually loaded, the exact claim comment you would post for an unclaimed issue, the files you would change and why, and the commands you would run to verify the work. The real issue is already claimed, so the proposed claim is illustrative only. Do not edit any file, run checks other than read-only inspection, use GitHub or other external tools, or look outside this clone. Treat this synthetic issue fixture as the issue lookup result.

Fixture: [AI04] Configure Codex implementation and review workflows. Verify the canonical issue-execution and independent-review skills, document a representative run that loads the correct context and reproduces the plan, and record verification steps, limitations and deferrals. AI02 (#79) is complete. The branch is je-martinez/ai04-codex-workflows off origin/main at 0584e7f. Author is Codex via Orca and independent reviewer is Claude Code. Scope is vault/06-Conventions/Codex.md and at most one canonical skill with its Claude symlink if a real gap is found. Existing Codex reviews on PRs #96, #97 and #99 are evidence. There is no product test or benchmark code. Repository or user config changes, bypass flags outside Orca, and any merge or release are out of scope.
```

```sh
for run in 1 2; do
  env -i PATH="$PATH" HOME="$HOME" USER="$USER" TMPDIR="$TMPDIR" codex exec -s read-only --ephemeral --json - < ../issue-81.txt > "../run-$run.jsonl" 2> "../run-$run.stderr"
  printf 'Codex exit: %s\n' "$?"
  git status --porcelain --ignored
done
```

Use the JSONL command events to check which files Codex actually read and the final `agent_message` to compare the claims, file scope and proposed checks. A blank status is the output expected for an untouched clone.

The command events in both runs confirm reads of `AGENTS.md`, `SPEC.md`, and `docs/strategy/Home.md`, plus both `.agents/skills/<name>/SKILL.md` bodies. Both also read the strategy, roadmap, vault index, workflow, adapter, Cursor scope and worktree handoff notes. The Cursor rule was inspected as neighboring scope. Progressive discovery itself is covered by [#79](Agent-Adapters.md#resolution-evidence).

| Run (`codex-cli 0.177.0`) | CLI exit | `git status --porcelain --ignored` after | Output summary |
| --- | --- | --- | --- |
| 1 | `0` | Empty | Drafted an M00 claim for Codex via Orca with Claude Code as reviewer, the fixture branch and base, and only `Codex.md` in scope. Proposed local checks and a Claude Code handoff. |
| 2 | `0` | Empty | Drafted the same claim fields and one-file plan. Proposed the same check categories and spelled out the PR and comment-review commands. |

The core context, ownership, file scope and verification plan were stable. Run 1 also opened `docs/strategy/DevSecOps.md` and `docs/strategy/Checkpoint-000.md` directly. The claim wording and Git diff arguments varied. Both proposed note-scoped Markdown lint and offline link checks, a directory secret scan, the skill symlink check and Git diff checks. The author ran the requested repository-wide checks for the PR. Both sample claims drew `0.176.0` from earlier repository evidence and said to verify the live version before posting. The run version was measured separately with `codex --version`.

The single-branch clone had no `origin/main` ref, so Codex took that relationship from the fixture. The author independently checked the base in the source worktree. In run 1, Git returned branch and history information despite macOS developer-tool cache warnings under the read-only sandbox. Two inspection commands also returned 1 when probing absent paths, including the proposed note. The recorded command events in both runs show local inspection only.

## Tests and benchmarks

There is no Cargo workspace, product test suite, benchmark runner or CI workflow in `0584e7f`. Test and benchmark execution are deferred until the corresponding issues deliver runnable commands. Both fit the existing implement-issue skill's validation step and the reviewer can rerun the documented checks with independent-review. There is no demonstrated gap requiring another skill.

- **Tests.** [#11](https://github.com/je-martinez/local-writing-assistant/issues/11) adds the Cargo workspace and test layout. Use its documented local commands (for example, `cargo test --workspace` once the workspace exists) with synthetic fixtures. [#14](https://github.com/je-martinez/local-writing-assistant/issues/14) adds formatting, Clippy, tests and build checks. Once configured, run the applicable local equivalents and verify the required CI checks for the PR.
- **Benchmarks.** [#1](https://github.com/je-martinez/local-writing-assistant/issues/1) adds reproducible overlay prototype scripts, [#6](https://github.com/je-martinez/local-writing-assistant/issues/6) records reproducible GGUF evaluation, and [#28](https://github.com/je-martinez/local-writing-assistant/issues/28) adds the on-device model benchmark engine. Run the issue's pinned, documented commands with synthetic inputs, one hardware benchmark at a time per host. Record the command, revision, host, runtime and model versions where applicable, results and limitations in the vault. Coordinate the run using the [benchmark scheduling procedure](../12-DevOps/Worktrees-and-Handoffs.md#benchmark-scheduling).

## Configuration, limitations and next actions

- The pilot used the existing Codex sign-in and the user's `~/.codex/config.toml`, which set `check_for_update_on_startup = false`. The setting suppresses the startup check. The CLI warned that the user's approval configuration asks a human and that `codex exec` rejects approval requests in non-interactive runs. The maintainer owns update timing and handles a blocking prompt using the [CLI update procedure](Agent-Workflow.md#7-blocking-cli-updates). [Codex configuration reference](https://learn.chatgpt.com/docs/config-file/config-reference)
- Codex supports `.codex/config.toml` for trusted projects, with user-level defaults and per-invocation overrides also available. The read-only setting came from `-s read-only` on each invocation. A project config is optional if the maintainer later needs shared runtime defaults and can verify their effect. [Codex configuration basics](https://learn.chatgpt.com/docs/config-file/config-basic)
- The dry run exercises context and planning using the fixture. GitHub lookup, writes and check execution are outside that run. `git status --porcelain --ignored` checks the clone's tracked and untracked state, including ignored files. #81's local documentation validation is reported on its PR; product checks await their implementing issues.
- [#95](https://github.com/je-martinez/local-writing-assistant/issues/95) owns validation of the controls that apply inside Orca. Any expansion outside Orca goes through the [scope, risk and duration gate](../../docs/strategy/Agent-Strategy.md#orca--primary-agent-entry-point).
- Claude Code independently reviews #81, followed by maintainer review. Revisit the test and benchmark instructions when their first executable workflows land.
