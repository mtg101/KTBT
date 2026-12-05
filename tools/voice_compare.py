"""A page to compare voice samples by ear: each line and voice a row, each version (a folder of samples) a
column, one click (or the keyboard) to play. For the voices' trials (tools/moss_trial.py's samples, and any
other folder of .wav files with an index.md saying each line, as the trials write).

    python tools/voice_compare.py logs/voices/moss            # every folder of samples in it
    python tools/voice_compare.py logs/voices/moss samples samples_int8

Only the rows every version has (--all: every row). Writes compare.html into that folder (its sounds by relative path) and opens it in the browser.
Keys: up and down a row, left and right a version, space plays (again), Esc stops.
"""

import html
import json
import os
import re
import sys
import webbrowser

LABELS = {"samples": "full model", "samples_int8": "int8 (a quarter the size)"}


def lines_of(folder):
    """{file name: the line it says}, from index.md's "## line" headings and the `file.wav` under them."""
    said, line = {}, ""
    path = os.path.join(folder, "index.md")
    if not os.path.exists(path):
        return said
    for row in open(path, encoding="utf-8"):
        if row.startswith("## "):
            line = row[3:].strip()
        for name in re.findall(r"`([^`]+\.wav)`", row):
            said[name] = line
    return said


def main():
    if len(sys.argv) < 2:
        print(__doc__)
        return
    root = sys.argv[1]
    versions = [a for a in sys.argv[2:] if not a.startswith("--")] or sorted(d for d in os.listdir(root)
                                      if os.path.isdir(os.path.join(root, d)) and any(f.endswith(".wav") for f in os.listdir(os.path.join(root, d)))
                                      and d != "refs")
    said = {}
    files = {}
    for version in versions:
        said.update(lines_of(os.path.join(root, version)))
        files[version] = set(f for f in os.listdir(os.path.join(root, version)) if f.endswith(".wav"))
    every = set().union(*files.values()) if "--all" in sys.argv else set.intersection(*files.values())  # (default: rows every version has)
    names = sorted(every, key=lambda n: (list(said).index(n) if n in said else 9999, n))
    rows = []
    for name in names:
        stem = name[:-4]
        voice = re.search(r"(a[fm]_[a-z]+|(?:wo)?man_[a-z]+_[a-z0-9]+)$", stem)
        rows.append({"line": said.get(name, stem), "voice": voice.group(1) if voice else "",
                     "cells": [version + "/" + name if name in files[version] else "" for version in versions]})
    heads = "".join("<th>%s</th>" % html.escape(LABELS.get(v, v.replace("_", " "))) for v in versions)
    page = PAGE.replace("{{HEADS}}", heads).replace("{{ROWS}}", json.dumps(rows, ensure_ascii=False)).replace(
        "{{TITLE}}", html.escape(os.path.basename(os.path.abspath(root))))
    out = os.path.join(root, "compare.html")
    with open(out, "w", encoding="utf-8") as f:
        f.write(page)
    print("Wrote", out, "(%d rows, %d versions)" % (len(rows), len(versions)))
    if "--no-open" not in sys.argv:
        webbrowser.open("file:///" + os.path.abspath(out).replace("\\", "/"))


PAGE = """<!DOCTYPE html>
<html lang="en"><head><meta charset="utf-8"><title>Voices: {{TITLE}}</title>
<style>
  body { background: #1b1720; color: #eee6d8; font: 15px/1.4 "Segoe UI", sans-serif; margin: 24px; }
  h1 { font-size: 20px; color: #ffb347; margin: 0 0 4px; }
  p.keys { color: #a99f90; margin: 0 0 16px; }
  table { border-collapse: collapse; width: 100%; }
  th { text-align: left; color: #a99f90; font-weight: 600; padding: 6px 10px; border-bottom: 1px solid #3a3240; }
  td { padding: 4px 10px; border-bottom: 1px solid #2a2430; }
  td.line { width: 46%; }
  td.voice { color: #a99f90; width: 12%; }
  tr.group td { border-top: 2px solid #3a3240; }
  button { background: #2c2533; color: #eee6d8; border: 1px solid #4a4052; border-radius: 6px; padding: 6px 14px;
           font-size: 14px; cursor: pointer; min-width: 90px; }
  button:hover { border-color: #ffb347; }
  button.at { outline: 2px solid #ffb347; }
  button.playing { background: #ffb347; color: #1b1720; }
  tr.at td { background: #241f2a; }
</style></head><body>
<h1>Voices: {{TITLE}}</h1>
<p class="keys">Click to play (it stops whatever's playing). Keys: &uarr; &darr; a row, &larr; &rarr; a version, Space plays, Esc stops.</p>
<table><thead><tr><th>Line</th><th>Voice</th>{{HEADS}}</tr></thead><tbody id="rows"></tbody></table>
<script>
const rows = {{ROWS}};
const audio = new Audio();
let at = [0, 0], playingButton = null;
const body = document.getElementById("rows");
rows.forEach((row, r) => {
  const tr = document.createElement("tr");
  if (r > 0 && rows[r - 1].line !== row.line) tr.className = "group";
  const line = document.createElement("td"); line.className = "line";
  line.textContent = (r === 0 || rows[r - 1].line !== row.line) ? row.line : "";
  const voice = document.createElement("td"); voice.className = "voice"; voice.textContent = row.voice;
  tr.append(line, voice);
  row.cells.forEach((src, c) => {
    const td = document.createElement("td");
    if (src) {
      const b = document.createElement("button"); b.textContent = "\\u25B6 Play"; b.dataset.r = r; b.dataset.c = c;
      b.onclick = () => { at = [r, c]; play(); };
      td.append(b);
    }
    tr.append(td);
  });
  body.append(tr);
});
function button(r, c) { return document.querySelector(`button[data-r="${r}"][data-c="${c}"]`); }
function mark() {
  document.querySelectorAll("button.at").forEach(b => b.classList.remove("at"));
  document.querySelectorAll("tr.at").forEach(t => t.classList.remove("at"));
  const b = button(at[0], at[1]);
  if (b) { b.classList.add("at"); b.closest("tr").classList.add("at"); b.scrollIntoView({block: "nearest"}); }
}
function stop() { audio.pause(); if (playingButton) { playingButton.classList.remove("playing"); playingButton.textContent = "\\u25B6 Play"; } playingButton = null; }
function play() {
  const b = button(at[0], at[1]); if (!b) return;
  stop(); mark();
  audio.src = rows[at[0]].cells[at[1]]; audio.currentTime = 0; audio.play();
  playingButton = b; b.classList.add("playing"); b.textContent = "\\u25A0 Playing";
}
audio.onended = stop;
document.addEventListener("keydown", e => {
  const cols = rows[0].cells.length;
  if (e.key === "ArrowDown") at[0] = Math.min(rows.length - 1, at[0] + 1);
  else if (e.key === "ArrowUp") at[0] = Math.max(0, at[0] - 1);
  else if (e.key === "ArrowRight") at[1] = Math.min(cols - 1, at[1] + 1);
  else if (e.key === "ArrowLeft") at[1] = Math.max(0, at[1] - 1);
  else if (e.key === " ") { e.preventDefault(); play(); return; }
  else if (e.key === "Escape") { stop(); return; }
  else return;
  e.preventDefault(); mark();
});
mark();
</script></body></html>
"""

if __name__ == "__main__":
    main()
