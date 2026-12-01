"""Times the faces' text encoder on the CPU under each of ComfyUI's format and cache switches.

Stage 3b (PLAN.md): a mood picture with a new prompt took about 24.5s on this PC, about 20s of it
the text encoder on the CPU, because --fp8_e4m3fn-text-enc stores its weights at 8 bits and a CPU
with no 8-bit maths converts every layer on every encode. This starts ComfyUI on a spare port
(never the game's 8188) once for each setup, the rest of the game's switches as the game has them
(portrait_maker.gd MEMORY_SWITCHES) and the text encoder on the CPU as the game puts it there, and
makes the same six mood pictures from one calm picture through the API, as the game does
(tools/art/klein_edit_api.json):

    1. "shock", seed S        the first picture: the models loading, and the picture kept
    2. "sad"                  a new prompt
    3. "sad" again            the same prompt, another seed (the encode reused?)
    4. "sweet"                A, new
    5. "warm"                 B, new
    6. "sweet" again          A after B: still kept? (only a cache that keeps more than the last does)

Each picture's time is ComfyUI's own (its /history, start to finish), and whether it reused the
encode is its history's "execution_cached" list. For each setup: how long ComfyUI took to start,
the peak RAM of its process (Windows' peak working set) and the PC's least free RAM while it ran,
and the text encoder's dtype from ComfyUI's log. The setups: the 8-bit and full-size files under
--fp8_e4m3fn-text-enc (the game's today), --bf16-text-enc and --fp32-text-enc (and no format
switch, which on the CPU is float16), then the fastest at a new prompt again with --cache-lru and
with --cache-classic (ComfyUI's default is --cache-ram).

The first picture of every setup has the same seed and calm picture, so they're kept side by side
(sheet.png) to show whether the faces change with the format.

Job A2, --threads default,4,8,12,16: instead of the formats, the 8-bit small file under the game's
switches and --cache-lru 50 once for each thread count, given to ComfyUI's PyTorch when it starts
(OMP_NUM_THREADS and MKL_NUM_THREADS in its environment; "default" sets neither). Before each, the
same Python with the same environment says what PyTorch would use (torch.get_num_threads()), so the
default's logged and a count that didn't take shows. The CPU's sampled as well: how many of its
threads ComfyUI kept busy (its process's CPU time, 1.0 a thread) and the whole PC's busy %, averaged
over each picture (a night has the game and Ollama on the CPU too).

Run with ComfyUI's own Python (it has psutil and PIL), the game and ComfyUI closed, Ollama idle:
    <ComfyUI folder>\\python_embeded\\python.exe tools\\bench_text_encoder.py [--only fp8-small,fp32-full]
        [--calm picture.png] [--folder <ComfyUI folder>] [--port 8199] [--skip-cache]
        [--threads default,4,8,12,16]
Writes logs/bench_text_encoder/<date time>/: report.md, results.json, each setup's picture and
ComfyUI's logs. About 2 to 4 minutes a setup, half an hour for all of them. Nothing with a window.
"""
import argparse
import glob
import json
import os
import re
import subprocess
import sys
import threading
import time
import urllib.error
import urllib.request
import uuid

import psutil

HERE = os.path.dirname(os.path.abspath(__file__))
PROJECT = os.path.dirname(HERE)
EDIT_WORKFLOW = os.path.join(PROJECT, "tools", "art", "klein_edit_api.json")
PORTRAITS_GD = os.path.join(PROJECT, "scripts", "rules", "portraits.gd")
MAKER_GD = os.path.join(PROJECT, "scripts", "ai", "portrait_maker.gd")
FULL = "qwen_3_4b.safetensors"
SMALL = "qwen_3_4b_fp8.safetensors"
FORMATS = ["--fp8_e4m3fn-text-enc", "--fp8_e5m2-text-enc", "--fp16-text-enc", "--bf16-text-enc", "--fp32-text-enc"]
WIDTH, HEIGHT = 768, 960  # (portrait_maker.gd WIDTH, HEIGHT)
SEED = 4242
CACHE_LRU = 50
START_SECONDS = 180
PICTURE_SECONDS = 600
# [name, mood, seed]: see the top.
PICTURES = [("first", "shock", SEED), ("new", "sad", SEED + 10), ("same", "sad", SEED + 11),
            ("A", "sweet", SEED + 20), ("B", "warm", SEED + 30), ("A again", "sweet", SEED + 21)]

