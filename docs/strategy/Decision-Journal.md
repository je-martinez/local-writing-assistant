# Strategic decision journal

Checkpoint 000 — 2026-12-10. Accepted entries reflect working agreements from planning; implementation remains pending. Proposed entries are not binding.

| ID | Decision | Status | Evidence / next step |
| --- | --- | --- | --- |
| SD01 | Rust-first portable core | ACCEPTED | #11–#13 |
| SD02 | Local-only inference and no automatic cloud fallback | ACCEPTED | #46–#49 |
| SD03 | macOS Apple Silicon first; English/Spanish initial scope | ACCEPTED | #2–#7 |
| SD04 | Desktop framework GPUI vs Tauri vs hybrid | VALIDATING | #1, #10; no selection |
| SD05 | Optional local Apple Foundation Models | ACCEPTED | #5, #23; provider PoC pending |
| SD06 | llama.cpp/GGUF and Harper candidates | VALIDATING | #6–#7 |
| SD07 | Model manager and task-aware router inspired by Fluid Voice | ACCEPTED | #20–#28 |
| SD08 | CodeRabbit and Dependabot with CI/CD | ACCEPTED | #14–#15, #58–#71; CodeRabbit skips auto-review (<10 stars, #96); CI pending |
| SD09 | Multi-agent workflow with human approval | ACCEPTED | #16, #65, #78–#87, #95; M00 workflow setup done (#78–#84, #95; PRs #97, #99–#104, #114–#116; cleanup PR #118 open); #16, #65, #85–#87 and M01 bots #105–#107 pending |
| SD10 | Strategic docs/Wiki mirror separate from engineering vault | ACCEPTED | #73–#77; #73 baseline reviewed (#96), #76 template (#98) and Checkpoint 001; #74, #75, #77 pending |
| SD11 | Windows/Linux expansion | PROPOSED | core portability now, UI later |
| SD12 | Specific model ranking, commercial/license policy and brand | PROPOSED | #9 and benchmark evidence required |
| SD13 | Orca as primary local agent execution environment (development tooling only) | ACCEPTED | #94; #95 pilot complete (#97, #102, [Orca integration](../../vault/12-DevOps/Orca-Integration.md)); standing full-access risk and explicit-instruction merge rule on #95; bots #105–#107 moved to M01 |
| SD14 | Versioned editable pen.dev (.pen) files as design source of truth | ACCEPTED | #94; maintainer decision 2026-12-11. Evidence: #88 (#117, #125, #126; [Pencil setup](../../vault/11-Design-System/Pencil-Setup.md)): Claude Code and Codex Pencil MCP edits saved and read back, maintainer reopen in Pen, clean independent merge, publication cleared with a narrow gitleaks exception for the fileToken UUID; #89 (#123, #127): Antigravity Pencil MCP edits to four concept files. Limits: one-page samples only; same-line conflicts and image assets untested; copied .pen files likely keep their fileToken (create new files blank in Pen); check Pencil MCP `--app desktop`. #90–#93 pending |

Repository is public. Public visibility is not itself an open-source license. Do not claim redistribution rights until reviewed. No implementation status inferred from this journal.
