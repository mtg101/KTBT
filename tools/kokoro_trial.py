"""Voices stage 2: a look at Kokoro (a local voice model) on this PC's CPU.

Runs on Kokoro's own Python (3.10-3.13, with kokoro-onnx installed), not the project's:

    C:\\Code\\kokoro\\python\\python.exe tools/kokoro_trial.py --kokoro C:\\Code\\kokoro --out logs/voices/trial

What it does:
  --speed      times lines (load time, seconds made against seconds taken) for each model and thread cap,
               quiet and then with Ollama writing all the while (the night's real load), into speed.json
  --samples    saves samples to listen to: every American voice saying a line, the lines with Korean
               words, blends of voices (a regular's own), and speeds; with index.md saying which is which
  --load MIN   speaks nonstop for MIN minutes (only that), to run beside an autoplay batch: the game's
               frame times (HOW IT RAN) against batches without it, and Kokoro's speed under it, into load.json
Speed and samples by default. Kokoro: the model files in <kokoro>/models (kokoro-v1.0.onnx, kokoro-v1.0.int8.onnx,
voices-v1.0.bin, from github.com/thewh1teagle/kokoro-onnx's model-files-v1.0 release).
"""

import argparse
import json
import os
import threading
import time
import urllib.request

import numpy as np
import onnxruntime as ort
import soundfile as sf
from kokoro_onnx import Kokoro

import korean_sounds  # (beside this file)

PROJECT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
KOREAN = korean_sounds.korean_words(PROJECT)

# Lines as the bar's talk goes: English, with the Korean words the AI puts in.
LINES = [
    ("short", "Another bottle of soju, please."),
    ("greeting", "Jeong-hee! You came back. Sit, sit, the rain's getting worse."),
    ("names", "Min-jae says the tteokbokki here is better than his mother's, but don't tell her that."),
    ("owner", "Aigoo, you look tired. Eat something first, then drink. I'll bring you some odeng."),
    ("question", "Wait, you quit your job? Today? Why didn't you say anything, Seo-yeon?"),
    ("long", "My sunbae kept us at the office until eleven again, so I told him I had a family thing, and then I came straight here, because honestly, this pojangmacha is the only place that feels like home."),
    ("drunk", "No, no, listen. Listen to me. Ajumma, one more. Just one. I promise it's the last one."),
    ("bar", "Welcome to Jeong-hee-ne Pocha. Anju's on the board, and the kimchi jjigae's fresh tonight."),
    ("ordering", "Ajumma! Two more soju and the haemul-pajeon, please. And some gyeran-mari. Geonbae!"),
    ("polite", "Annyeonghaseyo, sajangnim. The dakgalbi was amazing. Gamsahamnida!"),
]

# Blends: a regular's own voice from two or three of Kokoro's (weights add to 1).
BLENDS = [
    ("old ajusshi", {"am_onyx": 0.6, "am_michael": 0.4}, 0.88),
    ("quick teasing woman", {"af_nicole": 0.5, "af_sky": 0.5}, 1.12),
    ("tired office worker", {"am_adam": 0.5, "am_eric": 0.3, "am_liam": 0.2}, 0.95),
    ("warm owner", {"af_heart": 0.6, "af_sarah": 0.4}, 1.0),
    ("shy student", {"af_river": 0.5, "af_jessica": 0.5}, 1.05),
]

OLLAMA = "http://127.0.0.1:11434"


def kokoro_for(kokoro_dir, model, threads):
    path = os.path.join(kokoro_dir, "models", "kokoro-v1.0.int8.onnx" if model == "int8" else "kokoro-v1.0.onnx")
    options = ort.SessionOptions()
    options.intra_op_num_threads = threads
    options.inter_op_num_threads = 1
    session = ort.InferenceSession(path, sess_options=options, providers=["CPUExecutionProvider"])
    return Kokoro.from_session(session, os.path.join(kokoro_dir, "models", "voices-v1.0.bin"))


