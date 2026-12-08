"""Makes a release and uploads it to the game's itch.io page (PLAN: pretending to release it).

  python tools/release.py --dry-run    export and pack it into build/windows, but don't upload
  python tools/release.py              the same, then push it with butler to the page's windows channel
  python tools/release.py --no-export  pack and push what's already exported
  python tools/release.py --page       only write the page's fields into docs/release/itch/, a file each

The export is Godot's, headless, from export_presets.cfg's "Windows Desktop" preset. Beside the game go
ffmpeg (the share clips), the licences and the players' README (docs/release/README.txt, its {version}
and {source} filled in: the source from git's remote, so no account's written into the repo). The version
is the game's (project.godot, as the game shows it), with the day and the commit it was built from. butler is itch's uploader, in
tools/butler/ (not in git); it's logged in once by hand (tools\\butler\\butler.exe login). The page,
user/game, is the one line of tools/itch_target.txt (not in git). The page stays as it is: a draft page
stays a draft, and nobody can download from it.
"""
import argparse
import datetime
import html
import os
import re
import shutil
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BUILD = os.path.join(ROOT, "build", "windows")
BUTLER = os.path.join(ROOT, "tools", "butler", "butler.exe")
CHANNEL = "windows"


def read_line(path: str) -> str:
	with open(path, encoding="utf-8") as f:
		return f.read().strip()


def git(*args: str) -> str:
	return subprocess.run(["git", *args], cwd=ROOT, capture_output=True, text=True, check=True).stdout.strip()


def version() -> str:
	"""The game's version (project.godot's application/config/version, as the game shows it), then the
	day and commit it was built from ("+changes" if anything's not committed): "0.1.0 (2026-12-08, 5584ad6)"."""
	with open(os.path.join(ROOT, "project.godot"), encoding="utf-8") as f:
		number = re.search(r'^config/version="([^"]+)"', f.read(), re.M).group(1)
	changed = git("status", "--porcelain", "--untracked-files=no") != ""
	return "%s (%s, %s%s)" % (number, datetime.date.today().isoformat(), git("rev-parse", "--short", "HEAD"), "+changes" if changed else "")


def source_link() -> str:
	url = git("remote", "get-url", "origin")
	if url.startswith("git@github.com:"):
		url = "https://github.com/" + url[len("git@github.com:"):]
	return url[:-4] if url.endswith(".git") else url


def export() -> None:
	if os.path.isdir(BUILD):
		shutil.rmtree(BUILD)
	os.makedirs(BUILD)
	godot = read_line(os.path.join(ROOT, "tools", "godot_path.txt"))
	print("Exporting (Godot, headless)...", flush=True)
	done = subprocess.run([godot, "--headless", "--path", ROOT, "--export-release", "Windows Desktop", os.path.join(BUILD, "KTBT.exe")],
		capture_output=True, text=True, encoding="utf-8", errors="replace")
	for name in ("KTBT.exe", "KTBT.pck"):
		if not os.path.isfile(os.path.join(BUILD, name)):
			print(done.stdout[-3000:] + done.stderr[-3000:])
			sys.exit("release: the export made no %s (Godot's exit %d)" % (name, done.returncode))


def pack(ver: str) -> None:
	shutil.copytree(os.path.join(ROOT, "ffmpeg"), os.path.join(BUILD, "ffmpeg"), dirs_exist_ok=True)
	shutil.copy(os.path.join(ROOT, "LICENSE"), os.path.join(BUILD, "LICENSE.txt"))
	shutil.copy(os.path.join(ROOT, "LICENSE-ASSETS.md"), os.path.join(BUILD, "LICENSE-ASSETS.md"))
	readme = read_line(os.path.join(ROOT, "docs", "release", "README.txt")) + "\n"
	readme = readme.replace("{version}", ver).replace("{source}", source_link())
	with open(os.path.join(BUILD, "README.txt"), "w", encoding="utf-8", newline="\r\n") as f:
		f.write(readme)
	total = sum(os.path.getsize(os.path.join(d, n)) for d, _, names in os.walk(BUILD) for n in names)
	print("Packed: %s, %.0f MB, version %s" % (", ".join(sorted(os.listdir(BUILD))), total / 1048576, ver), flush=True)


