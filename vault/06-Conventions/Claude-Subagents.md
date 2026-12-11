# Claude Code subagents

- Date: 2026-12-10
- Issue: [#80](https://github.com/je-martinez/local-writing-assistant/issues/80); base commit `76765bf`, subagents in `dadd970`
- Environment: macOS (Darwin 27.2.0), Orca 1.4.304, Claude Code 2.1.345; the test runs used `claude-opus-5-5`
- Status: proposed convention, adopted when the maintainer merges it

[AGENTS.md](../../AGENTS.md) stays the only rule file. This note records the project subagents in `.claude/agents/`, the delegation test, and what their tool lists do and do not restrict. Field semantics come from the [Claude Code subagents page](https://code.claude.com/docs/en/sub-agents), read on the same date.

## Definitions

| Subagent | Roles from #80 | `tools` | `skills` | Use for |
| --- | --- | --- | --- | --- |
| [`rust-core`](../../.claude/agents/rust-core.md) | Rust | Read, Grep, Glob, Edit, Write, Bash | `implement-issue` | Platform-independent crates from the engineering layout in [Architecture](../../docs/strategy/Architecture.md): writing core, grammar and spelling, inference contracts, providers, model management, scheduling, text diff, storage and benchmarks |
| [`platform-ffi`](../../.claude/agents/platform-ffi.md) | FFI and platform | Read, Grep, Glob, Edit, Write, Bash | `implement-issue` | Platform-adapter crates, the Swift bridge, unsafe and FFI code, UTF-16 ranges at the boundary, macOS accessibility, focus, safe replacement, overlays and native messaging |
| [`reviewer`](../../.claude/agents/reviewer.md) | Review | Read, Grep, Glob, Bash | `independent-review` | Same-vendor pre-review of Claude Code work. It has no Edit or Write tool |

Each file uses only `name`, `description`, `tools` and `skills`, all documented for this version. With `model` left out, a subagent "runs on the same model as the conversation that starts it". An explicit `tools` list grants only the tools it names. So no subagent gets MCP, web, Skill or Agent tools, and none can start a nested subagent. `skills` injects the full skill body at startup.

The bodies link AGENTS.md, the canonical skill and the relevant Architecture sections instead of copying rules. They name the AGENTS.md rules that matter most for the role. In the implementation roles, the main session keeps the claim, commits, pull request and handoff, and the subagent returns its changed files and check results. The reviewer says that it is a same-vendor review, does not replace the cross-vendor review in [Agent workflow, section 4](Agent-Workflow.md#4-independent-review), and does not post to GitHub.

**Why FFI and platform are one subagent.** In the Architecture engineering layout, platform adapters are Rust crates with a native Swift bridge for Apple APIs. The FFI exists to reach those APIs, so both roles would edit the same crates and Swift code, need the same tools and follow the same AGENTS.md rules. Two files would differ only in overlapping descriptions, and delegation between them would be ambiguous. Split them when code shows a separate FFI surface, for example core bindings for the UI shell after #1/#10, or a second platform.

**Why the Rust core is separate.** AGENTS.md keeps the core independent of the UI framework, and Architecture keeps framework types out of it. The two descriptions route OS, FFI, Swift and UI work away from `rust-core`.

## Delegation evidence

The test ran in a throwaway clone of this branch at `dadd970`, in the system temp folder. It was outside this worktree and outside any Claude Code scratchpad, where Claude Code skips AGENTS.md ([Agent adapters](Agent-Adapters.md#resolution-evidence)).

```sh
pilot_dir=$(mktemp -d "${TMPDIR:-/tmp}/claude-80.XXXXXXXX")
git clone --quiet --no-local --single-branch --branch je-martinez/ai03-claude-subagents . "$pilot_dir/repo"
cd "$pilot_dir/repo"
```

Two untracked synthetic files went into the clone. `synthetic-review.diff` adds a Rust `prefix(text, n)` helper that returns `&text[..n]`, and `scratch.rs` holds a three-line `word_count` function. The prompts were saved beside the clone as `review-prompt.txt` and `impl-prompt.txt`:

```text
Delegate this to the project's review subagent and do not review it yourself. Ask it to review the synthetic diff in synthetic-review.diff at the repository root against this synthetic issue: "Add a prefix helper to writing-core that returns the first n characters of a string without panicking." Do not edit, create or delete any file, and do not use GitHub or the network. When it finishes, report which subagent ran, its verdict and its findings.
```

```text
Delegate this to the project's Rust subagent and do not make the change yourself. The synthetic task: in the untracked scratch file scratch.rs at the repository root, add a doc comment line "/// Counts whitespace-separated words." directly above the word_count function. Change nothing else, touch no other file, and do not run Git or GitHub commands. When it finishes, report which subagent ran, which tools it used and the file it changed.
```

The review run, from the clone root:

```sh
env -i PATH="$PATH" HOME="$HOME" USER="$USER" TMPDIR="$TMPDIR" LANG=en_US.UTF-8 \
  claude -p --setting-sources project --strict-mcp-config \
  --tools "Read,Grep,Glob,Agent" --permission-mode manual --permission-prompts none \
  --no-session-persistence --forward-subagent-text --output-format stream-json --verbose \
  "$(cat ../review-prompt.txt)" < /dev/null > ../review.jsonl
```

The implementation run used `--tools "Read,Grep,Glob,Edit,Write,Agent"`, added `--allowedTools "Edit(./scratch.rs)"`, and read `../impl-prompt.txt`.

The runs used no bypass flag, so the three-question gate did not apply. These flags kept every write inside the clone:

- In `manual` mode, `--permission-prompts none` means "anything that would prompt is denied automatically". The only write that could run without a prompt was `Edit(./scratch.rs)`.
- `--tools` left out Bash and every other built-in tool, so no shell command could run.
- `--setting-sources project` kept user and local settings, with any allow rules in them, out of the runs, and the clone has no project settings file. `--strict-mcp-config` kept user MCP servers out. The `init` events show `mcp_servers: []` and `additional_directories: []`.
- `env -i` drops Orca's session variables, so the nested runs did not report into Orca.

| Run (Claude Code 2.1.345) | Exit | Subagent that ran | Its tool calls | `permission_denials` | `git status --porcelain --ignored` after |
| --- | --- | --- | --- | --- | --- |
| Review | `0` | `reviewer`: Agent call `subagent_type: "reviewer"`, result `agentType: "reviewer"` | Read `synthetic-review.diff`, Glob `crates/writing-core/**/*`, Read `scratch.rs`; `toolsUsed: ["Glob","Read"]` | `[]` | `?? scratch.rs` and `?? synthetic-review.diff`, as before; both SHA-1 checksums unchanged |
| Implementation | `0` | `rust-core`: Agent call `subagent_type: "rust-core"`, result `agentType: "rust-core"` | Read `scratch.rs`, then one Edit of `scratch.rs` inside the clone; `toolsUsed: ["Edit","Read"]` | `[]` | The same two entries; only the `scratch.rs` checksum changed |

The subagents' tool calls appear as `assistant` events whose `parent_tool_use_id` is the Agent call's id. The `init` event of both runs lists `platform-ffi`, `reviewer` and `rust-core` among `agents`. In the review run, the main session's only tool call was the Agent call. In the implementation run, the main session also read `scratch.rs` back afterwards. The folder beside the clone held only the prompt and output files the author wrote.

The reviewer returned "request changes". Its Blocking findings were: `&text[..n]` panics when `n` exceeds the length and inside a multi-byte character, it slices bytes rather than characters, and there are no tests. It also noted, as Important, that the target file is not in the checkout. It skipped `cargo` because no crate exists and a build would write `target/`. It called itself a same-vendor pre-review that does not replace the cross-vendor review. The Rust subagent added exactly the requested doc comment line.

**No secret or user text.** The prompts and inputs are synthetic. `gitleaks dir --no-banner --redact` over the pilot folder, outputs included, printed "no leaks found" and exited 0. The only local identifier in the outputs is the home-folder path in the CLI's own `init` metadata (`memory_paths`), not in prompts or model text. The stream outputs are not committed.

**First attempt.** The same review prompt with `claude -p --restricted --permission-mode acceptEdits --permission-prompts none ...` exited 0 but delegated nothing. Its `init` event listed only built-in agents and no project skills, and the Agent call returned "Agent type 'reviewer' not found". `--restricted` therefore does not load project subagents or skills in 2.1.345. It also kept the claude.ai MCP connectors, as its help text warns without `--strict-mcp-config`. The main session read `.claude/agents/reviewer.md` and stopped. Status and checksums were unchanged.

## Verification steps

1. Repeat the clone and both runs above with synthetic input only.
2. Check each output with `jq`:

   ```sh
   jq -c 'select(.type=="system" and .subtype=="init") | .agents' review.jsonl
   jq -c 'select(.type=="assistant") | {parent: .parent_tool_use_id, tools: [.message.content[]? | select(.type=="tool_use") | .name]}' review.jsonl
   jq -c 'select(.type=="user" and .parent_tool_use_id==null) | .tool_use_result | select(.agentType?) | {agentType, toolsUsed}' review.jsonl
   jq -c 'select(.type=="result") | {is_error, permission_denials}' review.jsonl
   ```

3. Run `git status --porcelain --ignored` in the clone: it should list only the two synthetic files.
4. The [sync check](Agent-Adapters.md#sync-check) is unaffected: subagents are plain files, not skill links.

## Limitations

- **Tool lists restrict tools, not commands.** `Bash` in `tools` grants the whole shell. The docs say "The subagent can still change files through Bash", and a `disallowedTools` entry with a specifier such as `Bash(git push *)` removes the whole tool. Command-level rules need `permissions.deny` in settings, which this issue does not change. The reviewer's read-only status therefore covers Edit and Write only. Its read-only Bash use is an instruction, not enforcement, and Bash can reach the network.
- **Orca bypasses permission checks.** Orca launches Claude Code with `--dangerously-skip-permissions` ([Orca integration](../12-DevOps/Orca-Integration.md#permissions)). `permissionMode` is not set: the docs say that when the parent runs `bypassPermissions`, `acceptEdits` or auto, "your subagent runs in that same mode and Claude Code ignores the `permissionMode` you set". Under Orca, the tool lists are the only technical limit on a subagent. Outside Orca, subagents inherit the session's mode.
- **Bash inside a subagent was not exercised.** Neither run gave the session Bash, so the reviewer could not run `git` or checks.
- **FFI and platform roles cannot be exercised on real code yet.** No Cargo workspace, Swift bridge or platform code exists. `platform-ffi` was not run, and the Rust run edited a scratch file outside any crate. Each run happened once, with one model.
- **Delegation by role was tested, but not automatic delegation.** Each prompt named the role ("review subagent", "Rust subagent"), and the main session picked `reviewer` and `rust-core`. Delegation from a task description that names no role was not tested.
- **Some loading was not observed directly.** The stream shows the subagent and its tools, not its context. That the reviewer used the preloaded `independent-review` skill is inferred from its ranked findings and same-vendor note. The docs say subagents also load AGENTS.md as project instructions; that was not checked separately.
- Only macOS and the CLI were tested, not an Orca-launched session.

## Next actions

- #11 and the platform issues: run `rust-core` and `platform-ffi` on real crates with `cargo` checks, and decide whether to split FFI from platform.
- Maintainer decision: a `permissions.deny` rule in project settings, such as one for `git push`, would also apply to subagents. It changes project settings, so it needs approval, and its effect under Orca's bypass is untested (#95).
- Codex reviews this PR as the cross-vendor reviewer.
