# Multi-agent engineering

The maintainer owns decisions, scope, merge and releases. GitHub Issues are the execution source of truth. Start human-orchestrated, then scripts for semi-automation; defer autonomous orchestrator until evidence justifies it.

## Orca — primary agent entry point

Use Orca (<https://orca.dev/docs>) as the default local execution environment for Claude Code, Codex, Cursor CLI and Antigravity CLI, using authorized vendor accounts and installed versions. GitHub remains authoritative for task status, approved decisions and PRs. Orca is development tooling, not a runtime dependency of the writing assistant.

Prefer native per-issue worktrees, terminals, diff review and coordinator/worker handoffs to custom orchestration. Evaluate official CLI skills and MCP (<https://orca.dev/docs/cli/skills>) and structured orchestration (<https://orca.dev/docs/cli/orchestration>); experimental availability must be verified locally. If unavailable, use supervised parallel sessions and plain Git fallback. Keep project-specific scripts thin (#84).

Default: Settings → Agents → Agent Permissions set to Manual, vendor approval/sandbox controls preserved, no bypass flags. Orca documentation warns that default launches may bypass permissions; worktrees are not security sandboxes.

Permission bypass exception: Claude Code bypass permissions and Orca full access (`agentPermissionDefault`, `nativeChatPermissionMode`) may be used only after the maintainer answers three questions from the agent in the current session and approves all three. (1) Scope: which settings, agents and issues or worktrees are covered; Orca full access is global and also affects other repositories in Orca. (2) Risk: agents run commands without per-action approval, act with the maintainer's GitHub credentials and network access, and are not sandboxed by worktrees; inputs stay synthetic. (3) Duration: when access returns to Manual (end of the named tasks, session or milestone). Any other answer keeps Manual. An authorization does not carry over to another session or scope. The agent records date, scope and duration, without private details, in a comment on the affected issue. Only the maintainer changes Orca settings. Bypass never extends to merges, releases, pushes to main, credentials or private writing.

Do not enable bots, remote execution, autonomous merges or scheduled automation without separate maintainer approval. Use synthetic inputs only; never share private writing or credentials. Serialize hardware benchmarks and assign one owner per editable Pencil file; validate Pencil MCP from each selected agent (#88).

Setup and validation tracked by #95 (M00); no local installation or successful integration is claimed yet.

## Roles (proposed, flexible)

ChatGPT: strategic research, product planning, issue specifications and knowledge checkpoints.
Claude Code: Rust architecture, native Swift/FFI, accessibility, complex integrations and independent review of Codex work.
Codex: benchmarks, independent features, CI/CD, tests and review of Claude work.
Cursor: supervised interactive debugging and UI adjustments.
Antigravity: research, QA, documentation and design evaluation.
CodeRabbit: automated PR review, advisory alongside human review and CI.
Assignments are hypotheses, not measured vendor rankings; do not expose private subscription details.

## Workflow

Claim a ready issue; read AGENTS.md, relevant strategy, vault and acceptance criteria; check dependencies; plan; create a branch/worktree per issue; implement bounded scope; run tests; open PR with evidence, limitations, knowledge impact and issue link. Independent reviewer plus CodeRabbit where available; documented local validation until CI is configured (#14), then applicable CI gates; human merge. Update vault and handoff. Never run competing hardware benchmarks concurrently. Avoid concurrent edits to same files; coordinate contracts before parallel work.

## Shared context

AGENTS.md provides canonical instructions; SPEC.md is the product entry point. Planned CLAUDE.md and Cursor/Antigravity/Codex adapters will reference canonical rules rather than duplicate them. A shared SKILL.md registry is also planned, with progressive loading, versioned validation and sync only where needed; neither the adapters nor the registry is implemented yet (#79). Candidate skills: implement issue, independent review, Rust/FFI, macOS AX, Apple models, local inference, benchmark/evaluation, privacy/security, UI/accessibility, testing, ADR, CI/CD, release and vault update.

## Governance

Agents may read, create branches, implement scoped code, run tests and propose PRs. Human approval for architecture changes, public contracts, privacy/licensing, CI permissions, merge and releases. No secrets or captured writing to external agents; synthetic fixtures only. Track status in GitHub (Backlog/Ready/In Progress/In Review/QA/Done), agent/reviewer via labels or project fields if available. Track first-pass CI, review iterations, acceptance pass, interventions and regressions; avoid inventing productivity results.

Dependencies: #16, #65, agent coordination backlog. No vendor-specific workflow is installed yet.
