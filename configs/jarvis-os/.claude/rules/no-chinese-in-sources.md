---
name: no-chinese-in-sources
description: Code, scripts and docs in jarvis-os stay English-only; functional CJK strings only as unicode escapes
---

# Rule 1: No Chinese in Sources

All code, scripts, and docs in this repository MUST be English-only at
the byte level (ASCII).

## Scope

Applies to: `crates/**/*.rs`, `sidecar/**/*.py`, `docs/**/*.md`,
keyword/config text files, commit messages, and any new source file.

Does NOT apply to: rendered runtime output (the digest HTML pages serve
Chinese UI text to the owner), runtime data (transcripts, audit logs,
STT results), and model keyword files that require non-ASCII tokens.

## Rules

1. Comments and docs: English prose only. Paraphrase owner quotes in
   English instead of quoting Chinese verbatim.
2. Functionally required CJK string literals (zh pipeline test data,
   page UI labels) are allowed only as unicode escapes:
   - Rust normal strings: `"\u{4e2d}\u{8b6f}"`
   - Rust raw strings `r#"..."#` holding JSON: JSON-style `中`
     (the braced Rust form breaks JSON parsing)
   - Python: `"中"`
3. Verification before commit/handoff:
   `grep -rP '[\x{4e00}-\x{9fff}\x{3000}-\x{303f}\x{ff00}-\x{ffef}]' crates/ sidecar/ docs/`
   must return nothing.

## Rationale

Owner directive (2026-12-09, "Rule 1!"): the repository stays fully
English for source hygiene, while the product itself speaks and renders
Chinese at runtime.