def say(kokoro, text, voice, speed=1.0, espeak_only=False):
    """A line made into sound: the Korean words' sounds ours (korean_sounds.py), the English espeak's;
    espeak_only: all of it espeak's guesses, as kokoro-onnx does by itself (to compare)."""
    started = time.perf_counter()
    if espeak_only:
        samples, rate = kokoro.create(text, voice=voice, speed=speed, lang="en-us")
    else:
        phonemes = korean_sounds.line_sounds(text, KOREAN, lambda piece: kokoro.tokenizer.phonemize(piece, "en-us"))
        samples, rate = kokoro.create(phonemes, voice=voice, speed=speed, lang="en-us", is_phonemes=True)
    took = time.perf_counter() - started
    return samples, rate, took, len(samples) / rate


class OllamaBusy:
    """Keeps Ollama writing (the night's load) until stopped; counts its replies."""

    def __init__(self, model):
        self.model = model
        self.stop = threading.Event()
        self.replies = 0
        self.thread = threading.Thread(target=self._run, daemon=True)

    def _run(self):
        body = json.dumps({"model": self.model, "prompt": "Write a long, rambling story about a night at a Korean tent bar.",
                           "stream": False, "options": {"num_predict": 300}}).encode()
        while not self.stop.is_set():
            try:
                request = urllib.request.Request(OLLAMA + "/api/generate", data=body, headers={"Content-Type": "application/json"})
                urllib.request.urlopen(request, timeout=120).read()
                self.replies += 1
            except Exception as error:  # noqa: BLE001 (a trial: say it and stop)
                print("  Ollama:", error)
                return

    def __enter__(self):
        self.thread.start()
        time.sleep(3.0)  # (under way before timing)
        return self

    def __exit__(self, *_):
        self.stop.set()


def speed_trial(kokoro_dir, out, ollama_model):
    results = []
    for model in ("int8", "full"):
        for threads in (2, 4, 8):
            started = time.perf_counter()
            kokoro = kokoro_for(kokoro_dir, model, threads)
            load = time.perf_counter() - started
            say(kokoro, "Warming up.", "af_heart")  # (the first call's slower)
            for busy in (False, True):
                rows = []
                context = OllamaBusy(ollama_model) if busy else None
                if context:
                    context.__enter__()
                try:
                    for key, text in LINES:
                        _, _, took, seconds = say(kokoro, text, "am_adam")
                        rows.append({"line": key, "audio_s": round(seconds, 2), "took_s": round(took, 2), "x_real_time": round(seconds / took, 2)})
                finally:
                    if context:
                        context.__exit__()
                total_audio = sum(r["audio_s"] for r in rows)
                total_took = sum(r["took_s"] for r in rows)
                result = {"model": model, "threads": threads, "ollama_writing": busy, "load_s": round(load, 2),
                          "x_real_time": round(total_audio / total_took, 2), "slowest_line_s": max(r["took_s"] for r in rows),
                          "ollama_replies": context.replies if context else 0, "lines": rows}
                results.append(result)
                print("%-4s %d threads, %-14s load %.1fs: %.2fx real time, slowest line %.2fs" % (
                    model, threads, "Ollama writing" if busy else "quiet", load, result["x_real_time"], result["slowest_line_s"]))
    with open(os.path.join(out, "speed.json"), "w", encoding="utf-8") as f:
        json.dump(results, f, indent=1)


def load(kokoro_dir, out, minutes, threads):
    """Speaks line after line, nonstop, for minutes (harder than a night's voices: they take turns
    with reading), for the game's frame times beside it; Kokoro's own speed under that load into load.json."""
    kokoro = kokoro_for(kokoro_dir, "full", threads)
    rows = []
    until = time.time() + minutes * 60.0
    while time.time() < until:
        for key, text in LINES:
            _, _, took, seconds = say(kokoro, text, "af_heart")
            rows.append({"at": time.strftime("%H:%M:%S"), "line": key, "audio_s": round(seconds, 2), "took_s": round(took, 2)})
            if time.time() >= until:
                break
    total_audio = sum(r["audio_s"] for r in rows)
    total_took = sum(r["took_s"] for r in rows)
    result = {"threads": threads, "minutes": minutes, "lines": len(rows), "x_real_time": round(total_audio / total_took, 2),
              "slowest_line_s": max(r["took_s"] for r in rows), "rows": rows}
    with open(os.path.join(out, "load.json"), "w", encoding="utf-8") as f:
        json.dump(result, f, indent=1)
    print("Load: %d lines in %.0f min, %.2fx real time, slowest line %.2fs" % (len(rows), minutes, result["x_real_time"], result["slowest_line_s"]))