out_dir = ""


def say(text):
    line = "%s  %s" % (time.strftime("%H:%M:%S"), text)
    print(line, flush=True)
    if out_dir:
        with open(os.path.join(out_dir, "bench.log"), "a", encoding="utf-8") as f:
            f.write(line + "\n")


def game_switches():
    """portrait_maker.gd's MEMORY_SWITCHES, less the text encoder's format."""
    text = open(MAKER_GD, encoding="utf-8").read()
    found = re.search(r"const MEMORY_SWITCHES := \[(.*?)\]", text)
    switches = re.findall(r'"([^"]*)"', found.group(1))
    return [s for s in switches if s not in FORMATS]


def mood_prompt(mood):
    """rules/portraits.gd's react_prompt(mood, false), read from the game's own constants."""
    text = open(PORTRAITS_GD, encoding="utf-8").read()
    template = re.search(r'const REACT_PROMPT := "(.*?)"\n', text).group(1)
    glasses = re.search(r'const REACT_GLASSES := \{true: ".*?", false: "(.*?)"\}', text).group(1)
    face = re.search(r'"%s": "(.*?)",' % re.escape(mood), text).group(1)
    return template.replace("{glasses}", glasses).replace("{face}", face)


def setups(only, skip_cache):
    rows = []
    for fmt, label in [("--fp8_e4m3fn-text-enc", "fp8"), ("--bf16-text-enc", "bf16"), ("--fp32-text-enc", "fp32"), ("", "fp16")]:
        for file, size in [(SMALL, "small"), (FULL, "full")]:
            if label == "fp16" and size == "small":
                continue  # (no switch: float16 on the CPU, tried with the full file only)
            rows.append({"name": "%s-%s" % (label, size), "file": file, "switches": [fmt] if fmt else [], "cache": ""})
    if only:
        wanted = only.split(",")
        rows = [r for r in rows if r["name"] in wanted]
    return rows, skip_cache


def request(port, path, body=None, content_type="application/json", seconds=30):
    data = None
    if body is not None:
        data = body if isinstance(body, bytes) else json.dumps(body).encode("utf-8")
    req = urllib.request.Request("http://127.0.0.1:%d%s" % (port, path), data=data)
    if data is not None:
        req.add_header("Content-Type", content_type)
    with urllib.request.urlopen(req, timeout=seconds) as reply:
        return reply.read()


def answers(port):
    try:
        request(port, "/system_stats", seconds=2)
        return True
    except (urllib.error.URLError, OSError):
        return False


class Watcher(threading.Thread):
    """Samples ComfyUI's process memory and the PC's free RAM every quarter second."""

    def __init__(self, pid):
        super().__init__(daemon=True)
        self.proc = psutil.Process(pid)
        self.peak_rss = 0
        self.least_free = psutil.virtual_memory().available
        self.done = False
        self.cpu = []  # [time, ComfyUI's CPU in threads (1.0 a thread), the PC's busy %]
        try:
            self.proc.cpu_percent(None)
        except psutil.Error:
            pass
        psutil.cpu_percent(None)

    def run(self):
        while not self.done:
            time.sleep(0.25)
            try:
                self.peak_rss = max(self.peak_rss, self.proc.memory_info().rss)
                mine = self.proc.cpu_percent(None) / 100.0
            except psutil.Error:
                mine = 0.0
            self.cpu.append((time.time(), mine, psutil.cpu_percent(None)))
            self.least_free = min(self.least_free, psutil.virtual_memory().available)

    def cpu_between(self, began, ended):
        """ComfyUI's average and most threads busy, and the PC's average busy %, from began to ended."""
        got = [c for c in list(self.cpu) if began <= c[0] <= ended]
        if not got:
            return None
        return {"threads": round(sum(c[1] for c in got) / len(got), 1), "threads_most": round(max(c[1] for c in got), 1),
                "pc_pct": round(sum(c[2] for c in got) / len(got))}

    def peak(self):
        """Windows' own peak working set when it has one (catches what a sample misses)."""
        try:
            return max(self.peak_rss, getattr(self.proc.memory_info(), "peak_wset", 0))
        except psutil.Error:
            return self.peak_rss


