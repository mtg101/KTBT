"""The AI voices' service: Kokoro (a local voice model) behind a small HTTP server on this PC, for
the game (scripts/sound/spoken.gd starts it, asks it for each line, and stops it).

Runs on Kokoro's own Python (3.10-3.13 with kokoro-onnx; TOOLCHAIN.md 6c), on the CPU:

    <kokoro>\\python\\python.exe tools/kokoro_server.py --kokoro <kokoro> --port 8197 --parent <the game's process id>

GET  /health  {"ok": true, "voices": [...], "load_s": ...} once the model's loaded.
POST /say     {"pieces": [["en", "Welcome to "], ["ko", "dʒˈʌŋhiːnɛ"], ...], "blend": {"af_heart": 0.6,
              "af_sarah": 0.4}, "speed": 1.0}: the line's sounds, the English pieces through espeak and
              the Korean ones as the game gives them (rules/korean_sounds.gd); answers 16-bit mono
              samples (X-Sample-Rate, X-Seconds, X-Took-Ms headers).
POST /quit    stops it.

One line at a time (a lock: the CPU's threads go to one line, not shared out). With --parent, it stops
by itself when the game's gone (a crash leaves no Kokoro behind). Each line noted in --log.
"""

import argparse
import ctypes
import json
import os
import sys
import threading
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

import numpy as np
import onnxruntime as ort
from kokoro_onnx import Kokoro

LANG = "en-us"


def alive(pid):
    """Whether a process is still running (Windows; os.kill(pid, 0) there would end it)."""
    kernel = ctypes.windll.kernel32
    handle = kernel.OpenProcess(0x1000, False, pid)  # (PROCESS_QUERY_LIMITED_INFORMATION)
    if not handle:
        return False
    code = ctypes.c_ulong()
    kernel.GetExitCodeProcess(handle, ctypes.byref(code))
    kernel.CloseHandle(handle)
    return code.value == 259  # (STILL_ACTIVE)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--kokoro", required=True, help="the folder with models\\kokoro-v1.0.onnx and voices-v1.0.bin")
    parser.add_argument("--port", type=int, default=8197)
    parser.add_argument("--threads", type=int, default=4)
    parser.add_argument("--parent", type=int, default=0)
    parser.add_argument("--log", default="")
    args = parser.parse_args()
    log_file = open(args.log, "a", encoding="utf-8") if args.log else sys.stdout

    def note(text):
        log_file.write("%s %s\n" % (time.strftime("%H:%M:%S"), text))
        log_file.flush()

    started = time.perf_counter()
    options = ort.SessionOptions()
    options.intra_op_num_threads = args.threads
    options.inter_op_num_threads = 1
    models = os.path.join(args.kokoro, "models")
    session = ort.InferenceSession(os.path.join(models, "kokoro-v1.0.onnx"), sess_options=options, providers=["CPUExecutionProvider"])
    kokoro = Kokoro.from_session(session, os.path.join(models, "voices-v1.0.bin"))
    voices = sorted(kokoro.get_voices())
    kokoro.create("Ready.", voice="af_heart", lang=LANG)  # (the first line's slower: done before anyone waits on it)
    load_s = time.perf_counter() - started
    note("Kokoro loaded in %.1fs, %d threads, %d voices" % (load_s, args.threads, len(voices)))
    lock = threading.Lock()

    def phonemes_of(pieces):
        out = ""
        for kind, text in pieces:
            if kind == "ko":
                said = text
            elif any(c.isalpha() for c in text):
                said = kokoro.tokenizer.phonemize(text, LANG).strip()
            else:
                said = text.strip()  # (punctuation alone: its pause)
            if not said:
                continue
            glued = said[0] in ".,!?;:~…'’)" or out == ""  # (punctuation straight after the word before it)
            out += ("" if glued else " ") + said
        return out

    def style_of(blend):
        style = None
        for name, weight in blend.items():
            if name not in voices:
                continue
            part = kokoro.get_voice_style(name) * float(weight)
            style = part if style is None else style + part
        return style if style is not None else kokoro.get_voice_style("af_heart")

    class Handler(BaseHTTPRequestHandler):
        def _answer(self, code, body, kind="application/json", headers=None):
            self.send_response(code)
            self.send_header("Content-Type", kind)
            self.send_header("Content-Length", str(len(body)))
            for key, value in (headers or {}).items():
                self.send_header(key, value)
            self.end_headers()
            self.wfile.write(body)

        def do_GET(self):
            if self.path == "/health":
                self._answer(200, json.dumps({"ok": True, "voices": voices, "load_s": round(load_s, 2), "threads": args.threads}).encode())
            else:
                self._answer(404, b"{}")

        def do_POST(self):
            length = int(self.headers.get("Content-Length", 0))
            body = self.rfile.read(length) if length else b""
            if self.path == "/quit":
                self._answer(200, b"{}")
                threading.Thread(target=server.shutdown, daemon=True).start()
                return
            if self.path != "/say":
                self._answer(404, b"{}")
                return
            try:
                asked = json.loads(body)
                phonemes = phonemes_of(asked["pieces"])
                with lock:
                    began = time.perf_counter()
                    samples, rate = kokoro.create(phonemes, voice=style_of(asked.get("blend", {})), speed=float(asked.get("speed", 1.0)),
                                                  lang=LANG, is_phonemes=True)
                    took = time.perf_counter() - began
            except Exception as error:  # noqa: BLE001 (any line that fails: said, and the game babbles it)
                note("failed: %s" % error)
                self._answer(500, json.dumps({"error": str(error)}).encode())
                return
            pcm = (np.clip(samples, -1.0, 1.0) * 32767.0).astype("<i2").tobytes()
            seconds = len(samples) / rate
            note("said %.1fs in %.2fs: %s" % (seconds, took, phonemes[:80]))
            self._answer(200, pcm, "application/octet-stream",
                         {"X-Sample-Rate": str(rate), "X-Seconds": "%.3f" % seconds, "X-Took-Ms": str(int(took * 1000))})

        def log_message(self, *_):
            pass  # (each line's noted above instead)

    server = ThreadingHTTPServer(("127.0.0.1", args.port), Handler)

    if args.parent:
        def watch():
            while alive(args.parent):
                time.sleep(2.0)
            note("the game's gone: stopping")
            server.shutdown()
        threading.Thread(target=watch, daemon=True).start()

    note("listening on 127.0.0.1:%d" % args.port)
    server.serve_forever()
    note("stopped")


if __name__ == "__main__":
    main()
