# Worktrees and handoffs

- Date: 2026-12-10
- Issue: [#84](https://github.com/je-martinez/local-writing-assistant/issues/84), based on `origin/main` at `827b7c9`
- Environment: local macOS arm64, Git 2.54.0 (Apple Git-157), Orca 1.4.304, Codex CLI 0.176.0 and Antigravity (agy 1.5.28) for #84, Claude Code 2.1.345 for #79

Follow the [Agent workflow](../06-Conventions/Agent-Workflow.md) for claims, ownership, reviews, and permissions. Orca provides the checkout, issue mapping, and handoff commands. Git provides the branch and file checks below.

## Orca lifecycle

The Orca syntax below was checked against `--help` on 1.4.304. From the repository's Orca context, fetch `origin` and confirm `git rev-parse --short origin/main` matches the base in the issue claim. Choose one of these entry points for each issue:

```sh
orca worktree create --name <name> --issue <n> --base-branch origin/main --no-parent
orca orchestration worker-start --worktree new-top-level --base-branch origin/main \
  --environment local --repo name:local-writing-assistant --name <name> \
  --agent <agent> --spec-file <file>
```

The first command creates and links a checkout. The second creates an independent checkout and dispatches a supervised worker with a spec that names the issue, editable files, and required checks. `--no-parent` controls Orca lineage. `--base-branch` selects the starting Git ref.

For a checkout created by `worker-start`, attach the issue by branch. Use `list` to locate the workspace and `ps` to see who's active. In the worker terminal, `git rev-parse --show-toplevel`, `git branch --show-current`, and `git status --short` verify the directory, branch, and checkout state against the claim before editing.

```sh
orca worktree set --worktree branch:<branch> --issue <n>
orca worktree list --repo name:local-writing-assistant
orca worktree ps
```

The registered repository has no default base ref in the local `orca repo show --repo name:local-writing-assistant` output. Keep passing `--base-branch origin/main` explicitly. The maintainer can set the default with `orca repo set-base-ref --repo name:local-writing-assistant --ref origin/main`.

Send follow-up work to the specific dispatch. Record the issue, branch, last pushed commit, PR and check results, and the next owner or action in the handoff. Update the GitHub issue or PR so it retains the status and evidence. The dispatched worker sends one `worker_done` to its coordinator, using its assigned handles and a three-sentence summary.

```sh
orca orchestration send --to dispatch:<dispatch_id> --type handoff \
  --subject '<handoff subject>' --body-file <file>
orca orchestration send --from <worker_handle> --type worker_done \
  --subject '<completion subject>' --body '<three-sentence summary>' \
  --task-id <task_id> --dispatch-id <dispatch_id> --outcome succeeded
```

Use `--outcome failed` when the worker could not complete the assignment. Include adverse check results in the report for completed work.

## Parallel checkout evidence

`git worktree list`, excerpt from the start of the run with paths replaced by placeholders:

```text
<orca-workspaces>/ai02-skills-adapters     827b7c9 [je-martinez/ai02-skills-adapters]
<orca-workspaces>/ai07-worktrees-handoffs  827b7c9 [je-martinez/ai07-worktrees-handoffs]
```

`orca worktree ps` showed both agents working in the same snapshot. Relevant lines, with handles and terminal previews omitted:

```text
ai07-worktrees-handoffs · local-writing-assistant · host=local · active 0m ago
agent codex working, 0m ago
branch refs/heads/je-martinez/ai07-worktrees-handoffs · issue #84

ai02-skills-adapters · local-writing-assistant · host=local · active 0m ago
agent claude working, 0m ago
branch refs/heads/je-martinez/ai02-skills-adapters · issue #79
```

After `git fetch origin`, #79 had pushed `bcef74b` ([PR #100](https://github.com/je-martinez/local-writing-assistant/pull/100)) and #84 had commit `327b3c9`. Relevant lines from `git worktree list`, with paths replaced by placeholders:

```text
<repo-root>                                827b7c9 [main]
<orca-workspaces>/ai02-skills-adapters     bcef74b [je-martinez/ai02-skills-adapters]
<orca-workspaces>/ai07-worktrees-handoffs  327b3c9 [je-martinez/ai07-worktrees-handoffs]
```

Updated `orca worktree ps` snapshot for the same two worktrees, with handles and terminal previews omitted:

```text
ai07-worktrees-handoffs · local-writing-assistant · host=local · active 0m ago
agent antigravity working, 0m ago
branch refs/heads/je-martinez/ai07-worktrees-handoffs · issue #84

ai02-skills-adapters · local-writing-assistant · host=local · active 10m ago
agent claude idle, 10m ago
branch refs/heads/je-martinez/ai02-skills-adapters · PR #100 open "feat: shared skills registry and agent adapters", checks success · issue #79
```

`git diff --name-only origin/main...origin/je-martinez/ai02-skills-adapters` (head `bcef74b`):

```text
.agents/skills/implement-issue/SKILL.md
.agents/skills/independent-review/SKILL.md
.claude/skills/implement-issue
.claude/skills/independent-review
AGENTS.md
docs/strategy/Agent-Strategy.md
vault/06-Conventions/Agent-Adapters.md
```

`git diff --name-only origin/main...HEAD` (branch `je-martinez/ai07-worktrees-handoffs`, commit `327b3c9`; unchanged file set after this update):

```text
vault/06-Conventions/Agent-Workflow.md
vault/12-DevOps/Worktrees-and-Handoffs.md
```

The two file lists do not overlap (0 shared paths). For future parallel waves, identify each pushed head with `gh pr list --head <branch>`, fetch it, and compare paths with `git diff --name-only origin/main...<branch>` before reviews start.

Earlier work also used separate worktrees for [PR #96](https://github.com/je-martinez/local-writing-assistant/pull/96), [PR #97](https://github.com/je-martinez/local-writing-assistant/pull/97), [PR #98](https://github.com/je-martinez/local-writing-assistant/pull/98), and [PR #99](https://github.com/je-martinez/local-writing-assistant/pull/99). Orca named worker branches `<github-user>/<name>`, observed as `je-martinez/…`. The hand-made branches for #96 and #97 used `docs/`.

## Synthetic cleanup test

```sh
orca worktree create --name ai07-cleanup-test --branch tmp/ai07-cleanup-test \
  --base-branch origin/main --no-parent --setup skip
git -C <orca-workspaces>/ai07-cleanup-test commit --allow-empty -m 'test: synthetic AI07 cleanup commit'
orca worktree rm --worktree branch:tmp/ai07-cleanup-test
```

The throwaway checkout was clean and held one unmerged synthetic commit (`1935780`) with no upstream or remote branch. The removal command exited 0 and printed `removed: true` without a warning. `git worktree list` no longer showed the checkout and `git branch --list tmp/ai07-cleanup-test` still showed the branch. The test branch was then deleted locally and was never pushed.

Before removing a real checkout, confirm its exact path and branch, check `git status --short`, and inspect `git log --oneline <base-ref>..<branch>` and the PR state. Keep the branch and checkout if ownership or preservation of work is unclear. Remove only a clean, handed-off checkout with `orca worktree rm --worktree branch:<branch>`. Use the normal merge and branch-retirement process for the branch. A successful checkout removal does not prove the branch is merged or pushed.

## Post-merge cleanup

Run this as the last part of every merge:

1. Release every retained worker on the PR's worktree, both author and reviewer, with `orca orchestration worker-release --dispatch <dispatch_id>`. `orca orchestration worker-list --run <run_id>` shows them as `terminalState=retained`.
2. Check the checkout. `git -C <path> status --porcelain` must be empty, and `git -C <path> rev-parse HEAD` must equal the merged PR's head (`gh pr view <n> --json headRefOid`). Squash merges leave the branch commits outside `main`, so `git log origin/main..<branch>` is not empty even when everything was merged: compare with the PR head instead.
3. Remove it with `orca worktree rm --worktree path:<path> --delete-branch`.
4. If the local branch remains, delete it with `git branch -D <branch>`, but only when its tip equals the merged PR head.
5. GitHub deletes the remote head branch on merge, because `delete_branch_on_merge` is on for this repository.

Keep the worktree, and say why on the issue, when its PR is still open, when it holds deliberately unpushed work, or when a reviewer still uses it.

Evidence (2026-12-10, M00): the maintainer pointed out stale workspaces, and the coordinator applied these steps to 13 worktrees. Eleven belonged to merged PRs #96–#104, #114 and #116, and two were finished review worktrees. Every checkout was clean, and every merged-PR checkout's HEAD matched its PR head. `orca worktree rm --delete-branch` removed all 13 checkouts. It also deleted the local branch for 9 of them; the other 4 branches stayed, for a reason not investigated. Step 4 deleted those 4, plus one branch left by an earlier removal without `--delete-branch`. Two worktrees were kept: #88's, which holds the local-only `.pen` sample, and the active Codex review worktree.

## Plain Git fallback

With supervised sessions, relay the spec and results manually and keep the claim and handoff in GitHub. Fetch `origin`, give each issue its own path and branch, and apply the same checkout checks before starting and removing it.

```sh
git worktree add -b <branch> <path> origin/main
git worktree remove <path>
```

## Benchmark scheduling

The coordinator assigns one hardware benchmark at a time per host. Before starting, the owner posts an issue comment with the host, expected window, and benchmark owner. The coordinator confirms the host is free of concurrent builds and inference and asks other workers on that host to pause those jobs for the window. The benchmark owner comments when the run finishes or is aborted. The coordinator then clears the next run or resumes the paused jobs.

## Limitations and next actions

- Worktrees isolate checkout files and share Git refs and host resources. Check scopes during dispatch and compare branch file lists again after changes, since later commits can introduce overlap.
- The cleanup test covers a clean checkout with one unpushed commit. Dirty checkouts, submodules, and archive hooks were outside the test.
- There are no benchmarks yet. Apply the issue-comment protocol to the first run and revisit a lock if manual scheduling proves insufficient.
- The author changed mid-task because Codex hit its usage limit; the task was retried on Antigravity with `orca orchestration worker-start --task <task_id> --retry-of <dispatch_id>`, which exercises the retry flow documented in [Agent workflow section 7](../06-Conventions/Agent-Workflow.md#7-blocking-cli-updates) with a usage limit as the cause.
- Claude Code independently reviews the evidence before the maintainer decides whether to merge. The maintainer owns any Orca default-base setting change.
