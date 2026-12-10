# Product vision

Build an independent, privacy-first local writing assistant with Grammarly-like ergonomics, using Rust and native system integration. Working positioning: Your writing. Your models. Your device.

## Principles

- On-device inference; never automatically fall back to cloud.
- User control over models, task-specific preferences and data retention.
- Responsive resident application; deterministic rules before generative inference where appropriate.
- English and Spanish first; macOS Apple Silicon first; portable core for future Windows/Linux support.
- Honest capabilities and measured quality; no claim of full Grammarly parity before validation.

## Feature catalog

P0: spelling, grammar, punctuation, contextual corrections, real-time rule-based suggestions, floating selection toolbar, safe apply/undo, rewrite and clarity, personal dictionary, model discovery/download/selection, local Apple Intelligence option, privacy exclusions.
P1: tone detection/transformation, translation, summarization, shorten/expand, document editor, readability and writing score, explanation, browser integration, benchmark-driven recommendations. Autocomplete is a candidate requiring latency/quality evaluation.
Later: custom writing styles, brand voice, smart replies, general text generation, additional platforms. Plagiarism detection is limited offline without a corpus; AI-text detection is unreliable and not a promised feature.

## MVP

Validated system-wide selection/rewrite and replacement; supported-app matrix; local model manager with Apple and downloadable provider; English grammar and initial Spanish coverage; explicit privacy safeguards. Real-time underlines only where geometry is reliable; otherwise use a safe panel or copy fallback. No forced subscription or per-request cloud charge is part of the design goal, not a finalized commercial/license policy.

Inspired by Grammarly, Apple Writing Tools and Fluid Voice; independent implementation and branding. Review relevant licenses before reuse or distribution.