def thread_env(threads):
    """The environment ComfyUI starts with: the PC's, with the thread count given to PyTorch unless "default"."""
    env = dict(os.environ)
    for key in ("OMP_NUM_THREADS", "MKL_NUM_THREADS"):
        env.pop(key, None)
        if threads and threads != "default":
            env[key] = str(threads)
    return env


def torch_threads(folder, env):
    """What ComfyUI's PyTorch would use with this environment: "N (interop M)", or why not."""
    python = os.path.join(folder, "python_embeded", "python.exe")
    code = "import torch; print(torch.get_num_threads(), torch.get_num_interop_threads())"
    try:
        out = subprocess.run([python, "-s", "-c", code], env=env, capture_output=True, text=True, timeout=120,
                             creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0)).stdout.split()
        return "%s (interop %s)" % (out[0], out[1])
    except (OSError, subprocess.SubprocessError, IndexError) as e:
        return "? (%s)" % e


def start(folder, port, switches, logs, env=None):
    python = os.path.join(folder, "python_embeded", "python.exe")
    args = [python, "-s", os.path.join("ComfyUI", "main.py"), "--windows-standalone-build", "--disable-auto-launch", "--port", str(port)] + switches
    say("starting ComfyUI: " + " ".join(args[3:]))
    out = open(logs + "_comfyui.log", "w", encoding="utf-8", errors="replace")
    err = open(logs + "_comfyui_errors.log", "w", encoding="utf-8", errors="replace")
    flags = getattr(subprocess, "CREATE_NO_WINDOW", 0)
    proc = subprocess.Popen(args, cwd=folder, stdout=out, stderr=err, creationflags=flags, env=env)
    return proc, out, err


def stop(proc):
    try:
        parent = psutil.Process(proc.pid)
        for child in parent.children(recursive=True):
            child.kill()
    except psutil.Error:
        pass
    proc.kill()
    proc.wait(timeout=30)


def upload(port, path):
    boundary = "ktbtbench%d" % int(time.time() * 1000)
    picture = open(path, "rb").read()
    body = ("--%s\r\nContent-Disposition: form-data; name=\"image\"; filename=\"ktbt_bench_calm.png\"\r\nContent-Type: image/png\r\n\r\n" % boundary).encode()
    body += picture
    body += ("\r\n--%s\r\nContent-Disposition: form-data; name=\"subfolder\"\r\n\r\nktbt\r\n--%s\r\nContent-Disposition: form-data; name=\"overwrite\"\r\n\r\ntrue\r\n--%s--\r\n" % (boundary, boundary, boundary)).encode()
    answer = json.loads(request(port, "/upload/image", body, "multipart/form-data; boundary=" + boundary))
    return (answer["subfolder"] + "/" + answer["name"]) if answer.get("subfolder") else answer["name"]


def workflow_for(base, file, prompt, seed, reference, prefix):
    """As portrait_maker.gd workflow_for, with_text_encoder and with_text_encoder_device("cpu")."""
    flow = json.loads(json.dumps(base))
    encode_id = ""
    for node_id, node in flow.items():
        inputs = node.get("inputs", {})
        kind = node.get("class_type", "")
        title = node.get("_meta", {}).get("title", "")
        if kind.startswith("CLIPTextEncode") and "text" in inputs and "Negative" not in title and not encode_id:
            inputs["text"] = prompt
            encode_id = node_id
        for field in ("seed", "noise_seed"):
            if field in inputs and not isinstance(inputs[field], list):
                inputs[field] = seed
        if kind == "CLIPLoader":
            inputs["clip_name"] = file
            inputs["device"] = "cpu"
        if kind == "SaveImage":
            inputs["filename_prefix"] = prefix
        if kind == "ImageScaleToTotalPixels":
            inputs["megapixels"] = WIDTH * HEIGHT / 1000000.0
        if kind == "LoadImage":
            inputs["image"] = reference
    return flow, encode_id


