"""The AI voices' service: MOSS-TTS-Nano (a small local voice model that speaks Korean as well as English)
behind a small HTTP server on this PC, for the game (scripts/sound/spoken.gd starts it, asks it for each
line, and stops it).

Runs on MOSS's own Python, from its code and its int8 models, on the CPU (TOOLCHAIN.md 6d):

    <moss>\\python\\python.exe tools/voices_server.py --moss <moss> --port 8197 --parent <the game's process id>

GET  /health  {"ok": true, "voices": [...], "load_s": ...} once the model's loaded.
POST /say     {"text": "감사합니다, that was delicious.", "voice": "woman_young_1", "speed": 1.5}: the line
              (its Korean words in Hangul: rules/korean_words.gd) in that voice, copied from its clip in
              voices/clips/, sped up to speed without its pitch changing (WSOLA, as a podcast app does);
              answers 16-bit mono samples at 24 kHz (X-Sample-Rate), sent as they're made (chunked),
              so the game can start playing a line half a second in rather than once it's all made.
              The game hanging up stops it.
POST /quit    stops it.

One line at a time (a lock), on 3 threads: the model's steps are small, so more threads don't help
(tools/moss_trial.py, 4 Dec). Each voice's clip is worked out once and kept: all of them just after
loading, one at a time between lines (each takes about a second), or the first time it's wanted.
With --parent, it stops by itself when the game's gone. Each line noted in --log.
"""

import argparse
import ctypes
import json
import os
import queue
import sys
import threading
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

import numpy as np
from audiotsm import wsola
from audiotsm.io.array import ArrayReader, ArrayWriter

PROJECT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CLIPS = os.path.join(PROJECT, "voices", "clips")
MODEL_RATE = 48000  # the model's
RATE = 24000  # what's sent (speech needs no more; half the samples for the game to feed)
PAUSE_S = 0.25  # between the pieces of a long line
FIRST_FRAMES = 3  # frames (12.5 a second of speech) decoded and sent first: soon
NEXT_FRAMES = 4  # then this many at a time (small: the game's fed steadily; decoded beside the making, so no slower)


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


def mono(waveform):
    """The model's audio (48 kHz, stereo, either way round) as one channel."""
    wave = np.asarray(waveform, dtype=np.float32)
    if wave.ndim == 1:
        return wave
    if wave.shape[0] <= 2 and wave.shape[0] < wave.shape[-1]:
        return wave.mean(axis=0)
    return wave.mean(axis=-1)


