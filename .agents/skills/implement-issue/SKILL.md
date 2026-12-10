---
name: implement-issue
description: Implement one scoped GitHub issue of this repository as its author agent, from claim to pull request. Use when asked to implement, fix or deliver a numbered issue, or when an Orca worker spec names an issue to implement.
---

# Implement an issue

[AGENTS.md](../../../AGENTS.md) holds the rules and [Agent workflow](../../../vault/06-Conventions/Agent-Workflow.md) the protocol. This skill is an index into them, not a copy; where they differ, they win.

1. Read the issue with `gh issue view <n>`, its dependencies, and the neighbouring issues whose scope you must not take.
2. Read what AGENTS.md lists before implementation: SPEC.md, the strategy pages and the relevant vault notes.
3. Check the claim: Agent workflow, "Claim and release". Work only on the claimed branch/worktree and edit only the files the claim or worker spec allows. Ask the coordinator about anything else ("Least privilege").
4. Implement the smallest change that meets the acceptance criteria.
5. Run and report the checks AGENTS.md requires, with exact commands, results, skipped checks and limitations.
6. Record engineering evidence in the vault when the issue produces it, in the note format [vault/README.md](../../../vault/README.md) gives.
7. Open the pull request with the contents AGENTS.md lists. Write the body to a file and pass it with `--body-file`.
8. Hand off to the independent reviewer named in the claim (Agent workflow, "Independent review"). Merges and releases follow "Human approval gates".
