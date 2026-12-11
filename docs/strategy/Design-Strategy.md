# Design strategy — pen.dev

Status: workflow approved for planning. Versioned .pen files as design source of truth accepted (SD14, 2026-12-11, [Decision journal](Decision-Journal.md)) after the #88 integration and #89 concepts. Design system, MVP screens, handoff and visual validation remain pending (#90–#93).

## Source of truth

Use versioned editable .pen files in design/ for visual specifications, components and interaction states. Keep product requirements in docs/strategy/, technical design implementation evidence in vault/11-Design-System/, and working UI in apps/. No private writing, credentials or unlicensed assets in public design files.

## Workflow

Product requirements -> editable concept alternatives -> design system -> maintainer approval -> design PR -> implementation -> independent visual QA against the running application -> human merge. Record approved frame names/IDs and revision in UI PRs. Use one design owner per file/worktree to reduce conflicts. Research prototypes may precede approved designs.

## Tools and roles

Validate pen.dev desktop and MCP integration with Claude Code and Codex launched through Orca (#95); evaluate Cursor and Antigravity support in the installed versions. Antigravity can explore concepts, Claude Code can establish reusable design components, Codex can implement or independently review, and Cursor supports supervised visual refinement. Use shared skills and human review; no paid API usage without approval. CLI export/snapshot automation is a candidate pending verification. See <https://docs.pen.dev/> and #88.

## Design system and MVP

Semantic color tokens, typography, spacing, radii, motion, icons, reusable components, light/dark mode and accessible states. Prioritize selection toolbar, correction cards, rewrite preview, model manager/downloads, menu bar, settings, privacy and onboarding; document editor later as scoped. Include permission denied, unavailable Apple model, low memory, download progress, error, empty, offline and cancellation states. Verify keyboard navigation, contrast, reduced motion, focus, EN/ES expansion, display scaling and multi-monitor behavior.

## Framework independence

Design concepts can precede #1/#10. Do not assume HTML/CSS exports generate GPUI widgets. Map approved tokens and components into the selected UI framework, with explicit deviations where native behavior requires them. Validate actual rendered screens, not just mockups.

## Repository layout

Proposed design/ subdirectories: branding/, system/, desktop/, overlays/, explorations/, previews/. Keep editable source and approved assets versioned; avoid unnecessary generated exports. Establish one canonical token source and a documented mapping to code; avoid independently maintained conflicting token sets.

## Roadmap

M00 #88 integration (done); M01 #89 research and low-fidelity concepts (done); M02 #90–#92 design system, MVP screens and handoff; M05 #93 visual/accessibility validation. Only a sample and four low-fidelity exploration files exist in design/explorations/; no approved design exists yet.
