#!/usr/bin/env bash
# Functional tests for ra2-render-architecture skill
# Validates the file structure and content.
set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
FILE="$SCRIPT_DIR/../../configs/openra2-rust/.claude/skills/ra2-render-architecture/SKILL.md"
FILE_ZH="$SCRIPT_DIR/../../configs/openra2-rust/.claude/skills/ra2-render-architecture/SKILL-zh.md"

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

echo "=== Tests: ra2-render-architecture skill ==="

assert "File exists" test -f "$FILE"
assert "Has name in frontmatter" grep -q '^name: ra2-render-architecture' "$FILE"
assert "Has description in frontmatter" grep -q '^description:' "$FILE"
assert "Has stock depth model section" grep -q '## Stock RA2 / YR Depth Model' "$FILE"
assert "Has Bevy facts section" grep -q '## Bevy 0.15 Facts' "$FILE"
assert "Has recommended design section" grep -q '## Recommended Design' "$FILE"
assert "Has open questions section" grep -q '## Open Questions' "$FILE"
assert "Cites the voxel blit path" grep -q 'Techno_Blit_Voxel' "$FILE"

echo "--- SKILL-zh.md ---"
assert "Chinese translation exists" test -f "$FILE_ZH"
assert "Chinese file has name in frontmatter" grep -q '^name: ra2-render-architecture' "$FILE_ZH"
assert "Chinese file has description in frontmatter" grep -q '^description:' "$FILE_ZH"

echo ""
echo "Results: $passed passed, $failed failed"
[[ "$failed" -eq 0 ]]
