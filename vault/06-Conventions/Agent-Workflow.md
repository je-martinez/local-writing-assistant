# Agent workflow

- Date: 2026-12-10
- Issue: [#78](https://github.com/je-martinez/local-writing-assistant/issues/78); base commit `061a188`
- Environment: Orca 1.4.304 with Claude Code 2.1.345, Codex (codex-cli 0.176.0) and Antigravity (agy 1.5.28)
- Status: proposed convention, adopted when the maintainer merges it

This note turns the [multi-agent strategy](../../docs/strategy/Agent-Strategy.md) into working steps. [AGENTS.md](../../AGENTS.md) stays the canonical rule set, and the permission policy is linked here, not repeated.

## 1. Claim and release

- **Claim** an issue with one comment before work starts. Name the author agent, the independent reviewer, the branch/worktree with its base commit, and the scope, including the files that will change:

  ```text
  Claimed for <milestone or wave> (maintainer-approved plan).

  - Author: <agent and version>, <Orca worker or supervised session>
  - Independent reviewer: <agent from another vendor>
  - Branch/worktree: `<branch>` (<Orca worktree or plain Git>), base `origin/main` @ `<commit>`
  - Scope: <deliverable and files that will change>; out of scope: <items>
  ```

  The pilot claims are partial evidence. [#73](https://github.com/je-martinez/local-writing-assistant/issues/73#issuecomment-7601099758) has all four fields, but its scope lists activities and its reviewer line mentions Manual permissions, which #97 superseded. [#76](https://github.com/je-martinez/local-writing-assistant/issues/76#issuecomment-7601636781) and [#78](https://github.com/je-martinez/local-writing-assistant/issues/78#issuecomment-7602163049) omit the branch/worktree and base.
- **Release or hand off** with a comment that gives the state (in progress, PR open or blocked), the branch and its last pushed commit, and the next step with its owner. A merged PR that closes the issue releases the claim. A partial PR (`Refs #76`) keeps the claim for the remaining part. Exercised so far: #96 closed #73 through "Closes #73", and #98 uses "Refs #76", so #76 stays open. Handoff comments exist on [#79](https://github.com/je-martinez/local-writing-assistant/issues/79#issuecomment-7603211539), [#84](https://github.com/je-martinez/local-writing-assistant/issues/84#issuecomment-7603211988) and [#88](https://github.com/je-martinez/local-writing-assistant/issues/88#issuecomment-7609079370) (after part 1, where a merged partial PR leaves the claim and workspace in place).
- **After merge:** the agent that executed the merge, on the maintainer's explicit instruction for that PR, also cleans up. First it checks what can be reclaimed: the PR is merged, the worktree is that PR's, and nothing local would be lost. Then it releases its settled workers and removes the worktree and local branch. It keeps a worktree that has an open PR, deliberate local-only work, an active reviewer or unclear ownership, and says why on the issue. Reviewers stay read-only and do not clean up. Steps and evidence: [Post-merge cleanup](../12-DevOps/Worktrees-and-Handoffs.md#post-merge-cleanup).
- **Stale claims:** a claim is stale when its worker stopped without `worker_done`, or when the issue, branch and PR show no activity for 7 days. Ask on the issue first. Only the claimant or the maintainer releases a claim. A new claimant says in its claim whether it continues the pushed branch or starts over.
- **Proposed labels**, to be created only after this note merges: `status:ready`, `status:in-progress`, `status:in-review`, and one label per author agent: `agent:claude-code`, `agent:codex`, `agent:cursor`, `agent:antigravity`. An open issue with no status label is Backlog, and a closed issue is Done. Labels mirror the claim comment, which stays the record.

## 2. Least privilege

Permissions follow the [Orca section of Agent-Strategy.md](../../docs/strategy/Agent-Strategy.md#orca--primary-agent-entry-point): the full-access Orca integration, its hard limits, and the three-question gate for widening it. Operationally:

- A worker edits only the files its spec allows. Anything else, including an out-of-scope fix it notices, goes to the coordinator with `orca orchestration ask`.
- A reviewer is read-only apart from posting review comments. It may fetch the branch, use a temporary checkout and run checks, but it never commits, pushes or edits the PR.
- Per-vendor guards (sandboxes, approval modes, project rules) are evaluated in #80–#83. #95 verifies which ones still apply under Orca full access.

## 3. Human approval gates

The maintainer approves architecture, public contracts, privacy, licensing, CI permissions, Orca settings, permission expansion (the three-question gate), releases and merges. Strategic changes are proposed as `docs/strategy/` PRs.

An agent merges a PR only when the maintainer explicitly tells it to merge that PR, after independent review ([amendment on #95](https://github.com/je-martinez/local-writing-assistant/issues/95#issuecomment-7602121885)). Agents never merge on their own initiative and never release. A reviewer's "ready for maintainer merge" is a recommendation, not an instruction.

## 4. Independent review

- The reviewer is from a different vendor than the author, and the claim names it.
- Every agent uses the maintainer's GitHub account, and GitHub does not let an author approve their own PR. Reviews are posted with `gh pr review <n> --comment --body-file <file>`, so they show as "Commented" and never as approvals. The first line names the reviewer agent and its version. The body gives a verdict, findings ranked Blocking, Important or Nit with file and line, and the commands run with their results.
- The author fixes findings in the same PR and records in the PR body which commit fixed which finding, or why a finding was not applied. The reviewer re-verifies blocking findings in a follow-up review before the PR goes to the maintainer.
- CodeRabbit is installed but skips automatic reviews because the repository has fewer than 10 stars ([comment on PR #96](https://github.com/je-martinez/local-writing-assistant/pull/96#issuecomment-7601144506)). It does not count as a review until #15 resolves this.

## 5. Conflict handling

- One issue per branch/worktree.
- Shared contracts have one owner at a time, named in the claim: AGENTS.md, any file in `docs/strategy/` being edited, and each editable `.pen` file. Other agents wait, or the coordinator sequences the work.
- When PRs overlap, the earlier one merges first. The author of the later PR rebases on main, resolves the conflicts and reruns the checks, and the reviewer confirms the rebase.
- Hardware benchmarks run one at a time. The coordinator does not start a benchmark while another is running.

## 6. Coordinator and worker roles

See [Worktrees and handoffs](../12-DevOps/Worktrees-and-Handoffs.md) for Orca commands, cleanup behavior, and benchmark scheduling.

With [Orca orchestration](https://orca.dev/docs/cli/orchestration):

- The **coordinator** turns the maintainer's approved plan into self-contained specs: the issue, allowed files, constraints, checks to run and the deliverable. It starts each worker with `orca orchestration worker-start --spec-file <file> --agent <agent>`, sends follow-ups such as review findings or a rebase request with `orca orchestration send --to dispatch:<dispatch_id>`, and reports results to the maintainer.
- A **worker** does only its spec. It asks with `orca orchestration ask` when it needs a decision and finishes with exactly one `worker_done`: what it did, what it found and what is left, with the PR URL and check results.
- GitHub stays the record. Claims, reviews and decisions go on the issue or PR, not only in Orca mail.
- **Fallback:** if orchestration is unavailable, the maintainer runs supervised sessions, one per agent and issue, relays specs and results by hand, and uses plain Git with one `git worktree add` per issue. Every other rule in this note still applies.
- **Observation, no convention chosen:** the Orca worktrees for #98 and #99 have `je-martinez/` branch heads, and #96 and #97 have `docs/` heads. The naming rule is left to #95 and #84.

## 7. Blocking CLI updates

If an update prompt blocks a Codex, Cursor or Antigravity worker, the coordinator does not answer the prompt or retry blindly. It reads the output with `orca orchestration worker-read --dispatch <dispatch_id>` and tells the maintainer the agent, its version and the prompt. The maintainer runs `codex update`, `cursor-agent update` or `agy update`. The coordinator then retries with `orca orchestration worker-start --task <task_id> --retry-of <dispatch_id>`, which reuses the failed dispatch's workspace and agent by default, and records the before and after versions on #95. This procedure has not been exercised yet.

## 8. Verification and limitations

Before a PR goes to the maintainer, the reviewer or coordinator runs these steps:

1. **Claim against PR:** compare the claim's branch, base and file scope with `gh pr view <n> --json headRefName,headRefOid,baseRefOid,files`.
2. **Review:** with `gh api repos/je-martinez/local-writing-assistant/pulls/<n>/reviews`, confirm that a review from another vendor exists. Every blocking finding needs a follow-up review on a later commit that verifies it.
3. **Checks:** record each check's result and limitations against the reviewed commit SHA. The reviewer says whether it reran the checks or is reporting the author's results.

Exercised in the first M00 run:

| Practice | Evidence |
| --- | --- |
| Claim with author, reviewer, branch and scope | Partial: claims on #73, #76 and #78 (see section 1) |
| Cross-vendor review posted as a comment | Codex on Claude Code: [#96](https://github.com/je-martinez/local-writing-assistant/pull/96#pullrequestreview-6288959598), [#97](https://github.com/je-martinez/local-writing-assistant/pull/97#pullrequestreview-6288960517). Claude Code on Antigravity: [#98](https://github.com/je-martinez/local-writing-assistant/pull/98#pullrequestreview-6288966944) |
| Findings fixed by the author, re-verified by the reviewer | [#97 follow-up](https://github.com/je-martinez/local-writing-assistant/pull/97#pullrequestreview-6289004589), [#98 follow-up](https://github.com/je-martinez/local-writing-assistant/pull/98#pullrequestreview-6289209188) |
| Later PR rebased after an earlier merge | #97 and #98 rebased on #96, confirmed in both follow-up reviews |
| Worker kept to its allowed files | Scope check in the first #98 review |
| Agent merge on explicit instruction | #96, as recorded in the [#97 PR body](https://github.com/je-martinez/local-writing-assistant/pull/97) |
| Orca workers from three vendors | Antigravity authored #98; Codex reviewed #96 and #97 via Orca; Claude Code authored this PR as a worker |
| Local documentation checks | markdownlint, lychee and gitleaks results in each PR body and review of #96–#98 |

The #98 follow-up review reports the author's check results and says it did not rerun them. The #97 follow-up verified the original fixes and flagged a deviation in the merge rule. The [amendment on #95](https://github.com/je-martinez/local-writing-assistant/issues/95#issuecomment-7602121885) and commit `876ef5b` on #97 resolved it.

Not yet verified:

- Cursor as an Orca worker: not run.
- The #95 pilot: Orca setup, the full-access configuration and the vendor controls that still apply.
- Labels: proposed only.
- CI (#14): all checks are local. An active ruleset gates `main`: it requires a pull request, resolved review threads and linear history, and it blocks force pushes and deletion. It has no required CI status checks and requires 0 approving reviews, so independent review and the maintainer's explicit merge instruction are policy.
- Stale-claim handling and the CLI update procedure: not exercised; #95 has no recorded versions yet. No benchmarks or `.pen` files exist yet.

Next actions: create the labels after this note merges, add #95 pilot results, and revise sections 4 and 8 when #14 or #15 changes the review gates.
