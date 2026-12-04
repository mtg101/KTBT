"""Voices played faster, as a podcast app does: each sample sped up without its pitch changing, so the
speeds and ways of doing it can be compared by ear (tools/voice_compare.py makes the page).

Runs on MOSS's Python (it has audiotsm, MIT: pip install audiotsm), on a folder of samples:

    C:\\Code\\moss\\python\\python.exe tools/voice_speeds.py logs/voices/moss/samples_int8 logs/voices/moss/speeds

Into <out>/<speed>_<way>/, each file as it was named (1.0_as_made: the samples as they are), with the
index.md copied, so each version is a column of the page. Ways: WSOLA (overlapping bits of the sound
slid to fit: what most podcast apps do, best for speech) and a phase vocoder (smoother, can sound
washed out).
"""

import os
import shutil
import sys

import numpy as np
import soundfile as sf
from audiotsm import phasevocoder, wsola
from audiotsm.io.array import ArrayReader, ArrayWriter

SPEEDS = [(1.25, "wsola"), (1.5, "wsola"), (2.0, "wsola"), (1.5, "phase_vocoder")]
WAYS = {"wsola": wsola, "phase_vocoder": phasevocoder}


def faster(samples, speed, way):
    """samples (frames x channels) speed times faster, its pitch kept."""
    channels = samples.T.astype(np.float32)
    reader = ArrayReader(channels)
    writer = ArrayWriter(channels.shape[0])
    WAYS[way](channels.shape[0], speed=speed).run(reader, writer)
    return writer.data.T


def main():
    if len(sys.argv) < 3:
        print(__doc__)
        return
    source, out = sys.argv[1], sys.argv[2]
    names = sorted(n for n in os.listdir(source) if n.endswith(".wav"))
    as_made = os.path.join(out, "1.0_as_made")
    os.makedirs(as_made, exist_ok=True)
    for name in names:
        shutil.copy2(os.path.join(source, name), as_made)
    for folder in [as_made] + [os.path.join(out, "%s_%s" % (s, w)) for s, w in SPEEDS]:
        os.makedirs(folder, exist_ok=True)
        if os.path.exists(os.path.join(source, "index.md")):
            shutil.copy2(os.path.join(source, "index.md"), folder)
    open(os.path.join(out, ".gdignore"), "w").close()
    for speed, way in SPEEDS:
        folder = os.path.join(out, "%s_%s" % (speed, way))
        for name in names:
            samples, rate = sf.read(os.path.join(source, name), always_2d=True)
            sf.write(os.path.join(folder, name), faster(samples, speed, way), rate)
        print(folder, len(names))


if __name__ == "__main__":
    main()