def push(ver: str) -> int:
	target_file = os.path.join(ROOT, "tools", "itch_target.txt")
	if not os.path.isfile(BUTLER):
		sys.exit("release: no butler in tools/butler/ (itch's download: broth.itch.zone/butler)")
	if not os.path.isfile(target_file):
		sys.exit("release: no tools/itch_target.txt (one line: user/game)")
	target = "%s:%s" % (read_line(target_file), CHANNEL)
	print("Pushing to %s with butler..." % target, flush=True)
	code = subprocess.run([BUTLER, "push", BUILD, target, "--userversion", ver.split(" ")[0]]).returncode
	if code == 0:
		subprocess.run([BUTLER, "status", target])
	return code


def inline(text: str) -> str:
	"""itch_fields.md's inline marks as HTML: `code`, **bold**, *italic*, [words](link)."""
	text = html.escape(text, quote=False)
	text = re.sub(r"`(.+?)`", r"<code>\1</code>", text)
	text = re.sub(r"\*\*(.+?)\*\*", r"<strong>\1</strong>", text)
	text = re.sub(r"\*(.+?)\*", r"<em>\1</em>", text)
	return re.sub(r"\[(.+?)\]\((.+?)\)", r'<a href="\2">\1</a>', text)


def rich(lines: list) -> str:
	"""A field's lines as HTML: a line all in bold a heading, "- " and "1. " lists, the rest paragraphs."""
	out, in_list = [], ""  # (the list open: "ul", "ol" or none)
	for line in lines:
		line = line.strip()
		numbered = re.match(r"\d+\. ", line)
		kind = "ul" if line.startswith("- ") else ("ol" if numbered else "")
		if in_list != "" and kind != in_list:
			out.append("</%s>" % in_list)
			in_list = ""
		if line == "":
			continue
		if kind != "":
			if in_list == "":
				out.append("<%s>" % kind)
				in_list = kind
			out.append("<li>%s</li>" % inline(line[numbered.end():] if numbered else line[2:]))
			continue
		heading = re.fullmatch(r"\*\*([^*]+)\*\*", line)
		out.append("<h2>%s</h2>" % html.escape(heading.group(1)) if heading else "<p>%s</p>" % inline(line))
	if in_list != "":
		out.append("</%s>" % in_list)
	return "\n".join(out)


# itch_fields.md's fields, each to a file of its own in docs/release/itch/, numbered in the order of itch's
# Edit game page: only what goes into the field (plain text, or HTML for itch's <> view).
FIELD_FILES = {
	"Short description or tagline": "01_short_description.txt",
	"Uploads: the Windows file's display name": "02_upload_display_name.txt",
	"Description": "03_description.html",
	"Tags": "04_tags.txt",
	"Statement of AI usage": "05_ai_statement.txt",
	"Download & install instructions": "06_download_install_instructions.html",
	"Gameplay video or trailer": "07_trailer_link.txt",
}


def write_page() -> str:
	"""itch_fields.md's fields written to docs/release/itch/, one file each, beside the pictures
	(tools/art/itch_art.py). The text files aren't in git: the description carries the source link."""
	source = read_line(os.path.join(ROOT, "docs", "release", "itch_fields.md")).replace("{source}", source_link())
	folder = os.path.join(ROOT, "docs", "release", "itch")
	os.makedirs(folder, exist_ok=True)
	for section in source.split("\n## ")[1:]:
		head, _, body = section.partition("\n")
		found = re.fullmatch(r"(.+?) \[(text|rich|set|image)\]", head.strip())
		if found is None or found.group(1) not in FIELD_FILES:
			continue
		lines = body.strip().split("\n")
		text = rich(lines) if found.group(2) == "rich" else "\n".join(lines).strip()
		with open(os.path.join(folder, FIELD_FILES[found.group(1)]), "w", encoding="utf-8", newline="\n") as f:
			f.write(text + "\n")
	return folder


def main() -> int:
	parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
	parser.add_argument("--dry-run", action="store_true", help="export and pack, but don't upload")
	parser.add_argument("--no-export", action="store_true", help="pack and push what's already in build/windows")
	parser.add_argument("--page", action="store_true", help="only write the page's fields (itch_fields.md) into docs/release/itch/")
	options = parser.parse_args()
	if options.page:
		print("Written: %s" % write_page())
		return 0
	ver = version()
	if not options.no_export:
		export()
	pack(ver)
	if options.dry_run:
		print("Dry run: not uploaded. It's in %s" % BUILD)
		return 0
	return push(ver)


if __name__ == "__main__":
	sys.exit(main())
