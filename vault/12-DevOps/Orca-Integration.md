# Orca integration pilot

- Date: 2026-12-10
- Issue: [#95](https://github.com/je-martinez/local-writing-assistant/issues/95)
- Environment: local macOS arm64, Orca 1.4.304 (desktop app and CLI, runtime ready), Git 2.54.0
- Pilot: M00 waves 1–3, coordinated by a Claude Code session through Orca orchestration run `run_02e044553f99`

The policy lives in the [Orca section of Agent-Strategy.md](../../docs/strategy/Agent-Strategy.md#orca--primary-agent-entry-point), the workflow in [Agent workflow](../06-Conventions/Agent-Workflow.md), and worktree mechanics in [Worktrees and handoffs](Worktrees-and-Handoffs.md). This note records what the pilot actually exercised.

## Installed versions

| Tool | Version | Notes |
| --- | --- | --- |
| Orca | 1.4.304 | Agents detected by `orca agent installed`: claude, codex, cursor, antigravity |
| Claude Code | 2.1.341, then 2.1.345 | Changed during the session |
| Codex CLI | 0.175.0, then 0.176.0 | Updated before the first Codex dispatch; `check_for_update_on_startup = false` in its user config |
| Cursor Agent | 2026.12.10-878bda3, then 2026.12.10-bbb5732 | Changed at about 16:34 CST although Orca launches it with `--disable-auto-update` |
| Antigravity CLI (`agy`) | 1.5.28 | Unchanged |

Record versions at each dispatch: two CLIs changed version within one working session.

## Setup

- **Repository:** the checkout is registered in Orca (`orca repo list`). No default base ref is set, so every worktree passes `--base-branch origin/main`. The maintainer can set it with `orca repo set-base-ref`.
- **Orca skills:** `orca-cli` and `orchestration` are installed per machine (`orca skills installed`) and are not vendored; see [Agent adapters](../06-Conventions/Agent-Adapters.md).
- **MCP servers:** none are configured at the Orca host level (`orca mcp list`). Each agent uses its own MCP configuration. Pencil MCP availability per agent is tracked in #88.

## Permissions

The maintainer kept Orca at full access (`agentPermissionDefault` and `nativeChatPermissionMode` set to `full-access`), recorded on [#95](https://github.com/je-martinez/local-writing-assistant/issues/95#issuecomment-7601615273). This supersedes #95's original "Manual" requirement. Process arguments of Orca-launched agents, observed on 2026-12-10:

| Agent | Launch flags |
| --- | --- |
| Claude Code | `--dangerously-skip-permissions` |
| Codex | `--dangerously-bypass-approvals-and-sandbox` |
| Cursor Agent | `--yolo --disable-auto-update` |
| Antigravity | `--dangerously-skip-permissions` |

Consequence: under this configuration, Codex's sandbox is bypassed too, not only its approvals. No vendor approval or sandbox control is active for Orca-launched agents. Only the hard limits in Agent-Strategy.md and each worker's spec constrain them. The coordinator session itself was started by the maintainer without bypass flags.

## Orchestration

Structured orchestration was available and used, not only the fallback. Commands exercised:

- `worker-start` for new top-level worktrees, with `--spec-file`, `--task-title`, `--base-branch` and `--agent`. Up to three starts ran in parallel from one shell.
- `orchestration send --to dispatch:<id>`, including `--interrupt`, for review findings, rebases and handoffs. `orchestration check` received `worker_done` and escalations.
- `worker-stop`, then `worker-start --task <task_id> --retry-of <dispatch_id> --worktree path:<checkout> --agent antigravity`, after Codex hit its usage limit. The retry kept the earlier commit in the same worktree.
- `worker-release` and `orca worktree rm --delete-branch` (no `--force`) for a finished read-only probe.

## Isolated tasks and compatibility

| Agent | Tasks run through Orca | Result |
| --- | --- | --- |
| Claude Code | Authored #99 (#78) and #100 (#79), and is authoring #88 part 1 | Works; follow-ups handled in the same worker |
| Codex | Reviewed #96, #97 and #99 (with follow-ups); authored #84's note until its usage limit | Works; reviews found real defects |
| Antigravity | Authored #98 (#76 part 1); completed #84 (#101) after the retry; is authoring #83 | Works |
| Cursor | Read-only probe; reviewed #100 and independently reran its own evidence; is authoring #82 | Works. Loads AGENTS.md natively; no Pencil MCP in its session |

Every task ran in its own Orca worktree linked to its issue (`orca worktree create --issue` or `orca worktree set --issue`). `orca worktree ps` showed concurrent agents on separate branches. Changed-file lists of parallel branches did not overlap; see [Worktrees and handoffs](Worktrees-and-Handoffs.md#parallel-checkout-evidence). Worker branches are named `<github-user>/<name>`.

## Independent review

Every merged pilot PR had a review from a vendor other than its author:

| PR | Author | Reviewer |
| --- | --- | --- |
| #96, #97 | Claude Code (coordinator) | Codex |
| #98 | Antigravity | Claude Code |
| #99 | Claude Code | Codex |
| #100 | Claude Code | Cursor (Codex was at its usage limit) |
| #101 | Codex, then Antigravity | Claude Code |

All agents share the maintainer's GitHub account, so reviews are comments, not approvals. Blocking findings were fixed and re-verified before merge. Merges ran only on the maintainer's explicit instruction for each PR. CodeRabbit is installed but skipped automatic reviews on this repository, which has fewer than 10 stars.

## Cleanup

- A clean, read-only probe worktree was removed with `orca worktree rm --delete-branch` and no `--force`.
- `orca worktree rm` without `--force` also removed a checkout holding an unpushed commit, with no warning. The branch survived. Check before removing; see [Worktrees and handoffs](Worktrees-and-Handoffs.md#synthetic-cleanup-test).

## Session recovery

- **Usage limit:** Codex stopped mid-task with an Orca escalation (`failureKind=usageLimitReached`, with the reset time). The task was retried on another agent in the same worktree without losing work.
- **CLI update prompts:** none appeared. The update-and-retry protocol (Agent-Workflow section 7) remains unexercised with an actual update prompt.
- **Coordinator restart:** recovering the coordinator after a restart (`orchestration run-use`) was not exercised.

## Fallback

If Orca orchestration is unavailable, use supervised sessions, one per issue, with plain Git worktrees (see [Worktrees and handoffs](Worktrees-and-Handoffs.md#plain-git-fallback)), and keep claims, reviews and status in GitHub.

## Limitations and next actions

- **Full access is an accepted risk, not a control.** It is global in Orca and bypasses Codex's sandbox. The ruleset requires 0 approvals, so the merge rule is policy only.
- **Pencil MCP and other projects:** with a URI that is not open in Pen, the MCP silently ran a call against the focused document of another project (read-only, no change). Design workers must confirm the exact URI with `get_app_state` before every call (#88).
- **Spec lesson:** a worker told to wait for another worker's push spent its usage polling. Coordinators sequence dependencies; workers never wait on other workers.
- **Headless exit codes:** outside Orca, `agy -p` exits 0 when it auto-denies a tool (#83). Any wrapper or future CI step must check the output, not only the exit code.
- **Not exercised:** a real CLI update prompt, coordinator recovery after a restart, Antigravity and Codex Pencil MCP (#88), and a Cursor run with its third-party setting off.
- **Maintainer options:** set the Orca default base ref; decide a branch naming convention; consider a separate bot identity so that GitHub can enforce reviews.
- **Untested:** the Codex usage limit made per-vendor capacity a scheduling constraint. Plan waves so that no single vendor is both the author and the reviewer bottleneck.
