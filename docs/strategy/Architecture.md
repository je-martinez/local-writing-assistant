# Architecture and platform strategy

## Candidate architecture

UI shell -> Rust writing core -> task scheduler / text revision & diff -> rules engine and model router -> provider adapters.
Platform adapters own capture, permissions, focus, geometry, safe replacement and overlays. UI must not leak framework-specific types into the core.

## Desktop decision

GPUI + GPUI Component is a promising Rust-first UI candidate; Tauri 2 + React/TypeScript is the mature alternative; Tauri + native AppKit panels is a third candidate. No final framework choice yet. Issue #1 requires comparable release-mode prototypes, aggregate process memory including WebView subprocesses, idle CPU/GPU/energy, warm/cold latency, repeated show/hide, fullscreen/Spaces/multiple displays, focus retention and concurrent Metal inference. Targets (not measured): <100 MB idle without loaded LLM, <0.5% idle CPU, <50 ms warm overlay, <1 s cold start. Record hardware, versions and limitations; choose via ADR.

## Platform integration

macOS AXUIElement/AXObserver, selected text/range and bounds when supported; AppKit non-activating panels and click-through underlines, coordinate conversion across displays. Never assume every editor exposes text or bounds. Exclude secure/unknown-sensitive fields as appropriate, validate revision/focus before edits, preserve formatting and undo when supported, explicit copy fallback. Browser WebExtensions/native messaging with allowlisted origins; rich editors require dedicated adapters. VS Code/Cursor extension is a future candidate. Windows UI Automation and Linux AT-SPI/Wayland constraints require later research.

## Engineering layout

Cargo workspace with writing-core, grammar/spelling, inference contracts, provider crates, model manager/router/downloader, hardware detection, scheduling, text diff/context, platform adapters, SQLite storage and benchmarks. Native Swift bridge for Apple APIs. UI shell and browser extension separate. Tokio for async; local tracing with redaction; typed contracts and Unicode byte/scalar/UTF-16 mappings. Avoid premature abstraction beyond tested interfaces.

## Research

Issues #1–#10 gate technical decisions; #11–#19 establish core. Candidate projects: <https://gpui.rs/>, <https://v2.tauri.app/>, <https://github.com/longbridge/gpui-component>, <https://github.com/Automattic/harper>, <https://github.com/ggml-org/llama.cpp>. Verify current APIs and licensing before implementation.
