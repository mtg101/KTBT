"""Voices stage 2: a look at Kokoro (a local voice model) on this PC's CPU.

Runs on Kokoro's own Python (3.10-3.13, with kokoro-onnx installed), not the project's:

    C:\\Code\\kokoro\\python\\python.exe tools/kokoro_trial.py --kokoro C:\\Code\\kokoro --out logs/voices/trial

What it does:
  --speed      times lines (load time, seconds made against seconds taken) for each model and thread cap,
               quiet and then with Ollama writing all the while (the night's real load), into speed.json
  --samples    saves samples to listen to: every American voice saying a line, the lines with Korean
               words, blends of voices (a regular's own), and speeds; with index.md saying which is which
  --readers    the same lines read different ways, to hear which sounds most natural (into readers/):
               A espeak in pieces between the Korean words (as the game does now), B misaki (the English
               reader Kokoro was trained on) given the whole sentence with the Korean words' sounds in it,
               C and D as B with the Korean said evenly or unstressed; then the voices and speeds through
               misaki. Needs misaki on Kokoro's Python (TOOLCHAIN 6c).
  --refs DIR   short clips of a few voices (REF_VOICES) saying REF_LINE, for a model that copies a
               voice from a clip (tools/moss_trial.py): voices whose licence is plain (Apache-2.0)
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


# Last night's lines (3 Dec), as the AI wrote them.
READER_LINES = [
    "Ajumma, I'll have the sundae, a side of gyeran-mari, and a bottle of soju, please.",
    "Jinjja, I appreciate it, Sajangnim. This looks like just what I needed.",
    "Gyeran-mari's ready, Haksaeng! Eat, eat, it's still warm!",
    "You're not going yet, you just got here. You eat, drink, and then you go. Eoseo oseyo, I'll make you some more udon.",
    "Wait, what's this? Ginseng Sticks? Where did these come from?",
    "The ajusshi who came in earlier, he said to bring it to you, but he didn't say what it was.",
    "You're leaving already? Finish your sundae at least, Da-eun.",
    "Looks like you're going to need a few shots to take the edge off. That Somaek is on me.",
]
# Kokoro's American voices by the grade its makers give them (VOICES.md: the better their training audio, the higher).
GRADED = {"af_heart": "A", "af_bella": "A-", "af_nicole": "B-", "af_aoede": "C+", "af_kore": "C+", "af_sarah": "C+",
          "af_alloy": "C", "af_nova": "C", "af_sky": "C-", "af_jessica": "D", "af_river": "D",
          "am_fenrir": "C+", "am_michael": "C+", "am_puck": "C+", "am_echo": "D", "am_eric": "D", "am_liam": "D",
          "am_onyx": "D", "am_santa": "D-", "am_adam": "F+"}
# espeak's American sounds (ours for the Korean) into misaki's, which write some as one letter.
TO_MISAKI = [("dʒ", "ʤ"), ("tʃ", "ʧ"), ("oʊ", "O"), ("aɪ", "I"), ("eɪ", "A"), ("aʊ", "W"), ("ɔɪ", "Y"), ("ː", "")]


def misaki_reader():
    """misaki's American English reader, espeak (kokoro-onnx's copy) for words it doesn't know."""
    import espeakng_loader
    from phonemizer.backend.espeak.wrapper import EspeakWrapper
    EspeakWrapper.set_library(espeakng_loader.get_library_path())
    os.environ["ESPEAK_DATA_PATH"] = espeakng_loader.get_data_path()
    from misaki import en, espeak
    return en.G2P(trf=False, british=False, fallback=espeak.EspeakFallback(british=False))


