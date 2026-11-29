"""Checks the game's sounds by their numbers (sound step 1a), since Claude can't hear them.

Reads the WAVs and sounds.json that tools/export_sounds.gd writes (reports/sounds/ by
default) and measures each one: its length, peak and loudness, and against what it should
measure (sound/sound_list.gd's expect, from kit_sounds.gd's EXPECT): the pitch at a moment,
the notes' starts (a jingle in time), a buzz's pulses, the band a place leaves (a phone's
speaker), whether a loop runs with no gaps and joins without a click, whether it's noisy.
Prints a line per sound and writes check.txt and check.json beside the WAVs; exits 1 if
anything's off.

    python tools/check_sounds.py [folder]
"""

import json
import sys
import wave
from pathlib import Path

import numpy as np

FRAME = 0.01  # seconds per loudness frame


def read(path):
    with wave.open(str(path)) as w:
        rate = w.getframerate()
        data = np.frombuffer(w.readframes(w.getnframes()), dtype=np.int16).astype(np.float64) / 32768.0
        if w.getnchannels() > 1:
            data = data.reshape(-1, w.getnchannels()).mean(axis=1)
    return data, rate


def db(x):
    return 20.0 * np.log10(max(x, 1e-9))


def frames(x, rate, secs=FRAME):
    n = max(1, int(secs * rate))
    count = len(x) // n
    if count == 0:
        return np.array([np.sqrt(np.mean(x ** 2))])
    return np.sqrt(np.mean(x[: count * n].reshape(count, n) ** 2, axis=1))


def pitch(x, rate, at, low=60.0, high=1500.0):
    """The pitch at a moment, by autocorrelation (the first strong peak)."""
    window = 2048
    start = int(at * rate)
    seg = x[start: start + window]
    if len(seg) < window // 2:
        return 0.0
    seg = seg - seg.mean()
    half = len(seg) // 2
    energy = np.sum(seg[:half] ** 2)
    if energy <= 0:
        return 0.0
    lags = np.arange(max(2, int(rate / high)), min(half, int(rate / low) + 1))
    scores = np.array([np.sum(seg[:half] * seg[lag: lag + half]) for lag in lags]) / energy
    if scores.max() < 0.3:
        return 0.0
    for k in range(1, len(scores) - 1):
        if scores[k] >= 0.85 * scores.max() and scores[k] >= scores[k - 1] and scores[k] >= scores[k + 1]:
            a, b, c = scores[k - 1], scores[k], scores[k + 1]
            bend = (a - c) / (2 * (a - 2 * b + c)) if (a - 2 * b + c) != 0 else 0.0
            return rate / (lags[k] + max(-0.5, min(0.5, bend)))
    return 0.0


def onsets(x, rate):
    """When notes start (seconds): spectral flux, the spectrum's rises from one 10ms step to
    the next summed, its peaks picked (a note under one still ringing shows up too)."""
    hop, size = int(FRAME * rate), 512
    if len(x) < size:
        return [0.0]
    window = np.hanning(size)
    padded = np.concatenate([np.zeros(size), x])
    count = (len(padded) - size) // hop
    mags = np.array([np.abs(np.fft.rfft(padded[i * hop: i * hop + size] * window)) for i in range(count)])
    mags = np.log1p(mags * 10.0)
    flux = np.concatenate([[0.0], np.maximum(mags[1:] - mags[:-1], 0.0).sum(axis=1)])
    top = flux.max()
    if top <= 0:
        return []
    found = []
    for i in range(1, len(flux) - 1):
        if flux[i] >= top * 0.2 and flux[i] >= flux[i - 1] and flux[i] >= flux[i + 1]:
            # the frame's window ends at i*hop in the padded signal: the note starts about there
            t = max(0.0, (i * hop) / rate - size / rate * 0.5)
            if not found or t - found[-1] > 0.06:
                found.append(t)
    return found


def pulses(x, rate):
    """The stretches of sound and the gaps between them: [(start, end)]."""
    env = frames(x, rate)
    on = env > env.max() * 0.1
    spans, start = [], None
    for i, v in enumerate(on):
        if v and start is None:
            start = i
        if not v and start is not None:
            spans.append((start * FRAME, i * FRAME))
            start = None
    if start is not None:
        spans.append((start * FRAME, len(on) * FRAME))
    return [s for s in spans if s[1] - s[0] > 0.05]


def outside_band(x, rate, low, high):
    """How much of its energy is outside low to high Hz (0 to 1)."""
    spectrum = np.abs(np.fft.rfft(x)) ** 2
    freqs = np.fft.rfftfreq(len(x), 1.0 / rate)
    total = spectrum.sum()
    if total <= 0:
        return 0.0
    # (a filter's edge is a slope, not a wall: a third of an octave's grace each side)
    inside = spectrum[(freqs >= low / 1.26) & (freqs <= high * 1.26)].sum()
    return 1.0 - inside / total