def make(port, flow, encode_id):
    """Queues a picture and waits for it: {"ms", "wall_ms", "encode_reused", "cached", "image", "error"}."""
    asked = time.time()
    answer = json.loads(request(port, "/prompt", {"prompt": flow, "client_id": "ktbt-bench-" + uuid.uuid4().hex[:8]}))
    prompt_id = answer["prompt_id"]
    while time.time() - asked < PICTURE_SECONDS:
        time.sleep(0.25)
        history = json.loads(request(port, "/history/" + prompt_id))
        entry = history.get(prompt_id)
        if not entry or not entry.get("status", {}).get("completed", False) and entry.get("status", {}).get("status_str") != "error":
            continue
        out = {"wall_ms": round((time.time() - asked) * 1000)}
        start_ms = finish_ms = -1
        for kind, data in entry["status"].get("messages", []):
            if kind == "execution_start":
                start_ms = data.get("timestamp", -1)
            elif kind == "execution_success":
                finish_ms = data.get("timestamp", -1)
            elif kind == "execution_cached":
                out["cached"] = data.get("nodes", [])
            elif kind == "execution_error":
                out["error"] = "%s: %s" % (data.get("node_type"), str(data.get("exception_message", "")).strip().splitlines()[0])
        out["ms"] = finish_ms - start_ms if start_ms >= 0 and finish_ms >= start_ms else -1
        out["encode_reused"] = encode_id in out.get("cached", [])
        for node in entry.get("outputs", {}).values():
            for image in node.get("images", []):
                query = "/view?filename=%s&subfolder=%s&type=%s" % (urllib.request.quote(image["filename"]), urllib.request.quote(image.get("subfolder", "")), image.get("type", "output"))
                out["image"] = request(port, query, seconds=60)
        return out
    return {"error": "no picture in %d seconds" % PICTURE_SECONDS, "ms": -1, "wall_ms": PICTURE_SECONDS * 1000}


def te_dtype(log_text):
    found = re.search(r"text encoder model load device: ([^,]+), offload device: [^,]+, current: [^,]+, dtype: torch\.(\w+)", log_text)
    if found:
        return "%s on %s" % (found.group(2), found.group(1).strip())
    found = re.search(r"dtype: torch\.(\w+)", log_text)
    return found.group(1) if found else "?"


