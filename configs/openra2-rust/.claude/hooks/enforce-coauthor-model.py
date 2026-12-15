#!/usr/bin/env python3
"""Enforce: a `git commit` in the openra2-rust repo carries a
`Co-Authored-By: Claude <Model> <noreply@anthropic.com>` trailer that
names the model running this session, not a hard-coded one.

Why a Claude Code hook and not a git hook: git hooks cannot see which
model wrote the commit (nothing in the environment says so), and the
pre-commit hook runs before the message exists. Claude Code passes
this hook `transcript_path`; every assistant line of the transcript
records its `message.model` (e.g. `claude-opus-5-5`), so the latest
one names the running model.

Checked: `git commit` with `-m` (inline or heredoc) or `-F <file>`.
Skipped: commits without a new message (`--amend --no-edit`), commits
in the claude-playbook submodule (named in the command or the shell's
`cwd`; its own convention has no trailer),
and a transcript without a model (nothing to compare against).

Wired in `.claude/settings.json` under `hooks.PreToolUse` matcher
"Bash".
"""
import json
import re
import shlex
import sys

COMMIT_RE = re.compile(r"(^|[;&|\n])\s*git\s+(-C\s+\S+\s+)?commit\b")
TRAILER_RE = re.compile(r"Co-Authored-By:\s*Claude ([^<\n]+?)\s*<noreply@anthropic\.com>")


def model_name(model_id):
    """`claude-opus-5-5` -> `Opus 5.5`; `claude-sonnet-4-5-20250929`
    -> `Sonnet 4.5`; `claude-fable-5-2[1m]` -> `Fable 5.2`."""
    m = re.sub(r"\[.*\]$", "", model_id.strip())
    m = re.sub(r"^claude-", "", m)
    parts = [p for p in m.split("-") if p and not re.fullmatch(r"\d{8}", p)]
    if not parts:
        return None
    family = parts[0].capitalize()
    version = ".".join(p for p in parts[1:] if p.isdigit())
    return f"{family} {version}" if version else family


def running_model(transcript_path):
    """The model of the last assistant line of the transcript."""
    try:
        with open(transcript_path, "rb") as f:
            f.seek(0, 2)
            size = f.tell()
            f.seek(max(0, size - 4 * 1024 * 1024))
            lines = f.read().decode("utf-8", "replace").splitlines()
    except OSError:
        return None
    for line in reversed(lines):
        if '"assistant"' not in line or '"model"' not in line:
            continue
        try:
            entry = json.loads(line)
        except ValueError:
            continue
        model = (entry.get("message") or {}).get("model")
        if entry.get("type") == "assistant" and model and not model.startswith("<"):
            return model
    return None


def message_text(cmd):
    """The commit message text the command gives, or None when it gives
    none (the message stays as it is)."""
    try:
        tokens = shlex.split(cmd, posix=True)
    except ValueError:
        tokens = cmd.split()
    for i, tok in enumerate(tokens):
        path = None
        if tok in ("-F", "--file") and i + 1 < len(tokens):
            path = tokens[i + 1]
        elif tok.startswith("--file="):
            path = tok.split("=", 1)[1]
        if path:
            try:
                with open(path, encoding="utf-8") as f:
                    return f.read()
            except OSError:
                return None
    if re.search(r"(^|\s)(-m|--message)(\s|=)|\s-[a-zA-Z]*m\s", cmd):
        return cmd
    return None


def deny(reason):
    print(json.dumps({"hookSpecificOutput": {"hookEventName": "PreToolUse", "permissionDecision": "deny", "permissionDecisionReason": reason}}))
    print(f"BLOCKED: {reason}", file=sys.stderr)
    sys.exit(2)


def main():
    try:
        payload = json.load(sys.stdin)
    except ValueError:
        return
    cmd = (payload.get("tool_input") or {}).get("command", "")
    # The playbook submodule: named in the command, or the shell already
    # inside it (`cwd`).
    in_playbook = "claude-playbook" in cmd or "claude-playbook" in (payload.get("cwd") or "")
    if not COMMIT_RE.search(cmd) or in_playbook:
        return
    text = message_text(cmd)
    if text is None:
        return
    model = running_model(payload.get("transcript_path") or "")
    name = model_name(model) if model else None
    if not name:
        return
    want = f"Co-Authored-By: Claude {name} <noreply@anthropic.com>"
    found = TRAILER_RE.findall(text)
    if found == [name]:
        return
    got = ", ".join(f"Claude {f}" for f in found) if found else "no Co-Authored-By trailer"
    deny(f"Commit trailer must name the running model ({model}): end the message with `{want}` (then the -s sign-off). Found: {got}.")


if __name__ == "__main__":
    main()
