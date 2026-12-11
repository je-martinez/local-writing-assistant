# Multi-agent engineering

The maintainer owns decisions, scope, merge and releases. GitHub Issues are the execution source of truth. Start human-orchestrated, then scripts for semi-automation; defer autonomous orchestrator until evidence justifies it.

## Orca — primary agent entry point

Use Orca (<https://orca.dev/docs>) as the default local execution environment for Claude Code, Codex, Cursor CLI and Antigravity CLI, using authorized vendor accounts and installed versions. GitHub remains authoritative for task status, approved decisions and PRs. Orca is development tooling, not a runtime dependency of the writing assistant.

Prefer native per-issue worktrees, terminals, diff review and coordinator/worker handoffs to custom orchestration. Evaluate official CLI skills and MCP (<https://orca.dev/docs/cli/skills>) and structured orchestration (<https://orca.dev/docs/cli/orchestration>); experimental availability must be verified locally. If unavailable, use supervised parallel sessions and plain Git fallback. Keep project-specific scripts thin (#84).

Current integration (maintainer decision, 2026-12-10): Orca runs agents with full access (`agentPermissionDefault` and `nativeChatPermissionMode` set to `full-access`), so agents launched through Orca run commands without per-action approval. This is a standing configuration with no end date; it stays until the maintainer changes it in Orca settings. Authorization record: [#95 comment](https://github.com/je-martinez/local-writing-assistant/issues/95#issuecomment-7601615273). The #95 pilot verifies this configuration and the vendor controls that still apply.

> Note: full access is a deliberate, accepted risk, not a safety control. Orca's setting is global and also affects other repositories registered in Orca. Worktrees isolate checkouts but are not security sandboxes. Agents act with the maintainer's GitHub credentials and network access, and the `main` ruleset requires a pull request but 0 approvals, so the merge rule below is policy, not enforcement.

Hard limits under any permission mode: synthetic inputs only; no releases and no pushes to main. An agent merges a PR only when the maintainer explicitly tells it to merge that PR ([amendment on #95](https://github.com/je-martinez/local-writing-assistant/issues/95#issuecomment-7602121885)); the independent review required by AGENTS.md comes first, and agents never merge on their own initiative. Agents may use the existing authenticated GitHub session for authorized work, but never read, print, copy or transfer credential values, and AGENTS.md rules on captured writing, prompts, secrets and private data still apply. Only the maintainer changes Orca settings; agents never edit Orca's settings storage.

Widening the bypass beyond the current integration, such as Claude Code bypass permissions outside Orca or a new agent, requires a three-question gate in the current session: (1) scope: which settings, agents and issues or worktrees; (2) risk: the note above, acknowledged; (3) duration: when the expansion ends. The maintainer must approve all three. If any answer is missing or negative, the agent does not start the proposed expansion and continues only within the current integration, or in a Manual setup the maintainer provides. When an expansion ends, access returns to the current integration. The agent records date, scope, risk acknowledgment and duration, without private details, in a comment on the affected issue. Reducing access needs no gate.

Do not enable bots, remote execution or scheduled automation without separate maintainer approval. Autonomous merges and releases are never allowed. Use synthetic inputs only; never share private writing or credentials. Serialize hardware benchmarks and assign one owner per editable Pencil file; validate Pencil MCP from each selected agent (#88).

Setup and pilot evidence: [Orca integration](../../vault/12-DevOps/Orca-Integration.md) (#95), covering versions, launch flags, orchestration, review, cleanup and recovery during M00.

## Roles (proposed, flexible)

ChatGPT: strategic research, product planning, issue specifications and knowledge checkpoints.
Claude Code: Rust architecture, native Swift/FFI, accessibility, complex integrations and independent review of Codex work.
Codex: benchmarks, independent features, CI/CD, tests and review of Claude work.
Cursor: supervised interactive debugging and UI adjustments.
Antigravity: research, QA, documentation and design evaluation.
CodeRabbit: automated PR review, advisory alongside human review and CI.
Assignments are hypotheses, not measured vendor rankings; do not expose private subscription details.

## Workflow

Claim a ready issue; read AGENTS.md, relevant strategy, vault and acceptance criteria; check dependencies; plan; create a branch/worktree per issue; implement bounded scope; run tests; open PR with evidence, limitations, knowledge impact and issue link. Independent reviewer plus CodeRabbit where available; documented local validation until CI is configured (#14), then applicable CI gates; human merge, or an agent merge on the maintainer's explicit instruction for that PR. Update vault and handoff. Never run competing hardware benchmarks concurrently. Avoid concurrent edits to same files; coordinate contracts before parallel work. The operational protocol for claims, review, conflicts and Orca roles is in [Agent workflow](../../vault/06-Conventions/Agent-Workflow.md).

## Shared context

AGENTS.md provides canonical instructions; SPEC.md is the product entry point. Claude Code, Codex, Cursor and Antigravity read AGENTS.md natively at their installed versions, so the repository has no CLAUDE.md, GEMINI.md or Cursor rules file. The shared skills registry is `.agents/skills/<name>/SKILL.md`, with name and description frontmatter for progressive loading. Codex and Antigravity read it directly. Cursor's installed bundle lists it as a native location, but Cursor's third-party setting is on for this machine, and both recorded runs (the #79 evidence and its independent review) resolved the skills through `.claude/skills/`, so Cursor's direct path has not been exercised. Claude Code reads the registry through per-skill symlinks in `.claude/skills/`, its only adapter. Conventions, evidence, the sync check and limitations are in [Agent adapters](../../vault/06-Conventions/Agent-Adapters.md) (#79). Registered skills: implement issue and independent review. Candidate skills: Rust/FFI, macOS AX, Apple models, local inference, benchmark/evaluation, privacy/security, UI/accessibility, testing, ADR, CI/CD, release and vault update.

## Governance

Agents may read, create branches, implement scoped code, run tests and propose PRs. Human approval for architecture changes, public contracts, privacy/licensing, CI permissions, merge and releases; agents execute a merge only on the maintainer's explicit instruction for that PR, and never a release. No secrets or captured writing to external agents; synthetic fixtures only. Track status in GitHub (Backlog/Ready/In Progress/In Review/QA/Done), agent/reviewer via labels or project fields if available. Track first-pass CI, review iterations, acceptance pass, interventions and regressions; avoid inventing productivity results.

Dependencies: #16, #65, agent coordination backlog. No vendor-specific workflow is installed yet.
