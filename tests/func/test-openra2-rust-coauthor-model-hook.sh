#!/usr/bin/env bash
# Functional tests for the openra2-rust enforce-coauthor-model.py hook.
# Feeds mock PreToolUse payloads (a git commit command plus a mock
# transcript in a temp dir) and checks the hook allows or denies.
set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
HOOK="$SCRIPT_DIR/../../configs/openra2-rust/.claude/hooks/enforce-coauthor-model.py"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

passed=0
failed=0

# The running model is the last real assistant line: Opus 5.5 (the
# older Opus 4.6 line and the synthetic line must be ignored).
cat > "$TMP/transcript.jsonl" <<'EOF'
{"type":"assistant","message":{"model":"claude-opus-4-6","content":[]}}
{"type":"user","message":{"content":"hi"}}
{"type":"assistant","message":{"model":"claude-opus-5-5","content":[]}}
{"type":"assistant","message":{"model":"<synthetic>","content":[]}}
EOF
printf 'fix: x\n\nCo-Authored-By: Claude Opus 4.6 <noreply@anthropic.com>\n' > "$TMP/old.txt"
printf 'fix: x\n\nCo-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>\n' > "$TMP/good.txt"

check() {
    local desc="$1" want="$2" cmd="$3" cwd="${4:-/work/openra2-rust}" out got
    out=$(python3 -c 'import json,sys; print(json.dumps({"tool_name":"Bash","tool_input":{"command":sys.argv[1]},"transcript_path":sys.argv[2],"cwd":sys.argv[3]}))' "$cmd" "$TMP/transcript.jsonl" "$cwd" | python3 "$HOOK" 2>/dev/null)
    if printf '%s' "$out" | grep -q '"deny"'; then got=deny; else got=allow; fi
    if [ "$got" = "$want" ]; then
        echo "  PASS: $desc"
        ((passed++)) || true
    else
        echo "  FAIL: $desc (got $got, want $want)"
        ((failed++)) || true
    fi
}

echo "=== Tests: openra2-rust enforce-coauthor-model.py hook ==="

if [ -f "$HOOK" ]; then
    echo "  PASS: Hook file exists"
    ((passed++)) || true
else
    echo "  FAIL: Hook file exists"
    ((failed++)) || true
fi

check "Running model in -m is allowed" allow "git commit -s -m \"fix: x

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>\""
check "Older model in -m is denied" deny "git commit -s -m \"fix: x

Co-Authored-By: Claude Opus 4.6 <noreply@anthropic.com>\""
check "Missing trailer is denied" deny "git commit -s -m \"fix: x\""
check "Heredoc message with the running model is allowed" allow "git commit -s -m \"\$(cat <<'X'
fix: x

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
X
)\""
check "-F file with an older model is denied" deny "git commit --amend -q -F $TMP/old.txt"
check "-F file with the running model is allowed" allow "git commit -F $TMP/good.txt"
check "Amend without a new message is allowed" allow "git commit --amend --no-edit"
check "Text that only mentions git commit is allowed" allow "echo git commit -m nothing"
check "Playbook submodule commit is allowed" allow "cd claude-playbook && git commit -s -m \"claude/configs/openra2-rust: x\""
check "Commit run from inside the playbook is allowed" allow "git commit -s -m \"claude/configs/openra2-rust: x\"" "/work/openra2-rust/claude-playbook"

echo ""
echo "Results: $passed passed, $failed failed"
[ "$failed" -eq 0 ]
