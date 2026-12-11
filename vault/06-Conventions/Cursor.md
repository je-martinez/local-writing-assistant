# Cursor project rules

- Date: 2026-12-10
- Issue: [#82](https://github.com/je-martinez/local-writing-assistant/issues/82); base commit `5a3c374`, rule commit `f2499d2`
- Environment: macOS (Darwin 27.2.0), Orca 1.4.304, Cursor Agent (`cursor-agent 2026.12.10-bbb5732`)
- Status: proposed convention, adopted when the maintainer merges it

Cursor reads [AGENTS.md](../../AGENTS.md) natively ([Agent adapters](Agent-Adapters.md)). This note records the minimal project rule added for Cursor, its fresh-clone verification, the `.agents/skills` path check, and the evaluation of Cursor CLI project-level permission rules.

## Project rule

One rule file was added at [`.cursor/rules/cursor-workflow.mdc`](../../.cursor/rules/cursor-workflow.mdc) with `alwaysApply: true`. It covers only what `AGENTS.md` lacks for Cursor's role:

- **Links instead of copies:** points to [AGENTS.md](../../AGENTS.md), [Agent workflow](Agent-Workflow.md), and the shared skills folder [`.agents/skills/`](../../.agents/skills/) instead of naming skills, so new skills need no rule change. The first version listed two skills by name and missed `research` and `qa-check` when #104 added them.
- **Supervised debugging:** diagnose with synthetic fixtures, propose minimal changes, and wait for maintainer confirmation in interactive sessions (or follow the worker spec and `Agent-Workflow.md` when dispatched by Orca).
- **UI work:** follow [Design strategy](../../docs/strategy/Design-Strategy.md) and approved Pencil (`.pen`) frames, record approved frame names/IDs and revision in UI PRs, and keep core logic independent of UI framework choices until the ADR.

## Verification evidence

On 2026-12-10, `cursor-agent 2026.12.10-bbb5732` ran from a throwaway clone of `je-martinez/ai05-cursor-rules` at `f2499d2` (`/tmp/ai05-cursor-verify`, deleted after the run) with Orca session environment variables unset and closed stdin:

```sh
cursor-agent --mode ask --trust -p "List the project instruction files, rules and skills you have loaded, then state what AGENTS.md says about local-only inference and about merges. Do not modify any files."
```

Result:

- **Exit code:** `0`.
- **Workspace cleanliness:** `git status --porcelain --ignored` was empty afterwards.
- **Instructions and rules reported as loaded:** `.cursor/rules/cursor-workflow.mdc` (workspace rule) and `AGENTS.md` (workspace rule), plus the user's Conventional Commits rule. It noted that `cursor-workflow.mdc` links to `vault/06-Conventions/Agent-Workflow.md`, `docs/strategy/Design-Strategy.md`, and `.agents/skills/`.
- **Skills reported:** it reported that `using-superpowers` was injected by hooks and that the remaining skills in the catalog were listed as available but not opened (progressive loading). It did not enumerate the two project skills by path in that answer; [Agent adapters](Agent-Adapters.md) already recorded that Cursor on this machine resolves `implement-issue` and `independent-review` through `.claude/skills/<name>/SKILL.md`.
- **AGENTS.md constraints preserved:** it accurately quoted the local-only inference rule ("Never send captured user writing, prompts, secrets or private data to external tools; synthetic fixtures only. Avoid logging writing content.") and stated that independent review and human approval are required for merges and releases (plus applicable CI checks once #14 is configured).

## Direct `.agents/skills` path check

`cursor-agent --help` (`2026.12.10-bbb5732`) documents no per-invocation flag or environment variable to disable third-party configuration (only `GROK_BUILD_API_KEY`, `CURSOR_API_KEY`, `CURSOR_API_ENDPOINT`, and `NO_OPEN_BROWSER` are documented). User-level settings in `~/.cursor` were not modified. Exercising Cursor's native `.agents/skills` path with third-party configuration off is therefore not possible per invocation on this machine.

## Project-level permission rules evaluation

Inspecting `cursor-agent --help` and the installed `2026.12.10-bbb5732` bundle shows:

- **Project config file:** `cursor-agent` reads `.cursor/cli.json` from the project root.
- **Allow/deny rules:** `.cursor/cli.json` supports a `permissions` object with `allow` and `deny` arrays using tool-pattern entries such as `Shell(...)` (for example, denying `Shell(git push origin main)` or similar shell patterns).
- **Interaction with `--force`:** `cursor-agent --help` documents `-f, --force` as "Force allow commands unless explicitly denied", indicating explicit denies remain active under `--force`.
- **Not configured here:** no `.cursor/cli.json` was added in this PR. Whether to commit a project-level deny list (such as blocking pushes to `main`) is left to the maintainer, and whether `.cursor/cli.json` denies still apply under Orca's full-access integration should be verified in #95.

## Limitations

- The verification output is the agent's own self-report in `--mode ask`; Cursor IDE (editor) rule resolution was not tested separately.
- In the throwaway-clone run, the agent distinguished between opened skills and catalog-listed skills and did not list the two project skills by path; project skill resolution remains as documented in [Agent adapters](Agent-Adapters.md).
- Cursor's direct `.agents/skills` path with third-party configuration off remains untested because `cursor-agent --help` exposes no per-invocation flag or environment variable to toggle it and `~/.cursor` was left untouched.
- `.cursor/cli.json` permission enforcement was evaluated from `--help` and the installed bundle, not executed with a live deny test, because adding permission config is out of scope for #82.

## Next actions

- Maintainer: decide whether to add `.cursor/cli.json` with project-level `permissions.deny` rules (e.g., blocking `git push` to `main`).
- #95: verify whether `.cursor/cli.json` denies are enforced when Orca launches `cursor-agent` under full access.
- Maintainer (optional): test Cursor's direct `.agents/skills` path on a profile with third-party configuration disabled.
