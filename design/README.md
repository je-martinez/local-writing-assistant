# Design workspace

Editable pen.dev designs for the project, as `.pen` files. Tracking issue: [#88](https://github.com/je-martinez/local-writing-assistant/issues/88).

## Source of truth

The split follows [Design strategy](../docs/strategy/Design-Strategy.md#source-of-truth):

- `design/` holds the editable `.pen` files: visual specifications, components and interaction states.
- `docs/strategy/` holds product requirements.
- `vault/11-Design-System/` holds engineering evidence, starting with [Pencil setup](../vault/11-Design-System/Pencil-Setup.md).
- `apps/` will hold the working UI. A mockup is not the implementation.

## Layout

```text
design/
├── README.md
└── explorations/
    ├── sample-synthetic.pen
    ├── ux02-model-manager.pen
    ├── ux02-permissions-onboarding.pen
    ├── ux02-selection-toolbar.pen
    └── ux02-suggestion-card.pen
```

`.pen` files may be committed. The maintainer cleared them for publication after pen.dev's answer on `fileToken` (see [Privacy and cost](#privacy-and-cost)). [`explorations/sample-synthetic.pen`](explorations/sample-synthetic.pen) is the synthetic #88 sample: one page, one reusable `Button` component and a card that uses it. Its evidence is in [Pencil setup](../vault/11-Design-System/Pencil-Setup.md#sample-document). The other folders in the [proposed layout](../docs/strategy/Design-Strategy.md#repository-layout) (`branding/`, `system/`, `desktop/`, `overlays/`, `previews/`) are created when the first file needs them.

## Setup

1. Install the Pen desktop app (tested: Pen 2.0.2 on macOS arm64). It bundles the Pencil MCP server at `<Pen.app>/Contents/Resources/app.asar.unpacked/out/mcp-server-darwin-arm64`. Replace `<Pen.app>` with the location of your installed app bundle.
2. Register that server in each agent as a stdio MCP server named `pencil`, with the arguments `--app desktop --agent <id>`. Confirm it with the agent's own listing command:

   | Agent | Listing command | `--agent` value on this machine |
   | --- | --- | --- |
   | Claude Code | `claude mcp get pencil` | `claudeCodeCLI` |
   | Codex | `codex mcp list` | `codexCLI` |
   | Antigravity | `agy mcp list` | `antigravity` |
   | Cursor | none tested | not available in an Orca-launched session (#95) |

3. Open the `.pen` file in Pen. The MCP works only on documents open in the app and has no tool to create, open or close one, so a person creates new documents in Pen and saves them at their repository path.

Per-agent results and limits are in [Pencil setup](../vault/11-Design-System/Pencil-Setup.md).

## Rules for agents

- Create every new `.pen` file as a blank document in Pen; never create one by copying an existing `.pen` file, which keeps its `fileToken` ([#89](https://github.com/je-martinez/local-writing-assistant/issues/89)).
- Read and change `.pen` files only through the Pencil MCP tools, never with `cat`, `grep`, an editor or a script. This is a project rule. It does not depend on how the file is encoded, which this pilot did not inspect.
- Read the MCP's skill (`read_skill`, then `execute.md` and `pen-schema.md`) before the first `execute` call.
- Before every `execute` or `save` call, run `get_app_state` and continue only if the exact `file://` URI of the intended file is listed. Pass that URI explicitly. This rule was adopted after a wrong-URI probe. In one observed run, an unknown URI did not return an error: the MCP used the document with focus, which belonged to another project.
- Save and close the file in Pen before switching branches or pulling changes that touch it ([pen.dev guidance](https://docs.pen.dev/core-concepts/pen-files#working-with-git)). In one test, Pen did not reload a file changed on disk within about 30 seconds, so a later save could overwrite the newer version.

## Ownership and conflicts

- Each `.pen` file has one owner at a time, named in the claim comment on its issue ([Agent workflow, conflict handling](../vault/06-Conventions/Agent-Workflow.md#5-conflict-handling)).
- Handoffs are sequential. The owner saves, commits and pushes, then hands off on the issue, and the next owner starts from that commit.
- Never edit the same `.pen` file in two worktrees, branches or agents at once. In the [merge test](../vault/11-Design-System/Pencil-Setup.md#merge-test), Git treated the sample as LF text and merged two branches' edits to different lines without a conflict. The line counts were consistent with both edits being present, but they cannot show that the merged design is intact.
- If two branches did change the same file, keep one side and redo the other side's change through the MCP. After any merge or rebase that touches a `.pen` file, even a clean one, open the file in Pen and check the affected frames before committing.

## Privacy and cost

- Synthetic content only: neutral placeholder text and shapes. No captured writing, prompts, personal data, credentials or unlicensed assets.
- `.pen` files are cleared for publication ([maintainer decision on #88](https://github.com/je-martinez/local-writing-assistant/issues/88#issuecomment-7623811942), 2026-12-11). pen.dev embeds a `fileToken` UUID in every `.pen` file. pen.dev says it identifies the document and is not a credential. gitleaks' default `generic-api-key` rule flags it.
- [`.gitleaks.toml`](../.gitleaks.toml) keeps all default rules and adds one exception. It applies only to rule `generic-api-key`, only in files ending in `.pen`, and only when the match is exactly `fileToken": "<8-4-4-4-12 hex UUID>"`. `condition = "AND"` requires both the path and the match. Every other finding, in `.pen` files or anywhere else, still fails; the tests are in [Pencil setup](../vault/11-Design-System/Pencil-Setup.md#secret-scan-exception). Do not widen it without a maintainer decision.
- Run `gitleaks dir --no-banner --redact .` before each commit. It reads `.gitleaks.toml` from the repository root.
- No paid API usage without maintainer approval. This pilot did not invoke pen.dev's AI generation (`Generate`) or the MCP's `browser` tool and did not verify their cost. Do not use them without approval.
