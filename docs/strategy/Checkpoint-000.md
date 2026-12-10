# Knowledge Checkpoint 000 — Project Genesis

Date: 2026-12-10. Scope: consolidated planning through this session, not raw transcripts.

## Discoveries

Hybrid rules + local LLM approach; Apple Foundation Models as system-managed local option; GGUF registry and task router; GPUI and native overlays as alternatives to Tauri; AX and browser-specific limitations; versioned knowledge and multi-agent development.

## Decisions

See [Decision Journal](Decision-Journal.md). Local-first Rust core, macOS first, optional Apple provider, model manager, CodeRabbit/Dependabot, human-supervised agents and strategic docs separated from engineering vault.

## Open questions

Desktop framework, actual model quality and Spanish engine, AX compatibility and safe replacement, Swift bridge performance, license/branding, Wiki publication permissions, agent tooling configuration, release credentials.

## Changed decisions

Initial Tauri preference became an evidence-driven comparison (GPUI/Tauri/hybrid). Apple provider added to MVP candidate architecture. Automation added as a distinct backlog phase. GitHub Wiki is intended to become a published mirror of docs/strategy/, not independent canonical storage; publication and synchronization are pending (#74).

## Action items

Complete research #1–#10, establish docs and core #11–#19, implement automation #58–#71 as prerequisites allow; add scoped knowledge and agent tasks without duplicating #16/#65. Review this checkpoint via PR before adoption.

## Risks and documentation

See [Roadmap](Roadmap.md), [Knowledge Governance](Knowledge-Management.md), and [Home](Home.md). No production tests or tools installed by this checkpoint. Public-safe summaries only; no private conversation archive.

## Baseline review (#73)

Reviewed 2026-12-10 against main at c6bd84d (includes #72 and #94). Adoption happens when the maintainer merges the #73 pull request; until then this baseline is not approved.

Verification, run from the repository root:

- `npx markdownlint-cli2@0.24.2 "**/*.md"`: 0 issues after formatting-only normalization. Config in `.markdownlint-cli2.jsonc` disables line length only.
- `lychee --offline --include-fragments "**/*.md"` (lychee 0.24.2): 24 unique local links OK, 0 errors. 11 external URLs were excluded, not fetched.
- `gitleaks git --redact .` (gitleaks 8.30.1): no leaks in history. A manual search for email addresses, local paths and credentials in Markdown found none.
- Decision states: SD01–SD10 and SD12 reference open tracking issues; SD11 (PROPOSED) has no tracking issue yet; SD13 (Orca) and SD14 (pen.dev) cite merged PR #94 as their source and open issues (#95, #88–#93) for pending work. No entry claims implementation. SD09 and SD10 now point to the issues created after this checkpoint.

Limitations: external links were not checked; CI is not configured (#14), so these are local results; decision states were checked against issue titles and strategy text, not implementation evidence, because none exists yet. The action item to add scoped knowledge and agent tasks is covered by #73–#95.
