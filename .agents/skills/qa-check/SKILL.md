---
name: qa-check
description: Verify a deliverable, documentation change or pull request against its GitHub issue acceptance criteria, run or record checks, and produce an evidence handoff. Use when performing QA checks, validating documentation or issue deliverables, or preparing a verification handoff before maintainer review.
---

# QA check and evidence handoff

[AGENTS.md](../../../AGENTS.md) holds the rules and [Agent workflow](../../../vault/06-Conventions/Agent-Workflow.md) the protocol. This skill is an index into them, not a copy; where they differ, they win.

1. Read the target issue with `gh issue view <n>` (including any phased scope in its claim comment) and inspect the deliverable or pull request without editing tracked files ("Least privilege"). Use a throwaway checkout if local checks need isolation.
2. Check each acceptance criterion, requirement and allowed file path against the deliverable, covering documentation structure, links, consistency with `docs/strategy/` or `vault/` conventions and public-safety rules (no private data, credentials, local paths or unverified claims).
3. Run the applicable local checks from the repository root (such as Markdown lint, link check, secret scan, adapter sync check, `git diff --check` or test/build commands) against the checked commit SHA. Record exact commands, observed outputs, skipped checks and limitations; if a check was not rerun, state explicitly that you are reporting the author's result.
4. Prepare the evidence handoff in the three-part structure of [Agent workflow, section 8](../../../vault/06-Conventions/Agent-Workflow.md#8-verification-and-limitations):
   - **Claim against PR or deliverable:** branch, base commit, head commit SHA and changed or inspected files compared with the issue claim and acceptance criteria (pass, partial, fail or open per criterion).
   - **Review status:** cross-vendor review presence and follow-up verification of any blocking findings (or note explicitly when checking pre-PR or a standalone deliverable).
   - **Checks and limitations:** each check's command, result against the checked SHA, whether rerun or author-reported, plus limitations and next actions.
5. Deliver the handoff to the requested target (PR comment/review, issue comment, vault note or coordinator report) using `--body-file` for GitHub commands; never post synthetic QA test output to live GitHub issues or merge on your own initiative ("Human approval gates").
