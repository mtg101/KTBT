"""Claude Code hook (PostToolUse on Edit|Write, .claude/settings.json): after a .gd file in the
project is changed, Godot checks it parses, headless (--check-only, about 2 seconds). Warnings are
errors in this project, so an unused variable or a shadowed name shows up here too. If it doesn't
parse, the errors go back to Claude (exit 2, on stderr) so it fixes them before going on; otherwise
nothing is said. Reads the hook's JSON on stdin; also runs by hand: python tools/check_gd_parse.py <file.gd>
"""
import json
import os
import re
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def main() -> int:
    if len(sys.argv) > 1:
        path = sys.argv[1]
    else:
        try:
            payload = json.load(sys.stdin)
        except ValueError:
            return 0
        tool_input = payload.get("tool_input") or {}
        path = tool_input.get("file_path") or (payload.get("tool_response") or {}).get("filePath") or ""
    if not path.lower().endswith(".gd"):
        return 0
    full = os.path.abspath(path)
    rel = os.path.relpath(full, ROOT)
    if rel.startswith("..") or not os.path.isfile(full):
        return 0  # (not this project's, or gone)
    with open(os.path.join(ROOT, "tools", "godot_path.txt"), encoding="utf-8") as f:
        godot = f.read().strip()
    res = "res://" + rel.replace(os.sep, "/")
    try:
        run = subprocess.run([godot, "--headless", "--path", ROOT, "--check-only", "--script", res],
            capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=60)
    except (OSError, subprocess.TimeoutExpired) as e:
        print("GDScript parse check couldn't run: %s" % e, file=sys.stderr)
        return 1  # (shown, not blocking)
    if run.returncode == 0:
        return 0
    lines = (run.stdout + run.stderr).splitlines()
    found = []
    for i, line in enumerate(lines):
        if "SCRIPT ERROR" in line or re.search(r"Parse Error", line):
            where = lines[i + 1].strip() if i + 1 < len(lines) else ""
            found.append(line.strip() + ("\n   " + where if where.startswith("at:") else ""))
    if not found:
        found = [l for l in lines if "ERROR" in l][:10] or lines[-10:]
    print("%s doesn't parse (Godot --check-only):\n%s" % (res, "\n".join(found[:20])), file=sys.stderr)
    return 2


if __name__ == "__main__":
    sys.exit(main())
