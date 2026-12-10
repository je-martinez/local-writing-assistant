---
name: independent-review
description: Review another agent's pull request in this repository as the independent reviewer from a different vendor. Use when asked to review a PR, re-verify fixed findings, or check a PR against its issue and claim.
---

# Independent review

[AGENTS.md](../../../AGENTS.md) holds the rules and [Agent workflow](../../../vault/06-Conventions/Agent-Workflow.md) the protocol. This skill is an index into them, not a copy; where they differ, they win.

1. Confirm the claim names you as reviewer and that your vendor differs from the author's (Agent workflow, "Independent review").
2. Stay read-only as "Least privilege" describes: fetch the branch or use a temporary checkout.
3. Compare the claim with the pull request and the diff with the issue's acceptance criteria and allowed files ("Verification and limitations", step 1).
4. Rerun the checks the pull request reports, or say that you report the author's results.
5. Post the review in the form "Independent review" gives, with `--body-file`.
6. Re-verify blocking findings in a follow-up review on the fixing commit. Your verdict is a recommendation; "Human approval gates" decides the merge.
