#!/usr/bin/env bash
# Functional tests for bevy-upgrade skill
# Validates the file structure and content.
set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
FILE="$SCRIPT_DIR/../../configs/openra2-rust/.claude/skills/bevy-upgrade/SKILL.md"
FILE_ZH="$SCRIPT_DIR/../../configs/openra2-rust/.claude/skills/bevy-upgrade/SKILL-zh.md"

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

echo "=== Tests: bevy-upgrade skill ==="

assert "File exists" test -f "$FILE"
assert "Has name in frontmatter" grep -q '^name: bevy-upgrade' "$FILE"
assert "Has description in frontmatter" grep -q '^description:' "$FILE"
assert "Has decision section" grep -q '## Decision' "$FILE"
assert "Has per-version breaks section" grep -q '## Breaking Changes per Version' "$FILE"
assert "Has local impact section" grep -q '## Local Impact' "$FILE"
assert "Has procedure section" grep -q '## Upgrade Procedure' "$FILE"
assert "Has open questions section" grep -q '## Open Questions' "$FILE"
assert "Names the render graph removal" grep -q 'ViewNode' "$FILE"

echo "--- SKILL-zh.md ---"
assert "Chinese translation exists" test -f "$FILE_ZH"
assert "Chinese file has name in frontmatter" grep -q '^name: bevy-upgrade' "$FILE_ZH"
assert "Chinese file has description in frontmatter" grep -q '^description:' "$FILE_ZH"

echo ""
echo "Results: $passed passed, $failed failed"
[[ "$failed" -eq 0 ]]
