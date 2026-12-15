#!/usr/bin/env bash
# Functional tests for ra2-sequential-auto-smoke skill
# Validates the file structure and content.
set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
FILE="$SCRIPT_DIR/../../configs/openra2-rust/.claude/skills/ra2-sequential-auto-smoke/SKILL.md"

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

echo "=== Tests: ra2-sequential-auto-smoke skill ==="

assert "File exists" test -f "$FILE"
assert "Has name in frontmatter" grep -q '^name: ra2-sequential-auto-smoke' "$FILE"
assert "Has description in frontmatter" grep -q '^description:' "$FILE"
assert "Has when-to-use section" grep -q '## When to use' "$FILE"
assert "Has step design section" grep -q '## Step design' "$FILE"
assert "Has pitfalls section" grep -q '## Pitfalls' "$FILE"
assert "Has checklist section" grep -q '## Checklist' "$FILE"
assert "Assigns team labels" grep -q 'ControlGroup' "$FILE"
assert "Selects the acting unit" grep -q 'select_only' "$FILE"
assert "Holds the camera on the result" grep -q 'STOLEN_HOLD' "$FILE"
assert "Gates orders on a flag, not an exact frame" grep -q 'ordered' "$FILE"
assert "Names the reference smoke" grep -q 'AUTO_STOLEN_UNITS' "$FILE"
assert "Has no emoji" bash -c "! grep -qP '[\x{1F300}-\x{1FAFF}]' '$FILE'"

echo ""
echo "Results: $passed passed, $failed failed"
[[ "$failed" -eq 0 ]]
