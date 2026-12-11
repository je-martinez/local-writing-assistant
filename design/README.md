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
└── README.md
```

No `.pen` file is in published history. None may be committed or pushed until the maintainer clears them (see [Privacy and cost](#privacy-and-cost)). The synthetic sample for #88 exists only locally, as an untracked copy at `explorations/sample-synthetic.pen` in the author's worktree and as a local-only commit. It is not in this repository's pull requests or published history. The other folders in the [proposed layout](../docs/strategy/Design-Strategy.md#repository-layout) (`branding/`, `system/`, `desktop/`, `overlays/`, `previews/`) are created when the first file needs them.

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

- Read and change `.pen` files only through the Pencil MCP tools, never with `cat`, `grep`, an editor or a script. This is a project rule. It does not depend on how the file is encoded, which this pilot did not inspect.
- Read the MCP's skill (`read_skill`, then `execute.md` and `pen-schema.md`) before the first `execute` call.
- Before every `execute` or `save` call, run `get_app_state` and continue only if the exact `file://` URI of the intended file is listed. Pass that URI explicitly. This rule was adopted after a wrong-URI probe. In one observed run, an unknown URI did not return an error: the MCP used the document with focus, which belonged to another project.
- Save and close the file in Pen before switching branches or pulling changes that touch it ([pen.dev guidance](https://docs.pen.dev/core-concepts/pen-files#working-with-git)). In one test, Pen did not reload a file changed on disk within about 30 seconds, so a later save could overwrite the newer version.

## Ownership and conflicts

- Each `.pen` file has one owner at a time, named in the claim comment on its issue ([Agent workflow, conflict handling](../vault/06-Conventions/Agent-Workflow.md#5-conflict-handling)).
- Handoffs are sequential. Until the maintainer clears `.pen` files for publication after pen.dev's `fileToken` answer, a handoff passes only status and ownership on the issue, and the file stays local. After clearance, the owner saves, commits and pushes, then hands off on the issue, and the next owner starts from that commit.
- Never edit the same `.pen` file in two worktrees, branches or agents at once. In the [merge test](../vault/11-Design-System/Pencil-Setup.md#merge-test), Git treated the sample as LF text and merged two branches' edits to different lines without a conflict. The line counts were consistent with both edits being present, but they cannot show that the merged design is intact.
- If two branches did change the same file, keep one side and redo the other side's change through the MCP. After any merge or rebase that touches a `.pen` file, even a clean one, open the file in Pen and check the affected frames before committing.

## Privacy and cost

- Synthetic content only: neutral placeholder text and shapes. No captured writing, prompts, personal data, credentials or unlicensed assets.
- Do not commit or push `.pen` files until the maintainer clears them. Pen 2.0.2 writes a `fileToken` field that gitleaks flags as `generic-api-key`, and pen.dev's docs do not describe it. The maintainer will ask pen.dev what it is ([decision on #88](https://github.com/je-martinez/local-writing-assistant/issues/88#issuecomment-7608466655)). After clearance, run `gitleaks dir --no-banner --redact .` before each commit.
- No paid API usage without maintainer approval. This pilot did not invoke pen.dev's AI generation (`Generate`) or the MCP's `browser` tool and did not verify their cost. Do not use them without approval.
