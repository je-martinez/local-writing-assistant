# Pencil setup

- Date: 2026-12-10
- Issue: [#88](https://github.com/je-martinez/local-writing-assistant/issues/88), part 1 (Claude Code); started from `origin/main` @ `5a3c374`
- Environment: macOS arm64, Pen 2.0.2 (`CFBundleShortVersionString` in `<Pen.app>/Contents/Info.plist`), Claude Code 2.1.345, Codex CLI 0.176.0, Antigravity (agy 1.5.28), Orca 1.4.304, Git 2.54.0 (Apple Git-157), gitleaks 8.30.1
- Status: part 1 evidence. By [maintainer decision](https://github.com/je-martinez/local-writing-assistant/issues/88#issuecomment-7608466655), no `.pen` file is committed until pen.dev explains the `fileToken` field ([secret-scan finding](#secret-scan-finding)), and SD14 stays VALIDATING. Part 2 waits for that answer.

Setup steps and rules for agents are in [design/README.md](../../design/README.md). This note records what was tested and what was not.

## Pencil MCP per agent

| Agent | Evidence | Result |
| --- | --- | --- |
| Claude Code 2.1.345 | `claude mcp get pencil`: user scope, stdio, connected, args `--app desktop --agent claudeCodeCLI`. Tool calls in this session | Works: `get_app_state`, `read_skill`, `execute` (create, update, read) and `save`. There is no tool to create, open or close a document |
| Cursor | [#95](https://github.com/je-martinez/local-writing-assistant/issues/95) probe, 2026-12-10 | Not available in an Orca-launched Cursor session |
| Codex 0.176.0 | `codex mcp list` (read-only) | Configured: `pencil`, enabled, args `--app desktop --agent codexCLI`, Auth `Unsupported`. No tool call made; the modification step is part 2 |
| Antigravity 1.5.28 | `agy mcp list` (read-only; `agy --help` lists `mcp list`) | Configured: `pencil`, stdio, enabled, args `--app desktop --agent antigravity`. No tool call made: untested |

All three listed entries run the server bundled with Pen, `<Pen.app>/Contents/Resources/app.asar.unpacked/out/mcp-server-darwin-arm64`, where `<Pen.app>` is the location of the installed app bundle. How the entries were added is not recorded in this repository.

## Sample document

The maintainer created a blank document in Pen 2.0.2 and saved it, the coordinator moved the file to `design/explorations/sample-synthetic.pen` in this worktree, and the maintainer reopened the blank document in Pen from that path. That reopen covered only the blank document; reopening the edited sample is pending (below). Everything after that went through the Pencil MCP from Claude Code. The exact-URI check was adopted after the [wrong-URI probe](#risk-an-unknown-uri-targets-the-focused-document). For every later `execute` and `save` call on the sample, `get_app_state` listed its exact URI first.

One `execute` call built the sample on `Page 1`:

| Node | Id | What it is |
| --- | --- | --- |
| `Button` | `hOWel` | Component (`reusable: true`): a frame with a `Label` text, "Button" |
| `Card` | `It4Nb` | Frame with `Card Title` ("Placeholder title"), `Card Body` (one placeholder sentence) and `Card Button` |
| `Card Button` | `Z2v2lW` | Instance (`type: "ref"`, `ref: "hOWel"`) that overrides the label to "Action" |

After `save`, a new `execute` call read the document back. It listed `hOWel` as the only component and `Z2v2lW` as an instance of it with the override `{"NDy2y":{"content":"Action"}}`. With instances resolved, the card held its title, body and the instance label "Action". The saved file is 2288 bytes, blob `5b7ad27`. It exists only locally, as local-only commit `d247870` and as an untracked copy in the author's worktree. It is absent from PR #117 and from published history.

Reopening the edited sample from disk was not done and moved to part 2. The MCP cannot open or close a document, so this check needs Pen's window, and the read-back above came from Pen's open document. A test of whether Pen reloads a file changed on disk is under [Git behavior](#git-behavior).

## Git behavior

The repository has no `.gitattributes`. Only metadata commands were run on the file; its content was never printed.

| Command | Output |
| --- | --- |
| `git check-attr -a design/explorations/sample-synthetic.pen` | nothing (no attributes set) |
| `git check-attr diff merge text binary -- <file>` | all four `unspecified` |
| `git ls-files --eol <file>` | `i/lf w/lf attr/` |
| `git show --numstat --format= d247870 -- <file>` | `91 0` |
| `git diff --numstat` after the MCP changed the card title and saved | `1 1` |

Git treated this sample as text, not binary: it detected LF line endings and counted 91 lines, and a one-word change showed as one changed line. The content was not inspected. The MCP instructions describe `.pen` files as encrypted, while pen.dev's [.pen files page](https://docs.pen.dev/core-concepts/pen-files) describes a JSON-based format, and this pilot verified neither. Numstat shows how many lines changed, not what changed.

One round trip in this test was byte-identical. Changing the title back restored that line's exact bytes. After the button color was changed and then changed back through the MCP and saved again, the file hashed to the committed blob `5b7ad27`, so `git status` stayed clean.

During the observed interval, Pen did not reload a changed file. With the sample open and saved, `git restore --source=<merge commit> --worktree` replaced it on disk with the merged version. Two `execute` reads about 10 and 30 seconds later still showed the old title and color. The committed bytes were restored before any `save`, so nothing was overwritten. The risk: if a branch switch or pull changes an open document, Pen may keep the old version, and a later `save` could overwrite the newer one. pen.dev's [Git guidance](https://docs.pen.dev/core-concepts/pen-files#working-with-git) says to save and close a `.pen` file before switching branches or pulling changes that affect it.

## Merge test

Two throwaway local branches started from `d247870`, each with one change made through the MCP and saved:

- `tmp/ux01-a` (`164090b`): card title "Placeholder title" changed to "Placeholder title A".
- `tmp/ux01-b` (`f534b9c`): component `Button` fill changed from `#2F5BD3` to `#1F7A4D`.

Each change was one line against the base (`1 1`); the two branches differed by `2 2`. In a scratch `git worktree` on `tmp/ux01-a`, `git merge --no-edit tmp/ux01-b` printed "Auto-merging design/explorations/sample-synthetic.pen" and "Merge made by the 'ort' strategy", exited 0 and reported no conflict. The merged blob `7990830` differs from the base by `2 2` and from each branch by `1 1`. Those counts are consistent with both edits being present, but they cannot establish the merged content or that the design is intact.

Opening the merged file in Pen was not done and moved to part 2. Pen did not load it when it was written over the open sample (previous section), and opening it needs Pen's window. The key result is the clean merge: in this test, Git raised no conflict for edits on different lines, so pen.dev's conflict guidance would not have triggered. pen.dev's [.pen files page](https://docs.pen.dev/core-concepts/pen-files) says to open the resulting file and inspect the affected frames before committing. The project keeps that inspection required after any merge, including a clean one.

The scratch worktree was removed and both branches were deleted with `git branch -D`. Neither was pushed; `git ls-remote --heads origin 'tmp/*'` returned nothing.

## Secret-scan finding

`gitleaks dir --no-banner --redact .` reports one finding, rule `generic-api-key`, in `design/explorations/sample-synthetic.pen` at line 90. The redacted finding shows a `"fileToken"` field. pen.dev's [.pen files page](https://docs.pen.dev/core-concepts/pen-files) and its [.pen format page](https://docs.pencil.dev/for-developers/the-pen-format) do not mention a `fileToken` field or encryption, so whether the value is a credential is unknown. The repository is public.

Maintainer decision ([#88 comment](https://github.com/je-martinez/local-writing-assistant/issues/88#issuecomment-7608466655), 2026-12-10): the sample stays out of the repository, and the maintainer will ask pen.dev what `fileToken` is. No `.pen` file is in published history, none may be committed or pushed until the maintainer clears them, and SD14 (versioned `.pen` files as design source of truth, [Decision journal](../../docs/strategy/Decision-Journal.md)) stays VALIDATING. The sample exists only locally: commit `d247870` on the local-only branch `local/ux01-sample-unpushed`, and an untracked copy in the author's Orca worktree. It is absent from PR #117 and from published history.

Clearance to publish `.pen` files and validation of SD14 are separate steps. Clearance follows pen.dev's answer and the maintainer's decision. SD14 also depends on the remaining checks: Codex modifying the sample, reopening it from disk, and opening a merge result in Pen.

## Risk: an unknown URI targets the focused document

In the one observed run, the first `execute` call passed the URI of `design/explorations/sample-synthetic.pen` before that file existed. The call did not fail and did not create the file. It ran against the document focused in Pen, which belonged to another project. The call only read pages and variables, so nothing changed, and no `save` was called; its output is not recorded here.

An agent with a wrong or stale URI could therefore edit an unrelated document without an error. The mitigation was adopted after this probe and applied to every later call on the sample. It is now in [design/README.md](../../design/README.md#rules-for-agents): call `get_app_state` before every `execute` or `save`, continue only if the exact URI is listed, and stop otherwise. The MCP cannot create a `.pen` file; a person creates and saves the blank document in Pen.

## Limitations

- Not done, moved to part 2: reopening the edited sample from disk and opening a Git merge result in Pen. Both need Pen's window, which the MCP cannot drive.
- The sample exists only locally and is not in PR #117, so reviewers cannot open it. Its evidence comes from MCP output and Git metadata recorded here.
- Links: this note and the README link tracking issues and documentation. The editable design file and its link wait for clearance to publish.
- Only Claude Code made Pencil MCP calls. Codex and Antigravity were checked through their configuration listings only.
- One sample, one page and two edits to different lines were tested. Edits to the same line, structural changes such as adding or deleting nodes, and `.pen` files with images or other assets were not.
- Whether `fileToken` is secret is unknown, and so is how the file is encoded: the content was never inspected.
- One run each: one wrong-URI probe, one byte-identical round trip, one disk-reload observation over about 30 seconds and one merge.
- This pilot did not invoke pen.dev's AI generation (`Generate`) or the MCP's `browser` tool and did not verify their cost.

## Next actions

- Maintainer: ask pen.dev what `fileToken` is, then decide whether to clear `.pen` files for publication. Clearance alone does not validate SD14.
- Part 2 of #88, after that answer: Codex modifies the sample through its own Pencil MCP after Claude Code hands off on the issue. Before clearance, that handoff passes only status and ownership, and the file stays local. The Pen GUI checks (reopen the edited sample from disk, open a Git merge result) happen then.
- After clearance: commit the sample, link the editable file from this note, the README and #88, and update the SD14 evidence.
- #95: record Pencil MCP results for agents launched through Orca, Cursor included.
