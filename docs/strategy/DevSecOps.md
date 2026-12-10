# DevSecOps and distribution

## CI/CD

GitHub Actions: Rustfmt, Clippy, unit/integration tests, build matrix, dependency/license and workflow checks; add Swift/UI checks when framework selected. macOS Apple Silicon target; portable core tests on Linux/Windows. Hosted CI does not establish actual desktop/Metal/Apple Intelligence compatibility. Trusted physical tests for these cases; never run untrusted fork code on self-hosted hardware.

CodeRabbit (#15): authorize app, validate open-source eligibility and schema-valid config; review unsafe Rust/FFI, concurrency, AX focus, privacy, tests, licenses. Advisory; not replacement for CI or human approval.
Dependabot (#58): Cargo/Actions plus adopted supported ecosystems; group routine updates, prioritize security, review major/runtime/model changes manually; no blind automerge.
Security: cargo-deny/RustSec, cargo-audit as useful, CodeQL where supported, secret scanning/push protection, Gitleaks, actionlint, zizmor. Least permissions, pin actions to full SHA, isolate trusted release workflows from PRs, documented exceptions.
Quality: cargo-llvm-cov and relevant Swift coverage; regression baselines; Markdown/link validation, issue/PR templates, contributor/security docs, path labels and branch protection without solo-maintainer deadlock.

## Release

Choose one versioning authority (release-please or git-cliff/cargo-release combination as appropriate). Draft release notes, human approval, trusted refs, macOS packaging, Developer ID signing, hardened runtime, notarization/stapling, clean-machine smoke tests, checksums and SBOM/provenance where available. Signed updates with opt-out/offline behavior. Credentials never in repo. No release before license and security review.

## Cadence (proposal)

PR: checks and review. Main: integration/draft release. Scheduled: advisory scans and dependency maintenance; synthetic regression checks; hardware benchmarks on controlled schedule. Tune costs and time after measurement; do not require paid services without approval.

Issues #14–#15, #52–#71. Tool installation, actual settings, free-tier eligibility and runner capabilities remain to be validated.
