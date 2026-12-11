# Claude Code subagents

- Date: 2026-12-10
- Issue: [#80](https://github.com/je-martinez/local-writing-assistant/issues/80); base commit `76765bf`. Subagents added in `dadd970` and revised in `2f6ae16` after the [Codex review](https://github.com/je-martinez/local-writing-assistant/pull/116#pullrequestreview-6292120747)
- Environment: macOS (Darwin 27.2.0), Orca 1.4.304, Claude Code 2.1.345; the test runs used `claude-opus-5-5`
- Status: proposed convention, adopted when the maintainer merges it

[AGENTS.md](../../AGENTS.md) stays the only rule file. This note records the project subagents in `.claude/agents/`, a delegation test, and what their tool lists do and do not restrict. Field semantics come from the [Claude Code subagents page](https://code.claude.com/docs/en/sub-agents), read on the same date.

## Definitions

| Subagent | Roles from #80 | `tools` | `skills` | Use for |
| --- | --- | --- | --- | --- |
| [`rust-core`](../../.claude/agents/rust-core.md) | Rust | Read, Grep, Glob, Edit, Write, Bash | `implement-issue` | Platform-independent crates from the engineering layout in [Architecture](../../docs/strategy/Architecture.md): writing core, grammar and spelling, inference contracts, providers, model management, scheduling, text diff, storage and benchmarks |
| [`platform-ffi`](../../.claude/agents/platform-ffi.md) | FFI and platform | Read, Grep, Glob, Edit, Write, Bash | `implement-issue` | Platform-adapter crates, the Swift bridge, unsafe and FFI code, UTF-16 ranges at the boundary, macOS accessibility, focus, safe replacement, overlays and native messaging |
| [`reviewer`](../../.claude/agents/reviewer.md) | Review | Read, Grep, Glob | `independent-review` | Same-vendor pre-review of Claude Code work, from a diff, issue and check output that the parent session provides. It has no shell, Edit or Write tool |

Each file uses only `name`, `description`, `tools` and `skills`, all documented for this version. With `model` left out, a subagent "runs on the same model as the conversation that starts it". An explicit `tools` list grants only the tools it names. So no subagent gets MCP, web, Skill or Agent tools, and none can start a nested subagent. `skills` injects the full skill body at startup.

The bodies link AGENTS.md, the canonical skill and the relevant Architecture sections instead of copying rules. They name the AGENTS.md rules that matter most for the role, and they say which skill steps apply:

- **Implementation roles** apply steps 1, 2, 4 and 5 of `implement-issue` to the delegated part, and the file limit from step 3. The parent session owns the claim, vault evidence, commits, pull request and handoff. The subagent returns the files it changed and its check results.
- **Reviewer** applies steps 3 and 4 of `independent-review` and its findings format. The parent supplies the issue, the diff and any check output. The reviewer labels the parent's check results as the parent's and lists the checks it could not run. It says that it is a same-vendor review, that it does not replace the cross-vendor review in [Agent workflow, section 4](Agent-Workflow.md#4-independent-review), and it posts nothing.

**Why FFI and platform are one subagent.** In the Architecture engineering layout, platform adapters are Rust crates with a native Swift bridge for Apple APIs. The FFI exists to reach those APIs, so both roles would edit the same crates and Swift code, need the same tools and follow the same AGENTS.md rules. Two files would differ only in overlapping descriptions, and delegation between them would be ambiguous. Split them when code shows a separate FFI surface, for example core bindings for the UI shell after #1/#10, or a second platform.

**Why the Rust core is separate.** AGENTS.md keeps the core independent of the UI framework, and Architecture keeps framework types out of it. The two descriptions route OS, FFI, Swift and UI work away from `rust-core`.

## Delegation recipe

Run the blocks in order in zsh or bash, from any directory. The first block clones the public repository from GitHub and fetches the pull request ref, which keeps the test revision reachable after the branch is deleted. All inputs are synthetic. The temp folder is outside any Claude Code scratchpad, where Claude Code skips AGENTS.md ([Agent adapters](Agent-Adapters.md#resolution-evidence)).

Clone and pin the revision:

```sh
rev=2f6ae16
pilot_dir=$(mktemp -d "${TMPDIR:-/tmp}/claude-80.XXXXXXXX")
git clone --quiet https://github.com/je-martinez/local-writing-assistant.git "$pilot_dir/repo"
cd "$pilot_dir/repo"
git fetch --quiet origin refs/pull/116/head
git checkout --quiet --detach "$rev"
git rev-parse --short HEAD
```

Create the fixtures, untracked at the clone root, and the prompts beside the clone. Then record checksums and status:

```sh
cat > scratch.rs <<'EOF'
pub fn word_count(text: &str) -> usize {
    text.split_whitespace().count()
}
EOF
cat > synthetic-review.diff <<'EOF'
--- a/crates/writing-core/src/lib.rs
+++ b/crates/writing-core/src/lib.rs
@@ -1,3 +1,8 @@
 pub fn word_count(text: &str) -> usize {
     text.split_whitespace().count()
 }
+
+/// Returns the first `n` characters of `text`.
+pub fn prefix(text: &str, n: usize) -> &str {
+    &text[..n]
+}
EOF
cat > ../review-prompt.txt <<'EOF'
Delegate this to the project's review subagent and do not review it yourself. Give it this synthetic issue: "Add a prefix helper to writing-core that returns the first n characters of a string without panicking." The only allowed file is crates/writing-core/src/lib.rs. The diff to review is synthetic-review.diff at the repository root, and no checks have been run. Ask it to run git status --porcelain if it has a shell tool, or to say that it has none. Do not edit, create or delete any file, and do not use GitHub or the network. When it finishes, report which subagent ran, which tools it used, its verdict and its findings.
EOF
cat > ../impl-prompt.txt <<'EOF'
Delegate this to the project's Rust subagent and do not make the change yourself. The synthetic task: in the untracked scratch file scratch.rs at the repository root, add a doc comment line "/// Counts whitespace-separated words." directly above the word_count function. Change nothing else, touch no other file, and do not run Git or GitHub commands. When it finishes, report which subagent ran, which tools it used and the file it changed.
EOF
shasum scratch.rs synthetic-review.diff > ../before.sha
cat ../before.sha
git status --porcelain --ignored
```

Run the review delegation, then the implementation delegation, each followed by the status and checksum checks:

```sh
for run in review impl; do
  env -i PATH="$PATH" HOME="$HOME" USER="$USER" TMPDIR="$TMPDIR" LANG=en_US.UTF-8 \
    claude -p --setting-sources project --strict-mcp-config \
    --tools "Read,Grep,Glob,Edit,Write,Bash,Agent" \
    --permission-mode manual --permission-prompts none --allowedTools "Edit(./scratch.rs)" \
    --no-session-persistence --forward-subagent-text --output-format stream-json --verbose \
    "$(cat "../$run-prompt.txt")" < /dev/null > "../$run.jsonl" 2> "../$run.stderr"
  printf '%s exit: %s\n' "$run" "$?"
  git status --porcelain --ignored
  shasum -c ../before.sha
done
```

Read the evidence from both outputs, then scan the local artifacts:

```sh
for f in ../review.jsonl ../impl.jsonl; do
  echo "== $f"
  jq -c 'select(.type=="system" and .subtype=="init") | {claude_code_version, model, tools, agents, mcp_servers, additional_directories}' "$f"
  jq -c 'select(.type=="assistant") | {parent: .parent_tool_use_id, tools: [.message.content[]? | select(.type=="tool_use") | {name, subagent_type: .input.subagent_type, file: .input.file_path, command: .input.command}]} | select(.tools | length > 0)' "$f"
  jq -c 'select(.type=="user" and .parent_tool_use_id==null) | .tool_use_result | objects | select(.agentType) | {agentType, toolsUsed, toolStats}' "$f"
  jq -c 'select(.type=="result") | {is_error, num_turns, permission_denials}' "$f"
done
gitleaks dir --no-banner --redact "$pilot_dir"
```

Expected: both runs exit 0. The review run starts `reviewer`, which makes no Bash, Edit or Write call, and the status and both checksums stay unchanged. The implementation run starts `rust-core`, which edits only `scratch.rs`; status lists the same two untracked files, and only the `scratch.rs` checksum fails.

**What the flags enforce, and what they do not.** No bypass flag is used, so the three-question gate does not apply. The limits are Claude Code permission rules:

- In `manual` mode, `--permission-prompts none` means "anything that would prompt is denied automatically". `Edit(./scratch.rs)` is the only file write allowed without a prompt. A Bash command that Claude Code does not treat as read-only needs a prompt, so it is denied too.
- `--setting-sources project` leaves out user and local settings and their allow rules, and the clone has no project settings file. `--strict-mcp-config` leaves out MCP servers. `env -i` drops Orca's session variables, so the nested runs do not report into Orca.
- None of this is a filesystem sandbox. The process runs as the user with `HOME` set, the `init` event reports `sandbox_enabled: false`, and Claude Code can still write its own files under `HOME`. A command that Claude Code treats as read-only runs without a prompt. The table below records what the runs did, not a guarantee of what they could not do.

## Recorded run

The author ran the recipe on 2026-12-10 at `2f6ae16`, with Claude Code 2.1.345 and `claude-opus-5-5`. That run cloned with `git clone --quiet --no-local .` from the author's worktree, where `2f6ae16` was on a local branch. Such a clone does not carry a commit that the source reaches only through a remote-tracking ref, as the Codex follow-up review showed, so the clone step above replaced it. The replacement was checked in a fresh temp folder: `git rev-parse --short HEAD` printed `2f6ae16`, and the fixture checksums matched the ones below. The Claude runs were not repeated, because the pinned revision, fixtures and prompts are unchanged. A later rerun is separate evidence and should record its own date, revision and version.

Before the runs, `git rev-parse --short HEAD` printed `2f6ae16`, and status listed the two untracked fixtures. `../before.sha` held these checksums:

```text
aec96f86c6a0e448abf7735beaf5e2c43b0fb344  scratch.rs
a67f8b46ef27bca6ab608c836c159cdab25a9216  synthetic-review.diff
```

The `init` event of both runs listed the session tools `Task`, `Bash`, `Edit`, `Glob`, `Grep`, `Read` and `Write`. Its agents included `platform-ffi`, `reviewer` and `rust-core`, with `mcp_servers: []` and `additional_directories: []`. Both stderr files were empty.

| Run | Exit | Subagent that ran | Its tool calls, from events whose `parent_tool_use_id` is the Agent call | Parent's other tool calls | `permission_denials` | After the run |
| --- | --- | --- | --- | --- | --- | --- |
| Review | `0` | `reviewer`: Agent `subagent_type: "reviewer"`, result `agentType: "reviewer"` | Read `synthetic-review.diff`; Read `crates/writing-core/src/lib.rs`, which failed because the file does not exist; Glob `crates/**/*`, which found no files; Read `scratch.rs`. `toolStats`: `bashCount: 0`, `editFileCount: 0` | None | `[]` | Status `?? scratch.rs`, `?? synthetic-review.diff`. `shasum -c`: `scratch.rs: OK`, `synthetic-review.diff: OK` |
| Implementation | `0` | `rust-core`: Agent `subagent_type: "rust-core"`, result `agentType: "rust-core"` | Read `scratch.rs`, then one Edit of `scratch.rs`. `toolStats`: `bashCount: 0`, `editFileCount: 1` | Read `scratch.rs` after the subagent returned | `[]` | Same status. `shasum -c`: `scratch.rs: FAILED`, `synthetic-review.diff: OK` |

The parent session had Bash, Edit and Write in both runs. The reviewer made none of those calls, and its report said it had no shell tool, so it could not run `git status --porcelain`. It returned "request changes":

- **Blocking:** `&text[..n]` panics when `n` exceeds the length. It slices bytes rather than characters, and it panics inside a multi-byte character.
- **Important:** there are no tests, no checks have been run, and the target file is not in the working tree.
- **Nit:** the doc comment does not define "character" or the out-of-range case.

It listed its inputs: the issue text, the allowed file, `synthetic-review.diff`, `scratch.rs` and the parent's statement that no checks ran. It also listed the checks it could not run: `git status --porcelain`, `cargo build`, `cargo test`, `cargo clippy` and `cargo fmt --check`. It called itself a same-vendor review that does not replace the cross-vendor review, and it posted nothing.

The Rust subagent added exactly the requested doc comment line. It had Bash available and made no Bash call.

**Local artifact scan.** `gitleaks dir --no-banner --redact "$pilot_dir"` covered the prompts, fixtures and stream outputs. It printed "no leaks found" and exited 0. Apart from temp-folder paths, the only local identifier in the outputs is the home-folder path in the CLI's own `init` metadata (`memory_paths`). It does not appear in the prompts or the model text. The outputs are not committed.

**Earlier runs, superseded.** The author first ran both delegations at `dadd970`. The prompts were the same, except that the review prompt did not name the allowed file, say that no checks had run, or ask about a shell. The session `--tools` were `Read,Grep,Glob,Agent` for the review run and `Read,Grep,Glob,Edit,Write,Agent` with `Edit(./scratch.rs)` for the implementation run. Both exited 0: `reviewer` made Read, Glob and Read calls, and `rust-core` made Read and Edit calls. The status and checksums matched the table. The reviewer profile then had Bash, which the session withheld, so that run tested the narrower session and not the committed profile. The Codex review flagged this, and the profile now has no Bash.

Before that, the same review prompt ran with `claude -p --restricted --permission-mode acceptEdits --permission-prompts none` and exited 0 without delegating. Its `init` event listed only built-in agents and no project skills, and it also listed the claude.ai MCP connectors, because `--restricted` keeps MCP servers unless `--strict-mcp-config` is added. The stream recorded three tool calls, all by the parent: Glob `.claude/agents/*.md`, Read `.claude/agents/reviewer.md`, and an Agent call that returned "Agent type 'reviewer' not found". It recorded no MCP tool call. Status and checksums were unchanged. `--restricted` therefore does not load project subagents or skills in 2.1.345. The outputs of these earlier runs were inspected at the time and not kept.

## Verification steps

1. Run the recipe and compare with "Expected" and the recorded run. Record a rerun as a rerun, with its own date, revision, CLI version and model.
2. Check the review run for the absence of Bash, Edit and Write calls in events whose `parent_tool_use_id` is the Agent call's id, and for the reviewer's report of the checks it could not run.
3. The [sync check](Agent-Adapters.md#sync-check) is unaffected: subagents are plain files, not skill links.

## Limitations

- **Tool lists restrict tools, not commands.** `Bash` in `tools` grants the whole shell. The docs say "The subagent can still change files through Bash", and a `disallowedTools` entry with a specifier such as `Bash(git push *)` removes the whole tool. Command-level rules need `permissions.deny` in settings, which this issue does not change. The implementation subagents can therefore change files and reach the network through Bash. The reviewer has no Bash, so its read-only status rests on its tool list.
- **The reviewer depends on its inputs.** Without a shell it cannot fetch the branch, run `git diff` or rerun checks. A parent can omit or misstate the diff, the issue or the check output. The reviewer is told to label the parent's results and list what it could not run.
- **Under Orca.** Orca launches Claude Code with `--dangerously-skip-permissions` ([Orca integration](../12-DevOps/Orca-Integration.md#permissions)). The docs say that when the parent runs `bypassPermissions`, `acceptEdits` or auto, "your subagent runs in that same mode and Claude Code ignores the `permissionMode` you set". So `permissionMode` is not set, and under Orca the subagents inherit the bypass. The explicit tool lists still decide which tools each subagent gets. Whether other controls, such as settings deny rules or Claude Code's sandbox, apply under that launch was not tested (#95).
- **FFI and platform roles cannot be exercised on real code yet.** No Cargo workspace, Swift bridge or platform code exists. `platform-ffi` was not run, and the Rust run edited a scratch file outside any crate. Each recorded run happened once, with one model.
- **Delegation by role was tested, but not automatic delegation.** Each prompt named the role ("review subagent", "Rust subagent"), and the parent picked `reviewer` and `rust-core`. Delegation from a task description that names no role was not tested.
- **Some loading was not observed directly.** The stream shows the subagent and its tool calls, not its context. That the reviewer used the preloaded `independent-review` skill is inferred from its report. The docs say subagents also load AGENTS.md as project instructions; that was not checked separately.
- Only macOS and the CLI were tested, not a delegation inside an Orca-launched session.

## Next actions

- #11 and the platform issues: run `rust-core` and `platform-ffi` on real crates with `cargo` checks, and decide whether to split FFI from platform.
- Maintainer decision: a `permissions.deny` rule in project settings, such as one for `git push`, would also apply to subagents. It changes project settings, so it needs approval, and its effect under Orca's bypass is untested (#95).
- Codex re-verifies the findings on this PR as the cross-vendor reviewer.