def halved(samples):
    """48 kHz to 24 kHz (each pair averaged)."""
    samples = samples[: len(samples) // 2 * 2]
    return samples.reshape(-1, 2).mean(axis=1).astype(np.float32)


class Faster:
    """Sped up without its pitch changing (WSOLA, as a podcast app does), a chunk at a time."""

    def __init__(self, speed):
        self.tsm = wsola(1, speed=speed) if abs(speed - 1.0) >= 0.01 else None
        self.writer = ArrayWriter(1)
        self.taken = 0

    def _new(self):
        data = self.writer.data.reshape(-1)
        out = data[self.taken:]
        self.taken = len(data)
        return out

    def add(self, samples):
        if self.tsm is None:
            return samples
        self.tsm.run(ArrayReader(samples.reshape(1, -1)), self.writer, flush=False)
        return self._new()

    def end(self):
        if self.tsm is None:
            return np.zeros(0, dtype=np.float32)
        finished = False
        while not finished:
            _, finished = self.tsm.flush_to(self.writer)
        return self._new()


class HungUp(Exception):
    """The game stopped listening (a line cut short, or gone): the rest isn't made."""


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--moss", required=True, help="the folder with repo\\, models_int8\\ (or models\\) and python\\")
    parser.add_argument("--port", type=int, default=8197)
    parser.add_argument("--threads", type=int, default=3)
    parser.add_argument("--parent", type=int, default=0)
    parser.add_argument("--log", default="")
    args = parser.parse_args()
    sys.stdout.reconfigure(encoding="utf-8")  # (Hangul in the notes, with no --log)
    log_file = open(args.log, "a", encoding="utf-8") if args.log else sys.stdout

    def note(text):
        log_file.write("%s %s\n" % (time.strftime("%H:%M:%S"), text))
        log_file.flush()

    started = time.perf_counter()
    sys.path.insert(0, os.path.join(args.moss, "repo"))
    os.chdir(os.path.join(args.moss, "repo"))  # (its code finds its own files from there)
    from onnx_tts_runtime import OnnxTtsRuntime
    models = os.path.join(args.moss, "models_int8")
    if not os.path.isdir(models):
        models = os.path.join(args.moss, "models")
    runtime = OnnxTtsRuntime(model_dir=models, thread_count=args.threads, max_new_frames=375,
                             do_sample=True, sample_mode="fixed", execution_provider="cpu")
    voices = sorted(name[:-4] for name in os.listdir(CLIPS) if name.endswith(".wav"))
    codes = {}  # voice: its clip worked out (once)
    lock = threading.Lock()

    def say(text, voice, speed, send):
        """The line made frame by frame, each few frames decoded, sped up and sent (send(samples)).
        Its seconds sent, and when the first sound went (seconds from the start)."""
        if voice not in voices:
            voice = voices[0]
        if voice not in codes:
            codes[voice] = runtime.encode_reference_audio(os.path.join(CLIPS, voice + ".wav"))
        prepared = runtime.prepare_synthesis_text(text=text, voice="", enable_wetext=False, enable_normalize_tts_text=True)["text"]
        pieces = runtime.split_voice_clone_text(prepared, max_tokens=75) or [prepared]
        speeder = Faster(speed)
        began = time.perf_counter()
        sent = {"samples": 0, "first": None}

        def out(samples):
            if len(samples) == 0:
                return
            if sent["first"] is None:
                sent["first"] = time.perf_counter() - began
            sent["samples"] += len(samples)
            send(samples)

        # The frames are decoded, sped up and sent by a thread of their own, beside the making
        # (the decoding's a sixth of the time: alongside, it costs nothing).
        chunks = queue.Queue()
        failed = []

        def sender():
            while True:
                job = chunks.get()
                if job is None:
                    return
                if failed:
                    continue
                try:
                    if isinstance(job, str):  # (a new piece: the decoder starts afresh, a pause first)
                        runtime.codec_streaming_session.reset()
                        if job == "pause":
                            out(speeder.add(np.zeros(int(RATE * PAUSE_S), dtype=np.float32)))
                        continue
                    decoded = runtime.codec_streaming_session.run_frames(job)
                    if decoded is not None and decoded[1] > 0:
                        audio, length = decoded
                        out(speeder.add(halved(mono(audio[0, :, :length]))))
                except Exception as error:  # noqa: BLE001 (HungUp too: the making's stopped next frame)
                    failed.append(error)

        thread = threading.Thread(target=sender, daemon=True)
        thread.start()
        try:
            for index, piece in enumerate(pieces):
                chunks.put("pause" if index else "start")
                rows = runtime.build_voice_clone_request_rows(codes[voice], runtime.encode_text(piece))
                pending = []
                budget = [FIRST_FRAMES if index == 0 else NEXT_FRAMES]

                def on_frame(_frames, _step, frame):
                    if failed:
                        raise failed[0]
                    pending.append(list(frame))
                    if len(pending) >= budget[0]:
                        chunks.put(pending[:])
                        pending.clear()
                        budget[0] = NEXT_FRAMES

                runtime.generate_audio_frames(rows, on_frame=on_frame)
                if pending:
                    chunks.put(pending[:])
        finally:
            chunks.put(None)
            thread.join()
            runtime.codec_streaming_session.reset()
        if failed:
            raise failed[0]
        out(speeder.end())
        return sent["samples"] / RATE, sent["first"] or 0.0

    say("Ready.", voices[0], 1.0, lambda _samples: None)  # (the first line's slower: done before anyone waits on it)
    load_s = time.perf_counter() - started
    note("MOSS loaded in %.1fs from %s, %d threads, %d voices" % (load_s, os.path.basename(models), args.threads, len(voices)))

    class Handler(BaseHTTPRequestHandler):
        protocol_version = "HTTP/1.1"  # (for a chunked answer)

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
                text, voice, speed = str(asked["text"]), str(asked.get("voice", "")), float(asked.get("speed", 1.0))
            except Exception as error:  # noqa: BLE001
                self._answer(400, json.dumps({"error": str(error)}).encode())
                return

            def send(samples):
                pcm = (np.clip(samples, -1.0, 1.0) * 32767.0).astype("<i2").tobytes()
                try:
                    self.wfile.write(b"%x\r\n" % len(pcm) + pcm + b"\r\n")
                    self.wfile.flush()
                except OSError as error:
                    raise HungUp() from error

            with lock:
                self.send_response(200)
                self.send_header("Content-Type", "application/octet-stream")
                self.send_header("Transfer-Encoding", "chunked")
                self.send_header("X-Sample-Rate", str(RATE))
                self.end_headers()
                began = time.perf_counter()
                try:
                    seconds, first = say(text, voice, speed, send)
                    note("said %.1fs in %.2fs, its first sound in %.2fs (%s, %.2fx): %s" % (
                        seconds, time.perf_counter() - began, first, voice, speed, text[:80]))
                except HungUp:
                    note("cut short after %.2fs: %s" % (time.perf_counter() - began, text[:80]))
                    self.close_connection = True
                    return
                except Exception as error:  # noqa: BLE001 (a line that fails: ended where it got to; nothing sent, the game babbles it)
                    note("failed: %s" % error)
                try:
                    self.wfile.write(b"0\r\n\r\n")
                    self.wfile.flush()
                except OSError:
                    self.close_connection = True

        def log_message(self, *_):
            pass  # (each line's noted above instead)

    server = ThreadingHTTPServer(("127.0.0.1", args.port), Handler)

    def warm():
        """Each voice's clip worked out now, one at a time between lines, so nobody's first line waits for it."""
        for voice in voices:
            with lock:
                if voice not in codes:
                    codes[voice] = runtime.encode_reference_audio(os.path.join(CLIPS, voice + ".wav"))
        note("every voice ready (%d)" % len(voices))
    threading.Thread(target=warm, daemon=True).start()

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