def run_setup(setup, folder, port, calm, base, game):
    name = setup["name"]
    logs = os.path.join(out_dir, name)
    switches = game + setup["switches"] + setup.get("extra", [])
    row = {"name": name, "file": setup["file"], "switches": " ".join(switches), "pictures": []}
    say("--- %s: %s, %s" % (name, setup["file"], " ".join(setup["switches"] + setup.get("extra", [])) or "no format switch"))
    env = thread_env(setup.get("threads", ""))
    if setup.get("threads"):
        row["threads"] = setup["threads"]
        row["torch_threads"] = torch_threads(folder, env)
        say("threads %s: PyTorch would use %s" % (setup["threads"], row["torch_threads"]))
    free_before = psutil.virtual_memory().available
    launched = time.time()
    proc, out, err = start(folder, port, switches, logs, env)
    watcher = Watcher(proc.pid)
    watcher.start()
    try:
        while not answers(port):
            if proc.poll() is not None:
                row["error"] = "ComfyUI stopped while starting (see %s_comfyui_errors.log)" % name
                say(row["error"])
                return row
            if time.time() - launched > START_SECONDS:
                row["error"] = "ComfyUI didn't answer in %d seconds" % START_SECONDS
                say(row["error"])
                return row
            time.sleep(0.5)
        row["start_s"] = round(time.time() - launched, 1)
        say("answering after %.1fs" % row["start_s"])
        reference = upload(port, calm)
        for label, mood, seed in PICTURES:
            flow, encode_id = workflow_for(base, setup["file"], mood_prompt(mood), seed, reference, "ktbt/bench/%s_%s" % (name, label.replace(" ", "_")))
            began = time.time()
            got = make(port, flow, encode_id)
            picture = {"label": label, "mood": mood, "ms": got.get("ms", -1), "wall_ms": got.get("wall_ms", -1),
                       "encode_reused": got.get("encode_reused", False)}
            cpu = watcher.cpu_between(began, time.time())
            if cpu:
                picture["cpu"] = cpu
            if "error" in got:
                picture["error"] = got["error"]
            if label == "first" and "image" in got:
                with open(os.path.join(out_dir, name + ".png"), "wb") as f:
                    f.write(got["image"])
            row["pictures"].append(picture)
            say("%-9s %-6s %6.1fs%s%s%s" % (label, mood, picture["ms"] / 1000.0, "  (encode reused)" if picture["encode_reused"] else "",
                                             "  CPU: ComfyUI %.1f threads (most %.1f), the PC %d%%" % (cpu["threads"], cpu["threads_most"], cpu["pc_pct"]) if cpu else "",
                                             "  ERROR " + picture["error"] if "error" in picture else ""))
            if "error" in got:
                break
    finally:
        watcher.done = True
        row["peak_ram_gb"] = round(watcher.peak() / 1073741824.0, 1)
        row["least_free_gb"] = round(watcher.least_free / 1073741824.0, 1)
        row["free_before_gb"] = round(free_before / 1073741824.0, 1)
        stop(proc)
        out.close()
        err.close()
        log_text = open(logs + "_comfyui.log", encoding="utf-8", errors="replace").read() + open(logs + "_comfyui_errors.log", encoding="utf-8", errors="replace").read()
        row["te_dtype"] = te_dtype(log_text)
        say("peak RAM %.1f GB (the PC's least free %.1f GB), text encoder %s" % (row["peak_ram_gb"], row["least_free_gb"], row["te_dtype"]))
        time.sleep(3)  # (the GPU and RAM let go before the next)
    return row


def secs(row, label):
    for p in row.get("pictures", []):
        if p["label"] == label and p["ms"] >= 0 and "error" not in p:
            return p["ms"] / 1000.0
    return None


def fmt(value):
    return "%.1f" % value if value is not None else "-"


def reused(row, label):
    for p in row.get("pictures", []):
        if p["label"] == label:
            return "reused" if p["encode_reused"] else "encoded"
    return "-"


def report(rows, calm, game):
    lines = ["# The faces' text encoder on the CPU: format and cache switches", "",
             "%s, calm picture `%s`, the game's other switches `%s`, the text encoder on the CPU. Seconds are ComfyUI's own (its history) for one 768 x 960 mood picture (tools/bench_text_encoder.py says what each is)." % (time.strftime("%Y-%m-%d %H:%M"), os.path.basename(calm), " ".join(game)), "",
             "| setup | text encoder | start | first (loading) | new prompt | same again | A | B | A again (A's encode) | peak RAM GB | PC's least free GB |",
             "|---|---|---|---|---|---|---|---|---|---|---|"]
    for row in rows:
        if "error" in row and not row.get("pictures"):
            lines.append("| %s | %s | - | - | - | - | - | - | - | %s | %s |" % (row["name"], row["error"], row.get("peak_ram_gb", "-"), row.get("least_free_gb", "-")))
            continue
        lines.append("| %s | %s | %ss | %s | %s | %s | %s | %s | %s (%s) | %s | %s |" % (
            row["name"], row.get("te_dtype", "?"), row.get("start_s", "-"), fmt(secs(row, "first")), fmt(secs(row, "new")), fmt(secs(row, "same")),
            fmt(secs(row, "A")), fmt(secs(row, "B")), fmt(secs(row, "A again")), reused(row, "A again"), row.get("peak_ram_gb", "-"), row.get("least_free_gb", "-")))
    errors = [(r["name"], p["label"], p["error"]) for r in rows for p in r.get("pictures", []) if "error" in p]
    if errors:
        lines += ["", "Failed: " + "; ".join("%s %s: %s" % e for e in errors)]
    lines += ["", "Each setup's first picture (same seed, same calm picture) is `<setup>.png`; side by side in `sheet.png`, the calm picture first.", ""]
    with open(os.path.join(out_dir, "report.md"), "w", encoding="utf-8") as f:
        f.write("\n".join(lines))
    with open(os.path.join(out_dir, "results.json"), "w", encoding="utf-8") as f:
        json.dump(rows, f, indent=1)
    say("report: " + os.path.join(out_dir, "report.md"))


