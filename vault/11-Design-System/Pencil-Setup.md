# Pencil setup

- Date: 2026-12-10; updated 2026-12-11 for part 2a
- Issue: [#88](https://github.com/je-martinez/local-writing-assistant/issues/88), part 1 (Claude Code), started from `origin/main` @ `5a3c374`; part 2a, publication clearance (Claude Code), started from `origin/main` @ `4e3b989`
- Environment: macOS arm64, Pen 2.0.2 (`CFBundleShortVersionString` in `<Pen.app>/Contents/Info.plist`), Claude Code 2.1.345, Codex CLI 0.177.1, Antigravity (agy 1.5.28), Orca 1.4.304, Git 2.54.0 (Apple Git-157), gitleaks 8.30.1
- Status: part 1 evidence and part 2a clearance. By [maintainer decision](https://github.com/je-martinez/local-writing-assistant/issues/88#issuecomment-7623811942) on 2026-12-11, `.pen` files are cleared for publication with one narrow gitleaks exception ([Secret-scan exception](#secret-scan-exception)). The sample is committed. SD14 stayed VALIDATING until part 2b completed Codex's edit and the Pen GUI checks; the maintainer accepted SD14 on 2026-12-11 ([Decision journal](../../docs/strategy/Decision-Journal.md)).

Setup steps and rules for agents are in [design/README.md](../../design/README.md). This note records what was tested and what was not.

## Pencil MCP per agent

| Agent | Evidence | Result |
| --- | --- | --- |
| Claude Code 2.1.345 | `claude mcp get pencil`: user scope, stdio, connected, args `--app desktop --agent claudeCodeCLI`. Tool calls in this session | Works: `get_app_state`, `read_skill`, `execute` (create, update, read) and `save`. There is no tool to create, open or close a document |
| Cursor | [#95](https://github.com/je-martinez/local-writing-assistant/issues/95) probe, 2026-12-10 | Not available in an Orca-launched Cursor session |
| Codex 0.177.1 | `codex mcp list`; Pencil MCP calls in this session | Configured: `pencil`, enabled, args `--app desktop --agent codexCLI`, Auth `Unsupported`. `get_app_state`, `read_skill`, `execute` and `save` verified in part 2b |
| Antigravity 1.5.28 / 1.5.29 | `agy mcp list`; Pencil MCP calls in [#89](https://github.com/je-martinez/local-writing-assistant/issues/89) part 2 (`agy 1.5.29`) | Configured: `pencil`, stdio, enabled, args `--app desktop --agent antigravity`. Works: `get_app_state`, `read_skill`, `execute` (read, insert, update, move, delete, `TakeScreenshot`) and `save` verified in [#89](https://github.com/je-martinez/local-writing-assistant/issues/89) part 2 |

All three listed entries run the server bundled with Pen, `<Pen.app>/Contents/Resources/app.asar.unpacked/out/mcp-server-darwin-arm64`, where `<Pen.app>` is the location of the installed app bundle. How the entries were added is not recorded in this repository.

Before Pencil work, check that `codex mcp list` or `claude mcp get pencil` shows `--app desktop`.

## Sample document

The maintainer created a blank document in Pen 2.0.2 and saved it, the coordinator moved the file to `design/explorations/sample-synthetic.pen` in the part 1 worktree, and the maintainer reopened the blank document in Pen from that path. That reopen covered only the blank document; reopening the edited sample is pending (below). Everything after that went through the Pencil MCP from Claude Code. The exact-URI check was adopted after the [wrong-URI probe](#risk-an-unknown-uri-targets-the-focused-document). For every later `execute` and `save` call on the sample, `get_app_state` listed its exact URI first.

One `execute` call built the sample on `Page 1`:

| Node | Id | What it is |
| --- | --- | --- |
| `Button` | `hOWel` | Component (`reusable: true`): a frame with a `Label` text, "Button" |
| `Card` | `It4Nb` | Frame with `Card Title` ("Placeholder title"), `Card Body` (one placeholder sentence) and `Card Button` |
| `Card Button` | `Z2v2lW` | Instance (`type: "ref"`, `ref: "hOWel"`) that overrides the label to "Action" |

After `save`, a new `execute` call read the document back. It listed `hOWel` as the only component and `Z2v2lW` as an instance of it with the override `{"NDy2y":{"content":"Action"}}`. With instances resolved, the card held its title, body and the instance label "Action". The saved file is 2288 bytes, blob `5b7ad27`. In part 1 it existed only locally, as commit `d247870` on the local-only branch `local/ux01-sample-unpushed`, and was absent from PR #117. Part 2a committed it as [design/explorations/sample-synthetic.pen](../../design/explorations/sample-synthetic.pen). The file was restored with `git checkout local/ux01-sample-unpushed -- design/explorations/sample-synthetic.pen`. Then `git rev-parse local/ux01-sample-unpushed:design/explorations/sample-synthetic.pen` and `git hash-object design/explorations/sample-synthetic.pen` both returned `5b7ad2796fb067bb714baca711f057f9536b985f`. The committed file is byte-identical to the part 1 commit, so the evidence in this note applies to it.

At that stage, reopening the edited sample from disk had not been done and was moved to part 2b. The MCP cannot open or close a document, so this check needs Pen's window, and the read-back above came from Pen's open document. A test of whether Pen reloads a file changed on disk is under [Git behavior](#git-behavior).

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

In part 1, `gitleaks dir --no-banner --redact .` reported one finding, rule `generic-api-key`, in `design/explorations/sample-synthetic.pen` at line 90. The redacted finding showed a `"fileToken"` field. pen.dev's [.pen files page](https://docs.pen.dev/core-concepts/pen-files) and its [.pen format page](https://docs.pencil.dev/for-developers/the-pen-format) do not mention a `fileToken` field or encryption. The repository is public.

Maintainer decision ([#88 comment](https://github.com/je-martinez/local-writing-assistant/issues/88#issuecomment-7608466655), 2026-12-10): the sample stayed out of the repository while the maintainer asked pen.dev what `fileToken` is.

The following three items come from the [#88 comment of 2026-12-11](https://github.com/je-martinez/local-writing-assistant/issues/88#issuecomment-7623811942).

**pen.dev's answer.** This is pen.dev's official answer, relayed by the maintainer on 2026-12-11. `fileToken` is a unique identifier (a UUID) that pen.dev embeds automatically in every `.pen` file. It identifies the document or canvas within the pen.dev ecosystem, for example when the file is synced or referenced through its CLI or MCP server. It is an identifier, not a credential.

**Coordinator corroboration.** This check was read-only: the `.pen` was not opened, read or grepped. gitleaks' finding at line 90 covers 50 characters, `fileToken": "…"`. That leaves a value of 36 characters, the length of a UUID; the value was not printed. A privacy scan of commit `d247870` with temporary gitleaks rules (email, home-folder path, local username, hostname) found 0 findings. A synthetic positive control triggered the email, path and hostname rules.

**Maintainer decision (2026-12-11).** `.pen` files are cleared for publication in this public repository, with a narrowly scoped gitleaks exception. It covers only rule `generic-api-key`, only a UUID-format `fileToken` value, and only `*.pen` files. Every other finding, in `.pen` files or anywhere else, must still fail.

Clearance and validation of SD14 (versioned `.pen` files as design source of truth, [Decision journal](../../docs/strategy/Decision-Journal.md)) are separate steps. SD14 stayed VALIDATING until the remaining checks were done: Codex modifying the sample, reopening it from disk, and opening a merge result in Pen. Part 2b completed them, and the maintainer accepted SD14 on 2026-12-11.

## Secret-scan exception

Part 2a added [.gitleaks.toml](../../.gitleaks.toml) at the repository root. `gitleaks dir .` loads `.gitleaks.toml` from the scan target when neither `--config` nor a `GITLEAKS_CONFIG` variable is set ([load order](https://github.com/gitleaks/gitleaks/blob/v8.30.1/README.md#load-configuration)).

| Setting | Value | Effect |
| --- | --- | --- |
| `[extend] useDefault` | `true` | Keeps every default rule |
| `targetRules` | `["generic-api-key"]` | Applies to no other rule |
| `paths` | `\.pen$` | Only paths ending in `.pen` |
| `regexTarget` | `"match"` | Tests the regex against the rule's whole match, not only the secret group |
| `regexes` | `^fileToken": "` + 8-4-4-4-12 hex digits (either case) + `"$` | Only a UUID value of that exact key. The anchors require the whole match to be that string |
| `condition` | `"AND"` | Both the path and the regex must match. The default, OR, would allowlist every `.pen` file or every UUID `fileToken` match in any file |

Syntax source: the gitleaks [v8.30.1 README](https://github.com/gitleaks/gitleaks/blob/v8.30.1/README.md#configuration) documents `[extend] useDefault`, `condition = "AND"`, `regexTarget = "match"` and `[[allowlists]]` with `targetRules`. The v8.30.1 [config parser](https://github.com/gitleaks/gitleaks/blob/v8.30.1/config/config.go#L71-L84) shows that an `[[allowlists]]` entry with `targetRules` accepts the same fields as a rule allowlist, `condition` and `regexTarget` included.

### Tests

A scratch script outside the repository generated the fixtures at test time. It made UUIDs with macOS `uuidgen` and non-UUID values from 40 random alphanumeric characters from `/dev/urandom`. Each fixture was scanned alone with `gitleaks dir --no-banner --redact --config <repo>/.gitleaks.toml <file>`, and again without `--config`, which uses the defaults. No fixture was committed, and no value was printed: every `Secret` field in the JSON reports reads `REDACTED`.

| Case | Target | With `.gitleaks.toml` | Defaults only |
| --- | --- | --- | --- |
| (a) | Repository, `gitleaks dir --no-banner --redact .` | exit 0, "no leaks found" | exit 1, `generic-api-key` at the sample, line 90 (config with only `[extend] useDefault = true`) |
| (a) | The sample alone | exit 0, no leaks | exit 1, `generic-api-key`, line 90 |
| Control | `.pen`, lowercase UUID `fileToken` | exit 0, no leaks | exit 1, `generic-api-key`, line 3 |
| Control | `.pen`, uppercase UUID `fileToken` | exit 0, no leaks | exit 1, `generic-api-key`, line 3 |
| (b) | `.pen`, 40-character non-UUID `fileToken` | exit 1, `generic-api-key`, line 3 | exit 1, `generic-api-key`, line 3 |
| (c) | `.pen`, UUID `fileToken` (line 3) and 40-character `apiKey` (line 4) | exit 1, `generic-api-key`, line 4 only | exit 1, `generic-api-key`, lines 3 and 4 |
| (d) | `.json`, UUID `fileToken` | exit 1, `generic-api-key`, line 3 | exit 1, `generic-api-key`, line 3 |
| (d) | `.txt`, UUID `fileToken` | exit 1, `generic-api-key`, line 2 | exit 1, `generic-api-key`, line 2 |

The exception suppressed only UUID `fileToken` matches in `.pen` files. A non-UUID `fileToken` and another key-like field in a `.pen` file still failed. The defaults flag a UUID `fileToken` in `.json` and `.txt` files, and the exception left those findings in place, which shows the AND condition at work.

## Risk: an unknown URI targets the focused document

In the one observed run, the first `execute` call passed the URI of `design/explorations/sample-synthetic.pen` before that file existed. The call did not fail and did not create the file. It ran against the document focused in Pen, which belonged to another project. The call only read pages and variables, so nothing changed, and no `save` was called; its output is not recorded here.

An agent with a wrong or stale URI could therefore edit an unrelated document without an error. The mitigation was adopted after this probe and applied to every later call on the sample. It is now in [design/README.md](../../design/README.md#rules-for-agents): call `get_app_state` before every `execute` or `save`, continue only if the exact URI is listed, and stop otherwise. The MCP cannot create a `.pen` file; a person creates and saves the blank document in Pen.

## Limitations

- Part 2b completed the reopen of the edited sample and the independent merge-result verification described below. Both require Pen's window for the GUI observation, which the MCP cannot drive.
- The [committed sample](../../design/explorations/sample-synthetic.pen) began byte-identical to `d247870`; the maintainer later reopened the edited file from disk as recorded below.
- In #88, Claude Code (part 1, #117) and Codex (part 2b, #126) made Pencil MCP calls, while Antigravity was checked through its configuration listing only. Antigravity's Pencil MCP calls were added in #89 part 2 (#127).
- One sample and one page were tested. Edits to the same line, multiple structural changes, and `.pen` files with images or other assets remain untested.
- That `fileToken` is an identifier rests on pen.dev's statement and the coordinator's length check. The value and the file's encoding were never inspected.
- The exception was tested with gitleaks 8.30.1 only, one run per fixture. It accepts upper-, lower- and mixed-case hex digits. If a later gitleaks version changes what `generic-api-key` matches, for example by dropping the closing quote, the anchored regex stops matching. `.pen` files would then fail the scan, which is the safe direction.
- One run each: one wrong-URI probe, one byte-identical round trip, one disk-reload observation over about 30 seconds and one independent merge.
- This pilot did not invoke pen.dev's AI generation (`Generate`) or the MCP's `browser` tool and did not verify their cost.

## Part 2b: Codex Pencil validation

Codex CLI 0.177.1 had Pencil MCP available in this Orca session. Its listing showed `pencil`, enabled, with `--app desktop --agent codexCLI` and Auth `Unsupported`. Earlier on 2026-12-11, the Codex listing pointed to `~/.pencil/mcp/cursor/out/mcp-server-darwin-arm64` with `--app cursor`. The config drift is established, but its cause is undetermined. One unverified hypothesis is that the Pencil integration under `~/.pencil/mcp/cursor/`, whose binary changed on 2026-12-10, re-registered agent configs. Claude Code's config command also pointed to that binary with `--app desktop`; this session's server had started with `--app cursor` and needed `/mcp` → Reconnect. Before Pencil work, check that `codex mcp list` or `claude mcp get pencil` shows `--app desktop`.

Every Pencil `execute` and `save` call was preceded by `get_app_state`, which listed the exact worktree URI `file://<orca-workspaces>/ux01-codex-pencil/design/explorations/sample-synthetic.pen`. The read-only initial read showed Page 1, reusable Button (`hOWel`) with Label (`NDy2y`), Card (`It4Nb`) with Card Title (`KFN7Y`), Card Body (`s3pFX`) and Card Button instance (`Z2v2lW`).

| Edit | Change | Commit | `git diff --numstat HEAD~1` | Blob |
| --- | --- | --- | --- | --- |
| E1 | Card Title changed to `Edited by Codex (E1)` | `c4d293c1db13878eccaa257f5bb3b96a0af58fc0` | `1 1 design/explorations/sample-synthetic.pen` | `8cc98ab620b8edd791ddcbe48e817e402da6e247` |
| E2 | Added small text node `Added by Codex (E2)` | `3e06ccdf92f58b5b8d968df605322f07dc1d43a5` | `12 0 design/explorations/sample-synthetic.pen` | `74019f27678ad2a1d169dfd95064ab8787f8d441` |

The inserted text initially reported fully clipped inside the card. It was moved below the card on Page 1 and the final MCP read reported the expected content. The final read after the maintainer reopened the merged file from disk again confirmed E1 and E2, along with the Button component, card body and Action instance label.

Both new blobs passed `gitleaks dir --no-banner --redact .` before their commits, with `no leaks found`.

The local branch contains C1, C2 and merge commit `f4aa627d2f9a4b4d3845c9372ceda239883591f6`. Its merge was trivial because both sides already contained the same C1 and C2 changes. The intended independent merge was separately verified by the coordinator using `git merge-tree --write-tree 40914b7 39c0526`, which exited 0 and returned tree `de1b8e1baaf741d8d5cf8d19569d68d551b18aa3`. The merged file blob was `74019f27678ad2a1d169dfd95064ab8787f8d441`, equal to C2's blob, with no conflicting paths.

The maintainer reopened the worktree file from disk in Pen and reported: “Abrió sin errores y se ven E1 y E2” (“It opened without errors, and E1 and E2 are visible”). The screenshot showed the Button component, Card titled “Edited by Codex (E1)” with its placeholder body and Action button, and “Added by Codex (E2)” below the card.

- The independent merge was clean, but Git-level equality of the resulting blob to C2 does not broaden this evidence beyond the tested edits.
- The maintainer's reopen and screenshot check was one GUI observation on 2026-12-11.
- Codex MCP edit, independent merge verification and maintainer reopen criteria are evidenced. The maintainer accepted SD14 on 2026-12-11; the limitations above still apply.

## Next actions

- #88 part 2b evidence is recorded above; Codex's edits, clean independent merge result and maintainer reopen check are complete.
- SD14 is ACCEPTED (2026-12-11). #89 is complete; further design work is tracked in #90–#93.
