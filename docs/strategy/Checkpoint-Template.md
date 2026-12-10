# Knowledge Checkpoint — Workflow and template

Repeatable workflow and template for consolidating strategic planning sessions into `docs/strategy/Checkpoint-NNN.md` files (following [Checkpoint 000](Checkpoint-000.md)). See [Knowledge Governance](Knowledge-Management.md) for repository-wide sources of truth and [Decision Journal](Decision-Journal.md) for canonical decision status.

## Workflow

### When to run a checkpoint

Run a checkpoint explicitly at the end of meaningful planning sessions, at milestone close, or after a strategic or architectural shift that updates product scope, priorities, or open decisions. Do not rely on automatic capture of future conversations or tool sessions; trigger consolidation deliberately and reference the issues, PRs, or milestone covered. Create the next sequential file (`docs/strategy/Checkpoint-NNN.md`, zero-padded to three digits) and link it from [Home](Home.md) in the same PR.

### Public-safe rules

Checkpoints live in a public repository and must contain concise summaries only, never raw conversation transcripts, chat exports, or terminal dumps. Exclude personal information, email addresses, local filesystem paths, credentials, tokens, private business details, and raw user writing; use synthetic, public-safe descriptions only. Do not claim unverified implementation status, benchmark numbers, tool installations, or licensing conclusions. Engineering evidence, benchmarks, and ADRs belong in `vault/`, not duplicated in strategic checkpoints.

### Promoting decisions to Decision-Journal.md

When a checkpoint introduces or changes a strategic decision, update [Decision Journal](Decision-Journal.md) in the same PR (or a linked strategic PR) using the next sequential `SDNN` ID and the canonical lifecycle states defined in [Knowledge Governance](Knowledge-Management.md):

- `PROPOSED`: candidate direction raised in planning; not binding.
- `RESEARCHING`: active investigation or scoping underway; link tracking issues.
- `VALIDATING`: prototypes, spikes, or benchmarks in progress; link evaluation issues.
- `ACCEPTED`: working agreement confirmed by explicit maintainer approval; implementation may still be pending.
- `IMPLEMENTED`: verified in code with test or engineering evidence; link the relevant `vault/` ADR, issue, or PR.
- `REJECTED`: candidate considered and declined; record rationale and alternatives.
- `SUPERSEDED`: previously accepted or active decision replaced by a newer decision; link the superseding `SDNN` entry and PR.

Do not move an entry to `ACCEPTED` without explicit maintainer agreement, and do not mark an entry `IMPLEMENTED` without recorded engineering or test evidence. Keep journal rows concise and link to `vault/` ADRs or GitHub issues instead of duplicating ADR content.

### Review and adoption

Propose every checkpoint and any accompanying strategic doc or journal updates via a pull request targeting `main`; never silently rewrite accepted goals or push directly to `main`. Each checkpoint PR must include an issue link, summary, verification evidence and limitations, risks, and a knowledge impact statement noting which `docs/strategy/` pages, `vault/` notes, or GitHub issues need updates. Adoption happens only through maintainer review and merge of the PR (after independent review and applicable checks pass); until merged, a checkpoint and its proposed decisions are not approved.

## Checkpoint template

Copy the structure below into `docs/strategy/Checkpoint-NNN.md`, start with `# Knowledge Checkpoint NNN — Title` and a `Date: YYYY-MM-DD. Scope: summary of covered sessions, milestone, or PRs; not raw transcripts.` line, promote the `###` headings below to `##`, replace the guidance with concise summaries, and remove template instructions before opening the PR.

### Discoveries

Guidance: summarize new technical, product, workflow, or domain findings from the session or milestone. Distinguish validated findings (link issues, PRs, or `vault/` evidence) from hypotheses still pending verification. Keep entries public-safe and concise; do not paste transcripts.

### Decisions

Guidance: summarize newly proposed, accepted, or reaffirmed strategic decisions and link [Decision Journal](Decision-Journal.md). Reference `SDNN` IDs and tracking issues; state clearly when implementation remains pending so proposed or accepted planning choices are not mistaken for shipped behavior.

### Open questions

Guidance: list unresolved product, architectural, licensing, operational, or research questions that still need evidence or a maintainer call. Link the GitHub issues responsible for answering each question where they exist.

### Changed decisions

Guidance: record decisions whose scope, priority, or status changed since the previous checkpoint, including `REJECTED` or `SUPERSEDED` entries. State what changed, why, and which `SDNN` ID, issue, or PR supersedes the earlier direction.

### Action items

Guidance: list concrete follow-up work with GitHub issue numbers, milestones, or prerequisites. Do not duplicate existing backlog items; reference them and note whether new scoped issues are needed. End with a reminder that the checkpoint requires PR review before adoption.

### Risks and documentation

Guidance: note new or updated risks and list affected documents across `docs/strategy/` (such as [Roadmap](Roadmap.md), [Knowledge Governance](Knowledge-Management.md), [Decision Journal](Decision-Journal.md), and [Home](Home.md)), `vault/`, or GitHub Issues. Record explicit non-claims (for example, no production benchmarks or releases established) and confirm public-safe summaries only.

### Verification

Guidance: record the review date, target `main` commit, applicable PR or issue number, exact local or CI verification commands run from the repository root, observed results, and explicit limitations. Reuse the baseline review shape from [Checkpoint 000](Checkpoint-000.md):

Reviewed `YYYY-MM-DD` against `main` at `commit-sha` (includes `#issue` / `#pr`). Adoption happens when the maintainer merges the checkpoint pull request; until then this checkpoint is not approved.

Verification, run from the repository root:

- Markdown lint (`npx --yes markdownlint-cli2@0.24.2 "**/*.md"`): report exact scope, issue count, and whether repo lint config is present (note `MD013` line-length findings separately if no config exists yet).
- Link check (`lychee --offline --no-progress --include-fragments "**/*.md"` with tool version): report unique local links checked, error count, and excluded external URLs.
- Secret and public-safety scan (`gitleaks dir --no-banner --redact .` or `gitleaks git --redact .` with tool version): report scan result plus manual review confirming no personal information, email addresses, local paths, credentials, private business details, or raw user writing.
- Decision-state consistency: confirm every updated [Decision Journal](Decision-Journal.md) entry uses a valid lifecycle state, references real issues or evidence, and makes no unverified implementation claims.

Limitations: list checks not run or unavailable (for example, external URLs skipped in offline mode, CI not yet configured under `#14`, or absence of implementation/benchmark evidence) and any scoped follow-ups deferred to later issues.