def readers(kokoro_dir, out, lines=None, folder_name="readers"):
    """lines: the user's own (--try), into folder_name, A to D only; none: last night's, and the
    voices, blends and speeds."""
    own = lines is not None
    lines = lines or READER_LINES
    kokoro = kokoro_for(kokoro_dir, "full", 4)
    reader = misaki_reader()
    folder = os.path.join(out, folder_name)
    os.makedirs(os.path.join(folder, "voices blends speeds"), exist_ok=True)  # (the lines A to D on their own at the top)
    open(os.path.join(out, ".gdignore"), "w").close()  # (inside the project: Godot's not to import the samples)
    index = ["# The same lines read different ways", "",
             "Listen to each line's A, B, C, D in turn (af_heart, at normal speed): which sounds most like someone talking?", "",
             "- **A**: as the game does now: espeak reads the English in pieces between the Korean words, so it never sees the whole sentence.",
             "- **B**: misaki (the English reader Kokoro was trained on) reads the whole sentence, the Korean words' sounds written in, stressed on the first syllable.",
             "- **C**: as B, the Korean said evenly (every syllable alike, nearer how Korean's said).",
             "- **D**: as B, the Korean unstressed.", ""]

    def misaki_said(text, stress):
        marked = ""
        for kind, piece in korean_sounds.split_line(text, KOREAN):
            if kind == "en":
                marked += piece
                continue
            word = piece
            if stress != "first":
                word = korean_sounds._restress(word, stress)
            for a, b in TO_MISAKI:
                word = word.replace(a, b)
            marked += "[korean](/%s/)" % word
        phonemes, _ = reader(marked)
        return phonemes

    def save(name, phonemes, voice, speed=1.0, note=""):
        started = time.perf_counter()
        audio, rate = kokoro.create(phonemes, voice=voice, speed=speed, lang="en-us", is_phonemes=True)
        took = time.perf_counter() - started
        sf.write(os.path.join(folder, name + ".wav"), audio, rate)
        index.append("- `%s.wav` (%.1fs, made in %.1fs)%s: `%s`" % (name, len(audio) / rate, took, note, phonemes))

    def ours(text, stress):
        said = []
        for kind, piece in korean_sounds.split_line(text, KOREAN):
            if kind == "ko":
                said.append(piece if stress == "first" else korean_sounds._restress(piece, stress))
            elif any(c.isalpha() for c in piece):
                said.append(kokoro.tokenizer.phonemize(piece, "en-us").strip())
            elif piece.strip():
                said.append(piece.strip())
        return " ".join(said)

    for n, text in enumerate(lines, 1):
        index += ["## Line %d: %s" % (n, text), ""]
        save("line%d_A_espeak_in_pieces" % n, ours(text, "first"), "af_heart")
        save("line%d_B_misaki" % n, misaki_said(text, "first"), "af_heart")
        save("line%d_C_misaki_korean_even" % n, misaki_said(text, "even"), "af_heart")
        save("line%d_D_misaki_korean_unstressed" % n, misaki_said(text, "none"), "af_heart")
        index.append("")
    if own:
        with open(os.path.join(folder, "index.md"), "w", encoding="utf-8") as f:
            f.write("\n".join(index) + "\n")
        print("Readers:", len([n for n in os.listdir(folder) if n.endswith(".wav")]), "in", folder)
        return
    index += ["## The voices, through misaki (B), best graded first", "",
              "Kokoro's makers grade each voice by its training audio; the game picks from all of them now (last night: af_jessica D, af_sky C-, am_eric D, am_onyx D...).", ""]
    line = READER_LINES[3]
    for voice in sorted(GRADED, key=lambda v: (v[:2], "ABCDF".index(GRADED[v][0]), GRADED[v])):
        save("voices blends speeds/voice_%s_%s" % (GRADED[voice].replace("+", "plus").replace("-", "minus"), voice), misaki_said(line, "first"), voice,
             note=" " + voice + ", grade " + GRADED[voice])
    index += ["", "## Blends and speeds, through misaki (B)", ""]
    for name, weights in (("af_heart alone", {"af_heart": 1.0}), ("af_heart 66% + af_sky 34% (the owner last night)", {"af_heart": 0.66, "af_sky": 0.34}),
                          ("af_heart 70% + af_bella 30%", {"af_heart": 0.7, "af_bella": 0.3}),
                          ("am_michael alone", {"am_michael": 1.0}), ("am_onyx 59% + am_adam 41% (Choi Sung-min last night)", {"am_onyx": 0.59, "am_adam": 0.41}),
                          ("am_michael 70% + am_fenrir 30%", {"am_michael": 0.7, "am_fenrir": 0.3})):
        save("voices blends speeds/blend_" + name.split(" (")[0].replace(" ", "_").replace("%", ""), misaki_said(line, "first"), blend(kokoro, weights), note=" " + name)
    for speed in (0.85, 0.95, 1.0, 1.1, 1.17):
        save("voices blends speeds/speed_%.2f" % speed, misaki_said(line, "first"), "af_heart", speed, note=" speed %.2f" % speed)
    with open(os.path.join(folder, "index.md"), "w", encoding="utf-8") as f:
        f.write("\n".join(index) + "\n")
    print("Readers:", len([n for n in os.listdir(folder) if n.endswith(".wav")]), "in", folder)


# The voices another model copies from a clip (tools/moss_trial.py), and what they say: about eight
# seconds of plain, warm talk, no Korean in it.
REF_VOICES = ["af_heart", "af_bella", "am_michael", "am_fenrir"]
REF_LINE = ("It's been a long day, but the night's only just starting. Pull up a stool, have something warm to eat, "
            "and tell me what's been going on.")


def refs(kokoro_dir, folder):
    kokoro = kokoro_for(kokoro_dir, "full", 4)
    os.makedirs(folder, exist_ok=True)
    for voice in REF_VOICES:
        audio, rate = kokoro.create(REF_LINE, voice=voice, lang="en-us")
        sf.write(os.path.join(folder, voice + ".wav"), audio, rate)
        print("%s: %.1fs" % (voice, len(audio) / rate))


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--kokoro", default=r"C:\Code\kokoro")
    parser.add_argument("--out", default="logs/voices/trial")
    parser.add_argument("--ollama-model", default="llama3.1:8b")
    parser.add_argument("--speed", action="store_true")
    parser.add_argument("--samples", action="store_true")
    parser.add_argument("--readers", action="store_true")
    parser.add_argument("--refs", default="", metavar="DIR", help="only: clips of REF_VOICES for a model that copies voices, into DIR")
    parser.add_argument("--try", dest="tries", action="append", metavar="LINE", help="with --readers: a line of your own, A to D (again for more)")
    parser.add_argument("--korean", default="", help="with --try: words to take as Korean that the game doesn't know, comma-separated")
    parser.add_argument("--folder", default="", help="with --try: the folder under --out (default: tries)")
    parser.add_argument("--load", type=float, default=0.0, metavar="MINUTES",
                        help="speak nonstop for this long (only that), for the game's frame times beside it")
    parser.add_argument("--threads", type=int, default=4, help="for --load")
    args = parser.parse_args()
    if args.load > 0:
        os.makedirs(args.out, exist_ok=True)
        load(args.kokoro, args.out, args.load, args.threads)
        return
    if args.refs:
        refs(args.kokoro, args.refs)
        return
    if args.readers:
        KOREAN.update(w.strip().lower() for w in args.korean.split(",") if w.strip())
        readers(args.kokoro, args.out, args.tries, args.folder or ("tries" if args.tries else "readers"))
        return
    both = not args.speed and not args.samples
    os.makedirs(args.out, exist_ok=True)
    if args.samples or both:
        samples(args.kokoro, args.out)
    if args.speed or both:
        speed_trial(args.kokoro, args.out, args.ollama_model)


if __name__ == "__main__":
    main()