def new_prompts(row):
    """The three new prompts (new, A, B): their average seconds, and ComfyUI's threads and the PC's busy % over them."""
    got = [p for p in row.get("pictures", []) if p["label"] in ("new", "A", "B") and p["ms"] >= 0 and "error" not in p]
    if not got:
        return None, None, None
    seconds = sum(p["ms"] for p in got) / 1000.0 / len(got)
    cpus = [p["cpu"] for p in got if "cpu" in p]
    if not cpus:
        return seconds, None, None
    return seconds, "%.1f (most %.1f)" % (sum(c["threads"] for c in cpus) / len(cpus), max(c["threads_most"] for c in cpus)),         "%d%%" % round(sum(c["pc_pct"] for c in cpus) / len(cpus))


def threads_report(rows, calm, game):
    lines = ["# The faces' text encoder on the CPU: thread counts", "",
             "%s, calm picture `%s`, %s with `%s --cache-lru %d`, the text encoder on the CPU, %d logical CPUs. Seconds are ComfyUI's own (its history) for one 768 x 960 mood picture; \"new prompts\" is the average of new, A and B, with how many threads ComfyUI kept busy over them (its CPU time, 1.0 a thread) and the whole PC's busy %%." % (
                 time.strftime("%Y-%m-%d %H:%M"), os.path.basename(calm), SMALL, " ".join(game), CACHE_LRU, psutil.cpu_count()), "",
             "| threads | PyTorch uses | start | first (loading) | new | same again | A | B | A again | new prompts | ComfyUI's threads busy | PC busy | peak RAM GB | PC's least free GB |",
             "|---|---|---|---|---|---|---|---|---|---|---|---|---|---|"]
    for row in rows:
        if "error" in row and not row.get("pictures"):
            lines.append("| %s | %s | %s | - | - | - | - | - | - | - | - | - | %s | %s |" % (row.get("threads", "?"), row.get("torch_threads", "?"), row["error"], row.get("peak_ram_gb", "-"), row.get("least_free_gb", "-")))
            continue
        seconds, busy, pc = new_prompts(row)
        lines.append("| %s | %s | %ss | %s | %s | %s | %s | %s | %s (%s) | %s | %s | %s | %s | %s |" % (
            row.get("threads", "?"), row.get("torch_threads", "?"), row.get("start_s", "-"), fmt(secs(row, "first")), fmt(secs(row, "new")), fmt(secs(row, "same")),
            fmt(secs(row, "A")), fmt(secs(row, "B")), fmt(secs(row, "A again")), reused(row, "A again"), fmt(seconds), busy or "-", pc or "-",
            row.get("peak_ram_gb", "-"), row.get("least_free_gb", "-")))
    errors = [(r["name"], p["label"], p["error"]) for r in rows for p in r.get("pictures", []) if "error" in p]
    if errors:
        lines += ["", "Failed: " + "; ".join("%s %s: %s" % e for e in errors)]
    lines += ["", "Each count's first picture (same seed, same calm picture) is `<setup>.png`; side by side in `sheet.png`, the calm picture first.", ""]
    with open(os.path.join(out_dir, "report.md"), "w", encoding="utf-8") as f:
        f.write("\n".join(lines))
    with open(os.path.join(out_dir, "results.json"), "w", encoding="utf-8") as f:
        json.dump(rows, f, indent=1)
    say("report: " + os.path.join(out_dir, "report.md"))


