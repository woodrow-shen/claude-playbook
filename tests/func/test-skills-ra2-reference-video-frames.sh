#!/usr/bin/env bash
# Functional tests for ra2-reference-video-frames skill
# Validates the file structure and content.
set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
FILE="$SCRIPT_DIR/../../configs/openra2-rust/.claude/skills/ra2-reference-video-frames/SKILL.md"

passed=0
failed=0

assert() {
    local desc="$1"
    shift
    if "$@" >/dev/null 2>&1; then
        echo "  PASS: $desc"
        ((passed++)) || true
    else
        echo "  FAIL: $desc"
        ((failed++)) || true
    fi
}

echo "=== Tests: ra2-reference-video-frames skill ==="

assert "File exists" test -f "$FILE"
assert "Has name in frontmatter" grep -q '^name: ra2-reference-video-frames' "$FILE"
assert "Has description in frontmatter" grep -q '^description:' "$FILE"
assert "Has rules section" grep -q '## Rules' "$FILE"
assert "Has download step" grep -q '## Step 2: Download the time window' "$FILE"
assert "Has frame extraction step" grep -q '## Step 3: Extract frames' "$FILE"
assert "Downloads only a section" grep -q -- '--download-sections' "$FILE"
assert "Installs nothing system-wide" grep -q 'virtual environment' "$FILE"

echo ""
echo "Results: $passed passed, $failed failed"
[[ "$failed" -eq 0 ]]