def flatness(x):
    """Noisy (near 1) or tonal (near 0)."""
    spectrum = np.abs(np.fft.rfft(x[: 8192] if len(x) > 8192 else x)) + 1e-12
    return float(np.exp(np.mean(np.log(spectrum))) / np.mean(spectrum))


def check(entry, folder):
    x, rate = read(folder / entry["file"])
    want = entry.get("expect", {}) or {}
    secs = len(x) / rate
    found = {"seconds": round(secs, 3), "peak_db": round(db(np.abs(x).max()), 1), "rms_db": round(db(np.sqrt(np.mean(x ** 2))), 1)}
    off = []
    if found["rms_db"] < -45:
        off.append("barely there (rms %.1fdB)" % found["rms_db"])
    if np.mean(np.abs(x) > 0.98) > 0.001:
        off.append("clipped")
    if "seconds" in want:
        lo, hi = want["seconds"]
        if not lo <= secs <= hi:
            off.append("%.2fs long, wants %.2f to %.2f" % (secs, lo, hi))
    for at, hz in want.get("pitch", []):
        got = pitch(x, rate, at)
        found.setdefault("pitch", []).append([at, round(got, 1)])
        if got == 0 or abs(got - hz) / hz > 0.04:
            off.append("pitch at %.2fs %.0fHz, wants %.0fHz" % (at, got, hz))
    if want.get("rising"):
        a, b = pitch(x, rate, secs * 0.15), pitch(x, rate, secs * 0.6)
        found["rising"] = [round(a, 1), round(b, 1)]
        if not (a > 0 and b > a * 1.1):
            off.append("pitch doesn't rise (%.0f to %.0fHz)" % (a, b))
    if "notes" in want:
        got = onsets(x, rate)
        found["notes"] = [round(t, 2) for t in got]
        missed = [t for t in want["notes"] if not any(abs(t - g) <= 0.04 for g in got)]
        if missed:
            off.append("notes missing at %s (found %s)" % (missed, found["notes"]))
    if "pulses" in want:
        on, gap, count = want["pulses"]
        spans = pulses(x, rate)
        found["pulses"] = [[round(a, 2), round(b, 2)] for a, b in spans]
        if len(spans) != count:
            off.append("%d pulses, wants %d" % (len(spans), count))
        for a, b in spans:
            if abs((b - a) - on) > 0.06:
                off.append("a pulse %.2fs long, wants %.2f" % (b - a, on))
        for (a1, b1), (a2, _b2) in zip(spans, spans[1:]):
            if abs((a2 - b1) - gap) > 0.06:
                off.append("a gap of %.2fs, wants %.2f" % (a2 - b1, gap))
    if "band" in want:
        lo, hi = want["band"]
        outside = outside_band(x, rate, max(lo, 1.0), hi)
        found["outside_band"] = round(outside, 3)
        if outside > 0.15:
            off.append("%.0f%% of it outside %.0f to %.0fHz" % (outside * 100, lo, hi))
    if want.get("noisy"):
        flat = flatness(x)
        found["flatness"] = round(flat, 3)
        if flat < 0.05:
            off.append("tonal, wants noisy (flatness %.3f)" % flat)
    if want.get("loop"):
        # A click is a jump bigger than the sound ever jumps on its own from sample to sample.
        jump = abs(x[-1] - x[0])
        usual = np.percentile(np.abs(np.diff(x)), 99.9)
        found["loop_join"] = round(float(jump / max(usual, 1e-9)), 2)
        if jump > usual * 1.5:
            off.append("clicks where it loops (a jump %.1f times its biggest usual step)" % (jump / max(usual, 1e-9)))
    if want.get("no_gaps"):
        env = frames(x, rate, 0.1)
        dip = db(env.min() / max(env.max(), 1e-9))
        found["deepest_dip_db"] = round(dip, 1)
        if dip < -20:
            off.append("a gap (drops %.0fdB)" % dip)
    return found, off


def main():
    folder = Path(sys.argv[1]) if len(sys.argv) > 1 else Path(__file__).resolve().parent.parent / "reports" / "sounds"
    listing = json.loads((folder / "sounds.json").read_text(encoding="utf-8"))["sounds"]
    lines, results, bad = [], [], 0
    for entry in listing:
        found, off = check(entry, folder)
        results.append({"name": entry["name"], "group": entry["group"], "found": found, "off": off})
        bad += bool(off)
        lines.append("%s %-18s %5.2fs peak %5.1fdB rms %5.1fdB%s" % ("FAIL" if off else "ok  ", entry["name"], found["seconds"],
            found["peak_db"], found["rms_db"], ("  " + "; ".join(off)) if off else ""))
    lines.append("%d sounds, %d off" % (len(listing), bad))
    text = "\n".join(lines)
    print(text)
    (folder / "check.txt").write_text(text + "\n", encoding="utf-8")
    (folder / "check.json").write_text(json.dumps(results, indent=1), encoding="utf-8")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
