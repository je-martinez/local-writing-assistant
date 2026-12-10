# Roadmap and risk register

Initial backlog at checkpoint start: 71 created issues (not implemented). GitHub Issues is authoritative for live status. Knowledge, agent and design tasks were added later (#73–#95) and are tracked by milestone; do not infer completion from issue creation.

| Phase | Issues | Outcome |
| --- | --- | --- |
| Bootstrap (M00) | #73, #76, #78–#84, #88, #95 | Knowledge baseline, agent workflow, Orca and pen.dev tooling |
| Research | #1–#10 | Evidence, architecture ADR |
| Core | #11–#19 | Portable domain/provider contracts, CI |
| Model management | #20–#28 | Registry, download, Apple/GGUF, routing |
| Writing | #29–#36 | Rules, contextual edits, evaluation |
| Desktop | #37–#45 | Resident shell, overlays, safe apply, editor |
| Privacy/quality | #46–#51 | Local-only, sensitive exclusions, security |
| Distribution | #52–#57 | Packaging, signing, beta readiness |
| Automation | #58–#71 | Dependabot, security, CI/CD, releases |

## Execution

Bootstrap documentation and minimal research harness before final UI choice; do not bypass existing dependency requirements for production architecture. Run #1–#9 independent research in isolated worktrees; #10 consolidates. Advance lightweight CI/review setup as prerequisites allow (#14, #15, #58–#65). MVP first; Windows/Linux UI, autocomplete and advanced writing deferred until validated. Release requires human approval.

## Risks

- AX support and geometry differ by editor; mitigate with compatibility matrix and safe fallback.
- GPUI maturity vs Tauri memory/overlay overhead; benchmark before selection.
- Apple model availability/OS changes and generation constraints; runtime checks and local alternatives.
- Spanish quality and meaning preservation; curated evaluation and minimal diffs.
- Model memory/energy/latency; hardware-aware budgets and scheduling.
- License/redistribution and public repository disclosures; audit and approved license before distribution.
- CI credentials and fork security; trusted release separation.
- Agent conflicting changes or context drift; worktrees, issue ownership, independent review and checkpoints.
- Wiki synchronization credentials and stale copies; canonical docs in main, one-way publication with explicit permissions.
- Offline plagiarism/AI detection limitations; no unsupported claims.

No benchmarks, production compatibility or completed releases established at this checkpoint.
