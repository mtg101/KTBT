"""Claude Code hook (PostToolUse on Edit|Write, .claude/settings.json): after a .gd file in the
project is changed, Godot checks it parses, headless (--check-only, about 2 seconds). Warnings are
errors in this project, so an unused variable or a shadowed name shows up here too. --check-only
runs without the autoloads (Game), so a script using one is checked again as a copy with a stand-in
for each (in .godot/hook_check/, out of git, the line numbers kept). If it doesn't parse, the errors
go back to Claude (exit 2, on stderr) so it fixes them before going on; otherwise nothing is said.
Reads the hook's JSON on stdin; also runs by hand: python tools/check_gd_parse.py <file.gd>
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
    found = check(godot, res)
    if found and autoload_unknown(found):
        found = check_copy(godot, full, res)
    if found is None:
        return 1  # (couldn't run: shown, not blocking)
    if not found:
        return 0
    print("%s doesn't parse (Godot --check-only):\n%s" % (res, "\n".join(found[:20])), file=sys.stderr)
    return 2


def check(godot, res):
    """Godot's --check-only on a script: its errors ([] if none), or None if it couldn't run."""
    try:
        run = subprocess.run([godot, "--headless", "--path", ROOT, "--check-only", "--script", res],
            capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=60)
    except (OSError, subprocess.TimeoutExpired) as e:
        print("GDScript parse check couldn't run: %s" % e, file=sys.stderr)
        return None
    if run.returncode == 0:
        return []
    lines = (run.stdout + run.stderr).splitlines()
    found = []
    for i, line in enumerate(lines):
        if "SCRIPT ERROR" in line or "Parse Error" in line:
            where = lines[i + 1].strip() if i + 1 < len(lines) else ""
            found.append(line.strip() + ("\n   " + where if where.startswith("at:") else ""))
    return found or ([l for l in lines if "ERROR" in l][:10] or lines[-10:])


def autoloads():
    """The project's autoloads' names (project.godot's [autoload])."""
    names, inside = [], False
    with open(os.path.join(ROOT, "project.godot"), encoding="utf-8") as f:
        for line in f:
            line = line.strip()
            if line.startswith("["):
                inside = line == "[autoload]"
            elif inside and "=" in line:
                names.append(line.split("=", 1)[0].strip())
    return names


def autoload_unknown(found):
    """Whether Godot stopped at an autoload it didn't know (it stops at the first unknown name)."""
    names = autoloads()
    if not names:
        return False
    pattern = re.compile(r"Identifier not found: (%s)\b" % "|".join(map(re.escape, names)))
    return any(pattern.search(e) for e in found)


def check_copy(godot, full, res):
    """A copy of the script in .godot/hook_check/, each autoload added at the end as an untyped
    static var (the line numbers kept; static so static functions see it too) and its class_name
    blanked (or it'd clash with the real one): its errors, named as the real script's."""
    with open(full, encoding="utf-8") as f:
        text = f.read()
    text = re.sub(r"(?m)^class_name\s.*$", "", text)
    text = text.rstrip("\n") + "\n\n" + "".join("static var %s  # (the hook's stand-in for the autoload)\n" % n for n in autoloads())
    folder = os.path.join(ROOT, ".godot", "hook_check")
    os.makedirs(folder, exist_ok=True)
    name = os.path.basename(full)
    copy = os.path.join(folder, name)
    with open(copy, "w", encoding="utf-8", newline="") as f:
        f.write(text)
    copy_res = "res://.godot/hook_check/" + name
    try:
        found = check(godot, copy_res)
    finally:
        os.remove(copy)
    if found is None:
        return None
    return [e.replace(copy_res, res) for e in found]


if __name__ == "__main__":
    sys.exit(main())
