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

The agent that executed the merge, on the maintainer's explicit instruction for that PR, runs this. That is normally the coordinator. Reviewers stay read-only.

**Preflight: change nothing yet.** If any check fails, keep the worktree, its branch and its workers, and say why on the issue.

1. The PR is merged. Note its head branch and head commit from `gh pr view <n> --json state,headRefName,headRefOid`.
2. The worktree is that PR's: `git -C <path> branch --show-current` prints the PR's head branch.
3. No keep condition applies. Keep the worktree if another open PR uses it, it holds deliberate local-only work, a reviewer still uses it, or ownership is unclear.
4. Nothing local would be lost. Two checks:
   - `git -C <path> rev-parse HEAD` equals the PR's head commit. Squash merges leave the branch commits outside `main`, so `git log origin/main..<branch>` is not empty even when everything was merged: compare with the PR head instead.
   - `git -C <path> status --porcelain --untracked-files=all --ignored` prints nothing. Plain `--porcelain` omits ignored files.
5. Identify the dispatches to release in `orca orchestration worker-list --run <run_id>`: the settled ones the coordinator started on that worktree. Skip any already shown as `terminalState=released`.
6. No other session would be stopped. `orca worktree rm` stops every terminal and agent session in the workspace, including native Orca chats, which `orca terminal list` does not show. Check both `orca terminal list --worktree path:<path>` and `orca agent list --worktree path:<path> --json` on the same host. Together they must show only the sessions of the dispatches from step 5, matched by terminal or session ID. Keep the workspace if they show any other session, such as a live author follow-up, an unrelated agent or chat, or a terminal the maintainer kept. Also keep it if either list fails or ownership is unclear.

**Cleanup**, once preflight passes:

1. Release each identified dispatch with `orca orchestration worker-release --dispatch <dispatch_id>`. Continue if the result reports `state=released`, or `already_released` because Orca auto-released it after preflight. Stop on `retained`, `release_pending` or any other state; these can still exit 0.
2. Run both lists from preflight step 6 again just before removal, and keep the workspace if any session has appeared since preflight. Then remove the checkout with `orca worktree rm --worktree path:<path> --delete-branch`, without `--force`, and check that it prints `removed: true`.
3. If the PR's head branch still exists locally, check again that its tip equals the PR's head commit, then run `git branch -D <head-branch>`. Never delete another branch only because its tip matches.
4. Automatic deletion of head branches on merge is enabled for this repository (`delete_branch_on_merge`), but repository rules can prevent it. For a same-repository PR (`gh pr view <n> --json isCrossRepository` is `false`), check `git ls-remote --heads origin <head-branch>` and report any survivor instead of deleting it. A fork PR's branch lives in the fork and follows the fork's setting.

**Standalone review worktrees** have no PR head of their own. Retire one when its review is posted and no follow-up is pending, its branch has no commits beyond the base it was created from, and the full status check in preflight step 4 prints nothing. Preflight steps 5 and 6 and both cleanup checks also apply.

Evidence: the coordinator's run on 2026-12-10, during M00, after the maintainer pointed out stale workspaces. That run removed 11 worktrees of merged PRs (#96–#104, #114 and #116) and 2 finished review worktrees. These counts come from that run's output.

- **Merged-PR worktrees:** each was clean under plain `--porcelain`, which does not cover ignored files, and each HEAD matched its PR head.
- **Review worktrees:** they had no commits beyond `origin/main`.
- **Branches:** `orca worktree rm --delete-branch` removed all 13 checkouts and deleted 9 of their local branches. The other 4 remained, for a reason not investigated, and the coordinator deleted them with `git branch -D` after the tip check. It also deleted one branch left by an earlier removal without `--delete-branch`.
- **Kept:** #88's worktree, which holds the local-only `.pen` sample, and the active Codex review worktree.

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
