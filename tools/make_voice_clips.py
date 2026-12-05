"""The AI voices' clips: each a short line said by one of Kokoro's American voices (or a blend of two),
which MOSS-TTS-Nano copies to speak in that voice (tools/voices_server.py). Into voices/clips/, committed,
so nobody needs Kokoro to play: only to remake them.

Runs on Kokoro's own Python (TOOLCHAIN.md 6c), with audiotsm (pip install audiotsm) for the older voices:

    C:\\Code\\kokoro\\python\\python.exe tools/make_voice_clips.py

Kokoro's voices all sound young, so an older person's clip is the voice lowered a little (its pitch down,
its length kept). Kokoro-82M and its voices: Apache-2.0 (LICENSE-ASSETS.md). Which clip a person gets:
scripts/rules/voices.gd SPOKEN (the names here and there must match: test_voices.gd checks).
"""

import argparse
import os

import numpy as np
import onnxruntime as ort
import soundfile as sf
from audiotsm import wsola
from audiotsm.io.array import ArrayReader, ArrayWriter
from kokoro_onnx import Kokoro

PROJECT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
# Plain, warm talk, no Korean in it: about eight seconds, what MOSS copies the voice from.
LINE = ("It's been a long day, but the night's only just starting. Pull up a stool, have something warm to eat, "
        "and tell me what's been going on.")
LOWER = -2.5  # semitones, for the old
# name: (Kokoro's voices and shares, semitones). Women's and men's, young (under 35), mid (35 to 54), old;
# _soft: breathier, for a soft or shy speaker. Kokoro's best-graded voices first (its VOICES.md).
CLIPS = {
    "woman_young_1": ({"af_heart": 1.0}, 0), "woman_young_2": ({"af_bella": 1.0}, 0), "woman_young_soft": ({"af_nicole": 1.0}, 0),
    "woman_mid_1": ({"af_aoede": 1.0}, 0), "woman_mid_2": ({"af_kore": 1.0}, 0), "woman_mid_3": ({"af_sarah": 1.0}, 0),
    "woman_old_1": ({"af_sarah": 0.6, "af_kore": 0.4}, LOWER), "woman_old_2": ({"af_heart": 0.5, "af_aoede": 0.5}, LOWER),
    "man_young_1": ({"am_puck": 1.0}, 0), "man_young_2": ({"am_fenrir": 1.0}, 0), "man_young_soft": ({"am_echo": 1.0}, 0),
    "man_mid_1": ({"am_michael": 1.0}, 0), "man_mid_2": ({"am_michael": 0.6, "am_onyx": 0.4}, 0), "man_mid_3": ({"am_fenrir": 0.6, "am_eric": 0.4}, 0),
    "man_old_1": ({"am_michael": 0.6, "am_onyx": 0.4}, LOWER), "man_old_2": ({"am_fenrir": 0.5, "am_adam": 0.5}, LOWER),
}


def lowered(samples, semitones):
    """Pitch down, length kept: stretched longer by resampling (lower and slower), then WSOLA back to length."""
    factor = 2.0 ** (-semitones / 12.0)
    positions = np.arange(0, len(samples), 1.0 / factor)
    longer = np.interp(positions, np.arange(len(samples)), samples).astype(np.float32)
    writer = ArrayWriter(1)
    wsola(1, speed=factor).run(ArrayReader(longer.reshape(1, -1)), writer)
    return writer.data.reshape(-1)


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--kokoro", default=r"C:\Code\kokoro")
    parser.add_argument("--out", default=os.path.join(PROJECT, "voices", "clips"))
    args = parser.parse_args()
    options = ort.SessionOptions()
    options.intra_op_num_threads = 4
    models = os.path.join(args.kokoro, "models")
    session = ort.InferenceSession(os.path.join(models, "kokoro-v1.0.onnx"), sess_options=options, providers=["CPUExecutionProvider"])
    kokoro = Kokoro.from_session(session, os.path.join(models, "voices-v1.0.bin"))
    os.makedirs(args.out, exist_ok=True)
    for name, (blend, semitones) in CLIPS.items():
        style = sum(kokoro.get_voice_style(voice) * share for voice, share in blend.items())
        samples, rate = kokoro.create(LINE, voice=style, lang="en-us")
        if semitones:
            samples = lowered(samples, semitones)
        sf.write(os.path.join(args.out, name + ".wav"), samples, rate)
        print("%s: %.1fs (%s%s)" % (name, len(samples) / rate, " + ".join("%s %d%%" % (v, s * 100) for v, s in blend.items()),
                                    ", %.1f semitones" % semitones if semitones else ""))


if __name__ == "__main__":
    main()
