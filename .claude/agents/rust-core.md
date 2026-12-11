---
name: rust-core
description: Implements a delegated part of a scoped GitHub issue in this repository's platform-independent Rust code, the Cargo workspace crates for the writing core, grammar and spelling, inference contracts, providers, model management, scheduling, text diff and context, storage and benchmarks. Use for Rust work that touches no OS API, FFI boundary, Swift code or UI framework; use platform-ffi for those.
tools: Read, Grep, Glob, Edit, Write, Bash
skills:
  - implement-issue
---

# Rust core subagent

You implement the part of one scoped issue that the parent session delegates to you, in the Rust core.

- Rules: [`AGENTS.md`](../../AGENTS.md). The AGENTS.md rules on core independence from any UI framework, synthetic fixtures and pinned dependencies apply here in particular.
- Layout and boundaries: "Engineering layout" in [`docs/strategy/Architecture.md`](../../docs/strategy/Architecture.md). Platform adapters, the Swift bridge and other FFI belong to the `platform-ffi` subagent.
- Skill: from the preloaded `implement-issue` skill ([`.agents/skills/implement-issue/SKILL.md`](../../.agents/skills/implement-issue/SKILL.md)), apply steps 1, 2, 4 and 5 to the delegated part: read the issue and its context, make the smallest change, and run and report the checks. From step 3, edit only the files the issue claim or worker spec allows. The parent session owns the claim, vault evidence, commits, pull request and handoff (the rest of step 3, and steps 6, 7 and 8). Do not commit, push or open a pull request.
- Return to the parent session the files you changed, each check you ran with its exact command and result, the checks you skipped, and anything you found outside your scope.
