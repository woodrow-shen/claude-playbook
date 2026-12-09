# jarvis-os Config

## Overview

Project config for jarvis-os, the agent-native OS experiment.


Agent-native OS experiment: a trusted daemon (`jarvisd-stub`) owns
mic/STT/TTS/policy/audit; an UNTRUSTED agent (`jarvis-agent`, Claude
brain) talks to it over the A9 UDS SEQPACKET protocol. Design history
and ratified decisions live in `docs/design.md`.

## Rules

- [Rule 1: No Chinese in sources](.claude/rules/no-chinese-in-sources.md)
  -- code, scripts, and docs are English-only (ASCII); functional CJK
  strings only as unicode escapes. Check with the grep in the rule file.

## Conventions

- TDD red-green for every behavior change; policy changes update the
  pinned test with a `POLICY CHANGE` comment.
- The brain is never trusted: format, escaping, naming, verification
  live on the daemon side (see `docs/design.md`, STANDING RULE entries).
- Not a git repository (no commits; deploy = rebuild + restart daemon).

## Commands

(none yet)

## Agents

(none yet)
