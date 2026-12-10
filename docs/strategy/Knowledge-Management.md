# Knowledge governance

## Sources of truth

ChatGPT Project: discovery and discussion, not permanent authority.
docs/strategy/: canonical public-safe product strategy, roadmap intent, conceptual alternatives and approved strategic decisions.
GitHub Wiki: planned read-only mirror of strategic docs, never independent editing source.
vault/: engineering evidence authored through IDE/coding agents: ADRs, contracts, modules, actual benchmarks, conventions, security, troubleshooting, technical debt and handoffs.
GitHub Issues/PRs: execution status, scoped requirements and review evidence. Code: actual behavior.

## Knowledge Checkpoint

At the end of meaningful planning sessions, record discoveries, approved decisions, open questions, changed/superseded decisions, action items, risks and document updates. Summarize rather than transcribe. Link issue IDs and evidence. Review before merging strategic changes. Keep personal information, credentials, private business details and raw user writing out of public docs. No guarantee of automatic capture of future conversations; request a checkpoint explicitly. Follow [Checkpoint Template](Checkpoint-Template.md) for the repeatable workflow, section structure, decision-journal promotion rules and verification record.

## Decision lifecycle

PROPOSED -> RESEARCHING -> VALIDATING -> ACCEPTED -> IMPLEMENTED; alternatives REJECTED or SUPERSEDED. Acceptance needs explicit maintainer agreement; implementation needs test evidence. Strategic journal links engineering ADRs; avoid duplicating ADR content. Record alternatives, rationale, consequences, evidence and superseding decision.

## Wiki as Code

Publish docs/strategy/ to GitHub Wiki only from reviewed main changes. Validate links and page naming, preserve history, use least-privilege credentials, test dry run and prevent accidental deletion or fork write access. GitHub Wiki is a separate Git repository; initialization and token permissions need validation. If unavailable, canonical Markdown remains usable. No bidirectional sync.

## Knowledge impact gate

Every PR marks whether vault, ADR, benchmark, business rules, strategic docs or handoff need updates; justify no impact. Agents propose strategic changes rather than silently rewriting goals. Vault notes are versioned with code, evidence and dates. Use relative links and stable IDs. Review stale references periodically. #16 and #65 already cover general documentation/contributor workflow; extend rather than duplicate.
