---
name: research
description: Produce a public-safe research brief or technical documentation update for this repository, separating validated findings from hypotheses and citing sources. Use when investigating options, comparing dependencies or tooling, or drafting documentation and research evidence notes.
---

# Research and documentation

[AGENTS.md](../../../AGENTS.md) holds the rules and [Agent workflow](../../../vault/06-Conventions/Agent-Workflow.md) the protocol. This skill is an index into them, not a copy; where they differ, they win.

1. Read the scoped issue with `gh issue view <n>`, [SPEC.md](../../../SPEC.md), [docs/strategy/Home.md](../../../docs/strategy/Home.md) and relevant vault notes so findings extend rather than duplicate existing work.
2. Keep inputs and outputs public-safe: synthetic fixtures and concise summaries only, with no captured user writing, credentials, local paths, private details or raw transcripts.
3. Cite primary sources for every claim (files, commits, tool versions, commands or official URLs) and review licenses before recommending external dependencies or services.
4. Separate validated findings (directly observed or tested) from hypotheses, open questions and explicit non-claims; record verification steps and limitations.
5. Place results in the right source of truth (see [Knowledge governance](../../../docs/strategy/Knowledge-Management.md)): post scoping answers as a GitHub issue comment, record versioned engineering evidence in `vault/07-Research-Results/` following [vault/README.md](../../../vault/README.md), or propose strategic documentation changes via a `docs/strategy/` pull request without silently rewriting accepted goals.
6. Run the applicable documentation checks AGENTS.md requires (Markdown lint, link check and secret scan) before opening or updating a pull request, and hand off for independent review and maintainer approval.