def sheet(rows, calm):
    from PIL import Image, ImageDraw
    tiles = [("calm", calm)] + [(r["name"], os.path.join(out_dir, r["name"] + ".png")) for r in rows]
    tiles = [(n, p) for n, p in tiles if os.path.exists(p)]
    w, h = WIDTH // 2, HEIGHT // 2
    board = Image.new("RGB", (w * len(tiles), h + 24), "white")
    draw = ImageDraw.Draw(board)
    for i, (name, path) in enumerate(tiles):
        board.paste(Image.open(path).convert("RGB").resize((w, h)), (i * w, 24))
        draw.text((i * w + 6, 6), name, fill="black")
    board.save(os.path.join(out_dir, "sheet.png"))


def main():
    global out_dir
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--folder", help="ComfyUI's folder (default: tools/comfyui_path.txt)")
    parser.add_argument("--calm", help="the calm picture to redraw (default: the newest the game sent up, ComfyUI/input/ktbt/*_calm.png)")
    parser.add_argument("--port", type=int, default=8199)
    parser.add_argument("--only", help="setups by name, comma-separated (fp8-small, fp8-full, bf16-small, bf16-full, fp32-small, fp32-full, fp16-full)")
    parser.add_argument("--skip-cache", action="store_true", help="no --cache-lru and --cache-classic runs after the formats")
    parser.add_argument("--threads", help="instead of the formats: fp8-small with --cache-lru at each thread count, comma-separated (default = none set), e.g. default,4,8,12,16")
    args = parser.parse_args()
    if args.port == 8188:
        sys.exit("not 8188: that's the game's ComfyUI")
    folder = args.folder or open(os.path.join(HERE, "comfyui_path.txt"), encoding="utf-8").read().strip().splitlines()[0].strip().strip('"')
    calm = args.calm
    if not calm:
        found = sorted(glob.glob(os.path.join(folder, "ComfyUI", "input", "ktbt", "*_calm.png")), key=os.path.getmtime)
        if not found:
            sys.exit("no calm picture: pass --calm")
        calm = found[-1]
    out_dir = os.path.join(PROJECT, "logs", "bench_text_encoder", time.strftime("%Y-%m-%d_%H%M"))
    os.makedirs(out_dir, exist_ok=True)
    if answers(args.port):
        sys.exit("something's already answering on port %d" % args.port)
    if answers(8188):
        say("NOTE: the game's ComfyUI (8188) is running: it shares the GPU and RAM, so the times may be off")
    base = json.load(open(EDIT_WORKFLOW, encoding="utf-8"))
    game = game_switches()
    say("ComfyUI %s, calm picture %s, the PC's free RAM %.1f GB, into %s" % (folder, calm, psutil.virtual_memory().available / 1073741824.0, out_dir))
    if args.threads:
        rows = []
        for threads in args.threads.split(","):
            threads = threads.strip()
            setup = {"name": "fp8-small+lru+t%s" % threads, "file": SMALL, "switches": ["--fp8_e4m3fn-text-enc"],
                     "extra": ["--cache-lru", str(CACHE_LRU)], "threads": threads}
            rows.append(run_setup(setup, folder, args.port, calm, base, game))
            threads_report(rows, calm, game)
        sheet(rows, calm)
        say("done")
        return
    rows_to_run, skip_cache = setups(args.only, args.skip_cache)
    rows = []
    for setup in rows_to_run:
        rows.append(run_setup(setup, folder, args.port, calm, base, game))
        report(rows, calm, game)
    timed = [r for r in rows if secs(r, "new") is not None]
    if timed and not skip_cache:
        best = min(timed, key=lambda r: secs(r, "new"))
        say("fastest at a new prompt: %s (%.1fs): with the cache switches" % (best["name"], secs(best, "new")))
        winner = next(s for s in rows_to_run if s["name"] == best["name"])
        for extra, label in [(["--cache-lru", str(CACHE_LRU)], "lru"), (["--cache-classic"], "classic")]:
            setup = dict(winner, name="%s+%s" % (best["name"], label), extra=extra)
            rows.append(run_setup(setup, folder, args.port, calm, base, game))
            report(rows, calm, game)
    sheet([r for r in rows if "+" not in r["name"]], calm)
    say("done")


if __name__ == "__main__":
    main()
