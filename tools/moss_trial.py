"""Voices: a look at MOSS-TTS-Nano (a small local voice model that speaks Korean as well as English) on
this PC's CPU, against Kokoro, which speaks only English (PLAN, Voices: a model that speaks Korean).

Runs on MOSS's own Python (3.12, with its ONNX packages), not the project's, and from its code:

    C:\\Code\\moss\\python\\python.exe tools/moss_trial.py --moss C:\\Code\\moss

<moss>: repo\\ (github.com/OpenMOSS/MOSS-TTS-Nano), models\\MOSS-TTS-Nano-100M-ONNX and
models\\MOSS-Audio-Tokenizer-Nano-ONNX (Hugging Face, OpenMOSS-Team), python\\. TOOLCHAIN.md 6d.

Each voice copied from one of the game's clips (voices/clips/, made from Kokoro's voices by
make_voice_clips.py: Apache-2.0, where every voice came from is plain); the lines the user picked to hear the Korean in (4 Dec), the Korean
written in Hangul, as the game would send it. Into <out>/samples (index.md says which is which),
then timed: quiet, and with Ollama writing all the while (the night's real load), into speed.json.
"""

import argparse
import json
import os
import sys
import threading
import time
import urllib.request

import soundfile as sf

# The user's lines (4 Dec), the Korean in Hangul; then one all Korean and one all English, to hear each alone.
LINES = [
    ("kimchi", "The 김치 here is the best in the whole neighbourhood."),
    ("tteokbokki", "Two plates of 떡볶이, please, and make them spicy!"),
    ("jjajangmyeon", "Is the 짜장면 ready yet? I'm starving."),
    ("gamsahamnida", "감사합니다, that was delicious."),
    ("annyeonghaseyo", "안녕하세요! Is there room for two?"),
    ("ye_jeonha", "예, 전하! Your 소주, as you command."),
    ("joesonghamnida", "죄송합니다, I knocked your glass over."),
    ("ga_ga", "가, 가! Go home, you've had enough."),
    ("all_korean", "어서 오세요! 뭐 드릴까요?"),
    ("all_english", "You're not going yet, you just got here. You eat, drink, and then you go."),
]
OLLAMA = "http://127.0.0.1:11434"


class OllamaBusy:
    """Keeps Ollama writing (the night's load) until stopped."""

    def __init__(self, model):
        self.model = model
        self.stop = threading.Event()
        self.thread = threading.Thread(target=self._run, daemon=True)

    def _run(self):
        body = json.dumps({"model": self.model, "prompt": "Write a long, rambling story about a night at a Korean tent bar.",
                           "stream": False, "options": {"num_predict": 300}}).encode()
        while not self.stop.is_set():
            try:
                request = urllib.request.Request(OLLAMA + "/api/generate", data=body, headers={"Content-Type": "application/json"})
                urllib.request.urlopen(request, timeout=120).read()
            except Exception as error:  # noqa: BLE001 (a trial: say it and stop)
                print("  Ollama:", error)
                return

    def __enter__(self):
        self.thread.start()
        time.sleep(3.0)  # (under way before timing)
        return self

    def __exit__(self, *_):
        self.stop.set()


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--moss", default=r"C:\Code\moss")
    parser.add_argument("--refs", default="voices/clips", help="the voices' clips (make_voice_clips.py)")
    parser.add_argument("--out", default="logs/voices/moss")
    parser.add_argument("--threads", type=int, default=4)
    parser.add_argument("--ollama-model", default="llama3.1:8b")
    parser.add_argument("--seed", type=int, default=7)
    parser.add_argument("--models", default="models", help="the model folder under --moss (models_int8: the int8 copy, a quarter the size)")
    parser.add_argument("--voices", default="", help="only these voices (comma-separated)")
    parser.add_argument("--samples", default="samples", help="the samples' folder under --out")
    parser.add_argument("--no-speed", action="store_true", help="samples only, no timings")
    parser.add_argument("--lines", default="", help="only these lines, by key (comma-separated: kimchi, gamsahamnida, all_english...)")
    args = parser.parse_args()
    project = os.getcwd()
    refs = os.path.abspath(args.refs)
    out = os.path.abspath(args.out)
    sys.path.insert(0, os.path.join(args.moss, "repo"))
    os.chdir(os.path.join(args.moss, "repo"))  # (its code finds its own files from there)
    from onnx_tts_runtime import OnnxTtsRuntime

    started = time.perf_counter()
    runtime = OnnxTtsRuntime(model_dir=os.path.join(args.moss, args.models), thread_count=args.threads, max_new_frames=375,
                             do_sample=True, sample_mode="fixed", execution_provider="cpu")
    load_s = time.perf_counter() - started
    print("MOSS loaded in %.1fs" % load_s)
    voices = sorted(name[:-4] for name in os.listdir(refs) if name.endswith(".wav"))
    if args.voices:
        voices = [v for v in voices if v in args.voices.split(",")]
    folder = os.path.join(out, args.samples)
    os.makedirs(folder, exist_ok=True)
    open(os.path.join(out, ".gdignore"), "w").close()  # (inside the project: Godot's not to import the samples)

    def say(text, voice, path):
        began = time.perf_counter()
        result = runtime.synthesize(text=text, voice="", prompt_audio_path=os.path.join(refs, voice + ".wav"), output_audio_path=path,
                                    sample_mode="fixed", do_sample=True, streaming=False, max_new_frames=375,
                                    voice_clone_max_text_tokens=75, enable_wetext=False, enable_normalize_tts_text=True, seed=args.seed)
        took = time.perf_counter() - began
        return sf.info(result["audio_path"]).duration, took  # (48 kHz stereo: the file says how long)

    index = ["# MOSS-TTS-Nano samples (CPU, %d threads)" % args.threads, "",
             "Each voice copied from a clip of one of Kokoro's (`refs/`); the Korean in Hangul. Compare with Kokoro's in `../trial2/tries` and `tries2`.", ""]
    timings = []
    for key, text in LINES:
        if args.lines and key not in args.lines.split(","):
            continue
        index += ["## %s" % text, ""]
        for voice in voices:
            name = "%s_%s" % (key, voice)
            seconds, took = say(text, voice, os.path.join(folder, name + ".wav"))
            timings.append((seconds, took))
            index.append("- `%s.wav` (%.1fs, made in %.1fs)" % (name, seconds, took))
            print("%s: %.1fs in %.1fs" % (name, seconds, took))
        index.append("")
    with open(os.path.join(folder, "index.md"), "w", encoding="utf-8") as f:
        f.write("\n".join(index) + "\n")

    def rate(pairs):
        return sum(s for s, _ in pairs) / max(sum(t for _, t in pairs), 0.001)

    if args.no_speed:
        os.chdir(project)
        return
    quiet = rate(timings)
    busy = []
    with OllamaBusy(args.ollama_model):
        for key, text in LINES[:6]:
            busy.append(say(text, voices[0], os.path.join(out, "busy.wav")))
    os.remove(os.path.join(out, "busy.wav"))
    speed = {"load_s": round(load_s, 1), "threads": args.threads, "quiet_x_real_time": round(quiet, 2),
             "with_ollama_x_real_time": round(rate(busy), 2), "slowest_line_s": round(max(t for _, t in timings + busy), 1),
             "kokoro_for_comparison": "2.8x real time with Ollama writing, 4 threads (3 Dec)"}
    with open(os.path.join(out, "speed.json"), "w", encoding="utf-8") as f:
        json.dump(speed, f, indent=2)
    print(json.dumps(speed, indent=2))
    os.chdir(project)


if __name__ == "__main__":
    main()
