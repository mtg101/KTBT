"""MOSS-TTS-Nano on the graphics card through DirectML (any card on Windows; nothing for players to install
but onnxruntime-directml): its video memory and speed, quiet and with Ollama writing (the night's load),
the full model against the int8 copy. PLAN, Voices, question 6.

Runs on MOSS's Python, with onnxruntime-directml in its own folder (TOOLCHAIN.md 6d), so the CPU set-up
is left as it is:

    C:\\Code\\moss\\python\\python.exe tools/moss_gpu.py [--models models_int8] [--ollama]

Prints, and adds a line to logs/voices/moss/gpu.json.
"""

import argparse
import json
import os
import subprocess
import sys
import threading
import time
import urllib.request

MOSS = r"C:\Code\moss"
LINES = ["Ajumma, I'll have the 순대, a side of 계란말이, and a bottle of 소주, please.",
         "You're not going yet, you just got here. You eat, drink, and then you go.",
         "감사합니다, that was delicious.",
         "Is the 짜장면 ready yet? I'm starving.",
         "Two plates of 떡볶이, please, and make them spicy!",
         "죄송합니다, I knocked your glass over."]


def video_memory_mb():
    out = subprocess.run(["nvidia-smi", "--query-gpu=memory.used", "--format=csv,noheader,nounits"], capture_output=True, text=True)
    return int(out.stdout.strip().splitlines()[0])


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--models", default="models")
    parser.add_argument("--ollama", action="store_true", help="time it with Ollama writing all the while")
    parser.add_argument("--cpu", action="store_true", help="the same on the CPU, to compare")
    args = parser.parse_args()
    project = os.getcwd()
    ref = os.path.join(project, "logs", "voices", "moss", "refs", "af_heart.wav")
    if not args.cpu:
        sys.path.insert(0, os.path.join(MOSS, "ort_dml"))
    import numpy as np
    import onnxruntime as ort
    sys.path.insert(1, os.path.join(MOSS, "repo"))
    os.chdir(os.path.join(MOSS, "repo"))
    import ort_cpu_runtime
    from onnx_tts_runtime import OnnxTtsRuntime

    if not args.cpu:
        ort_cpu_runtime._resolve_ort_providers = lambda _p: ["DmlExecutionProvider", "CPUExecutionProvider"]
        plain = ort.InferenceSession

        def on_dml(path, sess_options=None, providers=None, **kw):  # (DirectML wants these off)
            sess_options = sess_options or ort.SessionOptions()
            sess_options.enable_mem_pattern = False
            sess_options.execution_mode = ort.ExecutionMode.ORT_SEQUENTIAL
            return plain(path, sess_options=sess_options, providers=providers, **kw)
        ort.InferenceSession = on_dml
        ort_cpu_runtime.ort.InferenceSession = on_dml

    stop = threading.Event()
    if args.ollama:
        def ollama():
            body = json.dumps({"model": "llama3.1:8b", "prompt": "Write a long, rambling story about a night at a Korean tent bar.",
                               "stream": False, "options": {"num_predict": 300}}).encode()
            while not stop.is_set():
                request = urllib.request.Request("http://127.0.0.1:11434/api/generate", data=body, headers={"Content-Type": "application/json"})
                urllib.request.urlopen(request, timeout=120).read()
        threading.Thread(target=ollama, daemon=True).start()
        time.sleep(5)  # (Ollama's model loaded and writing before measuring)
    before = video_memory_mb()
    started = time.perf_counter()
    runtime = OnnxTtsRuntime(model_dir=os.path.join(MOSS, args.models), thread_count=3, max_new_frames=375,
                             do_sample=True, sample_mode="fixed", execution_provider="cpu")
    load_s = time.perf_counter() - started
    used = [s.get_providers()[0] for s in [getattr(v, "session", v) for v in runtime.sessions.values()] if hasattr(s, "get_providers")]
    codes = runtime.encode_reference_audio(ref)
    made, took = 0.0, 0.0
    for n, text in enumerate(LINES + LINES[:1]):
        prepared = runtime.prepare_synthesis_text(text=text, voice="", enable_wetext=False, enable_normalize_tts_text=True)["text"]
        rows = runtime.build_voice_clone_request_rows(codes, runtime.encode_text(prepared))
        t = time.perf_counter()
        frames = runtime.generate_audio_frames(rows)
        wave = runtime.decode_full_audio_safe(frames)
        if n == 0:
            continue  # (the first: warming up)
        took += time.perf_counter() - t
        made += max(np.asarray(wave).shape) / 48000
    after = video_memory_mb()
    stop.set()
    result = {"where": "CPU" if args.cpu else "DirectML", "models": args.models, "ollama_writing": args.ollama,
              "providers": sorted(set(used)), "load_s": round(load_s, 1), "x_real_time": round(made / took, 2),
              "video_memory_mb": after - before}
    print(json.dumps(result))
    os.chdir(project)
    with open(os.path.join("logs", "voices", "moss", "gpu.json"), "a", encoding="utf-8") as f:
        f.write(json.dumps(result) + "\n")


if __name__ == "__main__":
    main()