def blend(kokoro, weights):
    return sum(kokoro.get_voice_style(name) * weight for name, weight in weights.items())


def samples(kokoro_dir, out):
    kokoro = kokoro_for(kokoro_dir, "full", 4)
    folder = os.path.join(out, "samples")
    os.makedirs(folder, exist_ok=True)
    index = ["# Kokoro samples (full model, 4 threads)", "",
             "Korean words said with the game's own sounds for them (tools/korean_sounds.py); `_espeak` ones as espeak guesses them, to compare.", ""]

    def save(name, text, voice, speed=1.0, espeak_only=False):
        audio, rate, took, seconds = say(kokoro, text, voice, speed, espeak_only)
        sf.write(os.path.join(folder, name + ".wav"), audio, rate)
        index.append("- `%s.wav` (%.1fs, made in %.1fs): %s" % (name, seconds, took, text))

    american = sorted(v for v in kokoro.get_voices() if v[:2] in ("af", "am"))
    index += ["## Every American voice", ""]
    for voice in american:
        save("voice_" + voice, LINES[1][1], voice)
    index += ["", "## The lines (Korean words), in a woman's and a man's voice", ""]
    for key, text in LINES:
        save("line_%s_af_heart" % key, text, "af_heart")
        save("line_%s_am_adam" % key, text, "am_adam")
        if korean_sounds.split_line(text, KOREAN) != [("en", text)]:
            save("line_%s_af_heart_espeak" % key, text, "af_heart", espeak_only=True)
    index += ["", "## Blends: a regular's own voice", ""]
    for name, weights, speed in BLENDS:
        mix = " + ".join("%s %d%%" % (v, w * 100) for v, w in weights.items())
        index.append("- %s: %s, speed %.2f" % (name, mix, speed))
        save("blend_" + name.replace(" ", "_"), LINES[3][1] if "owner" in name else LINES[4][1], blend(kokoro, weights), speed)
    index += ["", "## Speeds (af_heart)", ""]
    for speed in (0.8, 0.9, 1.0, 1.1, 1.25):
        save("speed_%.2f" % speed, LINES[0][1] + " " + LINES[6][1], "af_heart", speed)
    with open(os.path.join(out, "samples", "index.md"), "w", encoding="utf-8") as f:
        f.write("\n".join(index) + "\n")
    print("Samples:", len([n for n in os.listdir(folder) if n.endswith(".wav")]), "in", folder)


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--kokoro", default=r"C:\Code\kokoro")
    parser.add_argument("--out", default="logs/voices/trial")
    parser.add_argument("--ollama-model", default="llama3.1:8b")
    parser.add_argument("--speed", action="store_true")
    parser.add_argument("--samples", action="store_true")
    parser.add_argument("--load", type=float, default=0.0, metavar="MINUTES",
                        help="speak nonstop for this long (only that), for the game's frame times beside it")
    parser.add_argument("--threads", type=int, default=4, help="for --load")
    args = parser.parse_args()
    if args.load > 0:
        os.makedirs(args.out, exist_ok=True)
        load(args.kokoro, args.out, args.load, args.threads)
        return
    both = not args.speed and not args.samples
    os.makedirs(args.out, exist_ok=True)
    if args.samples or both:
        samples(args.kokoro, args.out)
    if args.speed or both:
        speed_trial(args.kokoro, args.out, args.ollama_model)


if __name__ == "__main__":
    main()
