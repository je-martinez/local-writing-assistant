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
| Codex CLI | 0.175.0, then 0.176.0, then 0.177.0 | Updated to 0.176.0 before the first Codex dispatch. It changed to 0.177.0 by about 20:00 CST without any update run by a worker; the source was not recorded (#81). `check_for_update_on_startup = false` in its user config |
| Cursor Agent | 2026.12.10-878bda3, then 2026.12.10-bbb5732 | Changed at about 16:34 CST although Orca launches it with `--disable-auto-update` |
| Antigravity CLI (`agy`) | 1.5.28 | Unchanged |

Three CLIs changed version during the pilot: Codex was updated before its first dispatch and changed again later, and Claude Code and Cursor changed mid-session. Record versions at each dispatch.

## Setup

- **Repository:** the checkout is registered in Orca (`orca repo list`). No default base ref is set, so every worktree passes `--base-branch origin/main`. The maintainer can set it with `orca repo set-base-ref`.
- **Orca skills:** `orca-cli` and `orchestration` are installed per machine (`orca skills installed`) and are not vendored; see [Agent adapters](../06-Conventions/Agent-Adapters.md). The coordinator loaded and followed the orchestration guide (`orca skills get orchestration`). Workers used the worker commands their specs named (`worker_done`, `ask`). Whether each worker loaded the skill itself was not checked.
- **MCP servers:** `orca mcp list` reports no host-level servers. That shows configuration only; no MCP server was run through Orca. Each agent uses its own MCP configuration; see [Pencil MCP per agent](#pencil-mcp-per-agent).

## Permissions

The maintainer kept Orca at full access (`agentPermissionDefault` and `nativeChatPermissionMode` set to `full-access`), recorded on [#95](https://github.com/je-martinez/local-writing-assistant/issues/95#issuecomment-7601615273). This supersedes #95's original "Manual" requirement. Process arguments of Orca-launched agents, observed on 2026-12-10 and reproduced by the #102 reviewer:

| Agent | Launch flags | Vendor `--help` text | What it establishes | Not tested |
| --- | --- | --- | --- | --- |
| Claude Code | `--dangerously-skip-permissions` | "Bypass all permission checks." | Permission prompts are bypassed | Settings-level deny rules; Claude Code's optional sandbox |
| Codex | `--dangerously-bypass-approvals-and-sandbox` | "Skip all confirmation prompts and execute commands without sandboxing." | Approvals and the sandbox are both bypassed | None needed for this conclusion |
| Cursor Agent | `--yolo --disable-auto-update` | `--yolo` is an "Alias for --force", which forces "allow commands unless explicitly denied" | Commands run without prompts unless a deny rule matches | Project or user deny rules under `--yolo`; none are configured in the repository (#82) |
| Antigravity | `--dangerously-skip-permissions` | "Auto-approve all tool permission requests without prompting" | Tool permission prompts are auto-approved | Its separate `--sandbox` option is not passed; other controls untested |

So approval prompts are bypassed for all four agents, and Codex's sandbox is bypassed too. The pilot did not establish whether other controls still apply: deny lists, vendor or OS sandboxes not tied to these flags, or network restrictions. None were tested. The hard limits in Agent-Strategy.md and the worker specs are policy that agents are told to follow, not technical enforcement. Full access remains a standing, accepted risk under the maintainer's authorization. The maintainer started the coordinator session itself without bypass flags.

## Orchestration

Structured orchestration was available and used, not only the fallback. Commands exercised:

- `worker-start` for new top-level worktrees, with `--spec-file`, `--task-title`, `--base-branch` and `--agent`. Up to three starts ran in parallel from one shell.
- `orchestration send --to dispatch:<id>`, including `--interrupt`, for review findings, rebases and handoffs. `orchestration check` received `worker_done` and escalations.
- `worker-stop`, then `worker-start --environment local --task <task_id> --retry-of <dispatch_id> --worktree path:<checkout> --agent antigravity`, after Codex hit its usage limit. The retry kept the earlier commit in the same worktree.
- `worker-release` and `orca worktree rm --worktree <selector> --delete-branch` (no `--force`) for a finished read-only probe.

## Isolated tasks and compatibility

Snapshot as of 2026-12-10, 17:30 CST:

| Agent | Tasks run through Orca | Result |
| --- | --- | --- |
| Claude Code | Workers authored #99 (#78) and #100 (#79); a worker is authoring #88 part 1. The coordinator authored #96, #97 and this PR | Works; follow-ups handled in the same worker |
| Codex | Reviewed #96, #97, #99 and #102; authored #84's note until its usage limit; is authoring #81 | Works; reviews found real defects |
| Antigravity | Authored #98 (#76 part 1), completed #84 (#101) after the retry, and opened #104 (#83) | Works |
| Cursor | Read-only probe; reviewed #100 and reran its evidence; authored #103 (#82, merged) | Works. Loads AGENTS.md natively; no Pencil MCP in its session |

Each author task had its own Orca worktree linked to its issue with `--issue` or `orca worktree set --issue`. `orca worktree list` shows the links for #73, #76, #78, #79, #81, #82, #83, #84, #88 and #95. Review work was not split per issue:

- Codex reused one unlinked worktree for its reviews of #96, #97, #99 and #102.
- Cursor used one for #100.
- The coordinator reviewed in temporary detached checkouts.

The parallel-isolation evidence covers the #79 and #84 author checkouts: separate checkouts and no overlapping changed paths; see [Worktrees and handoffs](Worktrees-and-Handoffs.md#parallel-checkout-evidence). Observed branch prefixes: Orca-created worktrees got `<github-user>/<name>` branches, including this PR's. The coordinator's #96 and #97 used `docs/<name>` branches. There is no naming rule yet.

## Independent review

Every merged pilot PR had a review from a vendor other than its author:

| PR | Author | Reviewer | Review record |
| --- | --- | --- | --- |
| #96 | Claude Code (coordinator) | Codex | [Changes needed](https://github.com/je-martinez/local-writing-assistant/pull/96#pullrequestreview-6288959598) at `f0e88a9`. The author fixed it in `1f253f7`; no reviewer follow-up |
| #97 | Claude Code (coordinator) | Codex | [Changes needed](https://github.com/je-martinez/local-writing-assistant/pull/97#pullrequestreview-6288960517) at `f4ba73e`, then a [follow-up](https://github.com/je-martinez/local-writing-assistant/pull/97#pullrequestreview-6289004589) at `9b2d868` still asking for changes on merge delegation. The maintainer decided the rule, applied in `876ef5b`; no reviewer follow-up on that head |
| #98 | Antigravity | Claude Code | [Ready after a rebase](https://github.com/je-martinez/local-writing-assistant/pull/98#pullrequestreview-6288966944) at `7337947`; [follow-up ready](https://github.com/je-martinez/local-writing-assistant/pull/98#pullrequestreview-6289209188) at `9c91864` |
| #99 | Claude Code | Codex | [Changes needed](https://github.com/je-martinez/local-writing-assistant/pull/99#pullrequestreview-6289303571) at `20a2db4`; [follow-up ready](https://github.com/je-martinez/local-writing-assistant/pull/99#pullrequestreview-6289348072) at `eafeb71` |
| #100 | Claude Code | Cursor, because Codex was at its usage limit | [Ready, with one important item](https://github.com/je-martinez/local-writing-assistant/pull/100#pullrequestreview-6289759525) at `bcef74b`. The author fixed it in `622a33b`; no reviewer follow-up |
| #101 | Codex, then Antigravity | Claude Code | [Ready](https://github.com/je-martinez/local-writing-assistant/pull/101#pullrequestreview-6289761690) at `5d930ad` |

A reviewer re-verified the fixes only on #98 and #99. On #96 and #100 the author fixed the findings with no reviewer follow-up. On #97 the last reviewer verdict asked for changes, and the maintainer's decision resolved the point instead.

All agents share the maintainer's GitHub account, so reviews are comments, not approvals. The maintainer instructed each merge in the coordinator session; this is the coordinator's account. GitHub records only the merge state, and the #97 PR body records the instruction for #96. CodeRabbit is installed but skipped automatic reviews on this repository, which has fewer than 10 stars.

## Cleanup

- A clean, read-only probe worktree was removed with `orca worktree rm --worktree <selector> --delete-branch` and no `--force`.
- In the #84 synthetic cleanup test, `orca worktree rm` without `--force` also removed a checkout holding an unpushed commit, with no warning. The branch survived. Check before removing; see [Worktrees and handoffs](Worktrees-and-Handoffs.md#synthetic-cleanup-test).

## Session recovery

- **Usage limit:** Codex stopped mid-task with an Orca escalation (`failureKind=usageLimitReached`, with the reset time). The task was retried on another agent in the same worktree without losing work.
- **CLI update prompts:** none appeared. The update-and-retry protocol (Agent-Workflow section 7) remains unexercised with an actual update prompt.
- **Coordinator restart:** recovering the coordinator after a restart (`orchestration run-use`) was not exercised.

## Pencil MCP per agent

Snapshot as of 2026-12-10, 17:30 CST; the outcome stays open in #88:

| Agent | Observed | Source |
| --- | --- | --- |
| Claude Code | Pencil MCP connected in the #88 worker session (user-scope configuration). One read-only call ran against the wrong document; see [Limitations](#limitations-and-next-actions). No design was built yet | #88 worker report to the coordinator |
| Codex | `codex mcp list` lists a `pencil` server; no tool call made | #88 worker report |
| Antigravity | `agy mcp list` lists a `pencil` server; no tool call made | #88 worker report |
| Cursor | No Pencil MCP in the Orca-launched probe session | Cursor probe for this issue |

Two protocols are documented in [Agent workflow section 5](../06-Conventions/Agent-Workflow.md#5-conflict-handling) but were not exercised: hardware benchmarks run one at a time, and each editable `.pen` file has one owner. No benchmark ran in M00, and only one design worker has run so far. Both stay with the first run that needs them (#88 for `.pen` files).

## Fallback

If Orca orchestration is unavailable, use supervised sessions, one per issue, with plain Git worktrees (see [Worktrees and handoffs](Worktrees-and-Handoffs.md#plain-git-fallback)), and keep claims, reviews and status in GitHub.

## Limitations and next actions

- **Full access is an accepted risk, not a control.** It is global in Orca, bypasses approval prompts for all four agents, and bypasses Codex's sandbox. The ruleset requires 0 approvals, so the merge rule is policy only.
- **Pencil MCP and other projects:** with a URI that is not open in Pen, the MCP silently ran a call against the focused document of another project (read-only, no change). Design workers must confirm the exact URI with `get_app_state` before every call (#88).
- **Spec lesson:** a worker told to wait for another worker's push spent its usage polling. Coordinators sequence dependencies; workers never wait on other workers.
- **Headless exit codes:** outside Orca, `agy -p` exits 0 when it auto-denies a tool (#83). Any wrapper or future CI step must check the output, not only the exit code.
- **Not exercised:**
  - a real CLI update prompt
  - coordinator recovery after a restart
  - an MCP server run through Orca
  - Pencil MCP tool calls from Codex and Antigravity (#88)
  - deny rules under the bypass flags
  - benchmark serialization and exclusive `.pen` ownership
  - a Cursor run with its third-party setting off
- **Maintainer options:** set the Orca default base ref; decide a branch naming convention; consider a separate bot identity so that GitHub can enforce reviews.
- **Untested:** the Codex usage limit made per-vendor capacity a scheduling constraint. Plan waves so that no single vendor is both the author and the reviewer bottleneck.
