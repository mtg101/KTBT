"""Cuts KTBT's trailer from footage of real nights (PLAN: pretending to release it, the videos):
title cards in a smooth font, as the game's screens, the night's stills played as the stage in letterbox, the game's
own shared clips, the game's music under it and its stings on the cuts. Every shot is in SHOTS below,
so a new cut is a new list; ffmpeg does the work (the game's own, in ffmpeg/), nothing opens.

    python tools/trailer.py [--out build/trailer/ktbt_trailer.mp4]

The stand-in (6 Dec) was cut from the overnight stills (half size); this one (7 Dec) from a new bar's first
night, real AI, its stills at full size (ffmpeg's window capture saw only black: Godot draws with Vulkan),
with two of the clips the game shared for movement.

The sound (8 Dec, the user: "pretty crap... I think it might be the rain"): every game sound is made at
full level (peak 0.9), so the stings went in quieter than the music's bed (STING_VOLUME), each cut to its
shot and faded (the rain's 6 seconds of noise hissed on over the next card); the noisy ones softened
(SOFTER: the rain quieter still, its hiss filtered); the music's second time round faded in over the
end of its first (it's 40 seconds, the cut longer: it jumped back to its start); and it all brought to
YouTube's loudness (LOUDNESS, loudnorm).
"""
import argparse
import os
import shutil
import subprocess
import sys
import tempfile

from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
FFMPEG = os.path.join(ROOT, "ffmpeg", "ffmpeg.exe")
# The cards' words in a smooth font, as the game's own screens are (Godot's, Malgun Gothic for its Korean
# on Windows): the pixel font (Galmuri, the stage's signs) blown up 4 to 6 times came out blocky, its
# soft edges turned to grey squares (8 Dec, the user).
FONT_BOLD = "C:/Windows/Fonts/malgunbd.ttf"
FONT = "C:/Windows/Fonts/malgun.ttf"
SIZE = (1920, 1080)
FPS = 30
NIGHT = (15, 16, 32)
GOLD = (242, 193, 74)
PAPER = (239, 230, 210)
PINK = (242, 137, 154)
STAGE_HALF = (12, 30, 948, 258)  # the stage in a half-size still (960 x 540)
MUSIC = "ganggangsullae"  # (sounds/<name>.wav: the game's own arrangement, 40 seconds)
MUSIC_VOLUME = 0.6
MUSIC_CROSSFADE = 3.0  # seconds its second time round fades in over the end of its first
STING_VOLUME = 0.45  # a sting over the music (they're made at full level, as loud as the music or louder)
STING_FADE = 0.3  # each faded out at its shot's end, never running into the next
SOFTER = {"rain": (0.35, 2500), "whoosh": (0.7, 6000)}  # noisy ones: their volume (times STING_VOLUME), and a low-pass (Hz) for their hiss
LOUDNESS = "loudnorm=I=-14:TP=-1.5:LRA=11"  # (YouTube's level; the peaks kept under -1.5 dB)

STILLS = "logs/stills/2026-12-07_06-07-40"  # (a new bar's first night, real AI, full size: 7 Dec)
OPENING = "logs/stills/2026-12-08_13-29-54"  # (a new bar being made, the casting board beside the tent: 8 Dec, after 7 Dec's slots looked off over it)
SHARED = "logs/shared/Jeong-hee-ne Pocha S1E5 - Yeong-seon, the first bite/Jeong-hee-ne Pocha S1E5 - Yeong-seon, the first bite.mp4"
RECORDER = "logs/recorder/shared/Byeolbit Pocha S1E5 - Ji-ho, the %s/Byeolbit Pocha S1E5 - Ji-ho, the %s.mp4"


def still_no(n: int, stills: str = STILLS) -> str:
	"""Still number n of the night (its file named by number, then the time or the screen)."""
	folder = os.path.join(ROOT, stills)
	return stills + "/" + next(f for f in sorted(os.listdir(folder)) if f.startswith("%05d_" % n) and f.endswith(".png"))


# Each shot: (kind, what, seconds, sting at its start or "").
#   title: a still shown whole, the picture slowly pushed in;  card: lines of text (gold first, then paper)
#   stage: stills (first, last) in order, the stage cut out and letterboxed;  still: a still shown whole
#   clip: (file, from second)
SHOTS = [
	("title", still_no(7, OPENING), 3.0, "open_tarp"),
	("card", ["Every night is an episode.", "포장마차 · 6pm to 3am"], 2.2, "tv_dugeun"),
	("still", still_no(4, OPENING), 2.2, "screen_stamp"),
	("still", still_no(5, OPENING), 2.0, "screen_stamp"),
	("still", still_no(44), 2.2, "whoosh"),  # (the first episode's card with its words: 43 caught it before they came in; 8 Dec, the user)
	("stage", (STILLS, 45, 50), 3.5, "rain"),
	("card", ["You don't run the bar.", "You're the show's PD."], 2.4, "tv_dugeun"),
	("stage", (STILLS, 49, 49), 1.8, "screen_stamp"),
	("stage", (STILLS, 57, 57), 1.8, "screen_stamp"),
	("stage", (STILLS, 60, 60), 1.8, "screen_stamp"),
	("stage", (STILLS, 61, 61), 1.8, "screen_stamp"),
	("still", still_no(51), 2.6, "whoosh"),
	("clip", (RECORDER % ("triple replay", "triple replay"), 0.0), 3.5, "whoosh"),
	("clip", (RECORDER % ("freeze", "freeze"), 0.3), 3.0, ""),
	("card", ["Every customer, every word:", "written by an AI on your own PC."], 3.2, "tv_dugeun"),
	("still", still_no(84), 2.4, "whoosh"),
	("still", still_no(81), 2.2, "tv_kaching"),
	("still", still_no(97), 3.0, "screen_stamp"),
	("end", still_no(7, OPENING), 4.5, "tv_fanfare"),
]


def run(args: list) -> None:
	done = subprocess.run([FFMPEG, "-v", "error", "-y"] + args, capture_output=True, text=True)
	if done.returncode != 0:
		sys.exit("trailer: ffmpeg failed:\n" + done.stderr[-2000:])


def words(text: str, colour, size: int, bold: bool = False) -> Image.Image:
	"""A line of words, smooth, with a soft drop shadow."""
	font = ImageFont.truetype(FONT_BOLD if bold else FONT, size)
	left, top, right, bottom = font.getbbox(text)
	drop = max(2, size // 18)
	out = Image.new("RGBA", (right - left + drop + 2, bottom - top + drop + 2), (0, 0, 0, 0))
	draw = ImageDraw.Draw(out)
	draw.text((drop - left, drop - top), text, font=font, fill=(0, 0, 0, 160))
	draw.text((-left, -top), text, font=font, fill=colour + (255,))
	return out


def card(lines: list) -> Image.Image:
	out = Image.new("RGB", SIZE, NIGHT)
	pictures = [words(line, GOLD, 84, True) if i == 0 else words(line, PAPER, 56) for i, line in enumerate(lines)]
	y = (SIZE[1] - sum(p.height for p in pictures) - 40 * (len(pictures) - 1)) // 2
	for p in pictures:
		out.paste(p, ((SIZE[0] - p.width) // 2, y), p)
		y += p.height + 40
	return out


def letterbox(still: str) -> Image.Image:
	"""The stage cut from a still, as wide as the screen, black above and below (the show's TV look)."""
	image = Image.open(still).convert("RGB")
	k = image.width / 960.0
	stage = image.crop(tuple(round(v * k) for v in STAGE_HALF))
	stage = stage.resize((SIZE[0], round(stage.height * SIZE[0] / stage.width)), Image.LANCZOS)
	out = Image.new("RGB", SIZE, (0, 0, 0))
	out.paste(stage, (0, (SIZE[1] - stage.height) // 2))
	return out


def whole(still: str) -> Image.Image:
	return Image.open(still).convert("RGB").resize(SIZE, Image.LANCZOS)


def end_card(still: str) -> Image.Image:
	out = whole(still)
	band = Image.new("RGB", (SIZE[0], 150), NIGHT)
	out.paste(band, (0, SIZE[1] - 150))
	line = words("Free on itch.io  ·  Windows  ·  the AI runs on your own PC", PAPER, 40)
	out.paste(line, ((SIZE[0] - line.width) // 2, SIZE[1] - 150 + (150 - line.height) // 2), line)
	return out


def still_video(picture: Image.Image, seconds: float, out: str, work: str, push: bool = False) -> None:
	path = os.path.join(work, os.path.basename(out) + ".png")
	picture.save(path)
	frames = round(seconds * FPS)
	zoom = "zoompan=z='1+0.06*on/%d':x='iw/2-(iw/zoom/2)':y='ih/2-(ih/zoom/2)':d=%d:s=%dx%d:fps=%d," % (frames, frames, SIZE[0], SIZE[1], FPS) if push else ""
	run(["-loop", "1", "-i", path, "-t", "%.3f" % seconds, "-vf", zoom + "scale=%d:%d,fps=%d,format=yuv420p" % (SIZE[0], SIZE[1], FPS),
		"-c:v", "libx264", "-preset", "medium", "-crf", "18", "-an", out])


def make_shot(shot: tuple, index: int, work: str) -> str:
	kind, what, seconds, _sting = shot
	out = os.path.join(work, "shot_%02d.mp4" % index)
	if kind == "title":
		still_video(whole(what), seconds, out, work, push=True)
	elif kind == "card":
		still_video(card(what), seconds, out, work)
	elif kind == "still":
		still_video(whole(what), seconds, out, work, push=True)
	elif kind == "end":
		still_video(end_card(what), seconds, out, work)
	elif kind == "stage":
		folder, first, last = what
		names = sorted(f for f in os.listdir(os.path.join(ROOT, folder)) if f.endswith(".png") and not f.startswith("sheet") and first <= int(f[:5]) <= last)
		listing = os.path.join(work, "stage_%02d.txt" % index)
		each = seconds / len(names)
		with open(listing, "w", encoding="utf-8") as f:
			for i, name in enumerate(names):
				frame = os.path.join(work, "stage_%02d_%02d.png" % (index, i))
				letterbox(os.path.join(ROOT, folder, name)).save(frame)
				f.write("file '%s'\nduration %.3f\n" % (frame.replace("\\", "/"), each))
			f.write("file '%s'\n" % frame.replace("\\", "/"))
		run(["-f", "concat", "-safe", "0", "-i", listing, "-t", "%.3f" % seconds, "-vf", "scale=%d:%d,fps=%d,format=yuv420p" % (SIZE[0], SIZE[1], FPS),
			"-c:v", "libx264", "-preset", "medium", "-crf", "18", "-an", out])
	elif kind == "clip":
		path, start = what
		run(["-ss", "%.3f" % start, "-i", os.path.join(ROOT, path), "-t", "%.3f" % seconds,
			"-vf", "scale=%d:%d:force_original_aspect_ratio=decrease,pad=%d:%d:(ow-iw)/2:(oh-ih)/2,fps=%d,format=yuv420p" % (SIZE + SIZE + (FPS,)),
			"-c:v", "libx264", "-preset", "medium", "-crf", "18", "-an", out])
	return out


def main() -> None:
	parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
	parser.add_argument("--out", default=os.path.join(ROOT, "build", "trailer", "ktbt_trailer.mp4"))
	options = parser.parse_args()
	os.makedirs(os.path.dirname(options.out), exist_ok=True)
	work = tempfile.mkdtemp(prefix="ktbt_trailer_")
	try:
		parts, stings, at = [], [], 0.0
		for i, shot in enumerate(SHOTS):
			parts.append(make_shot(shot, i, work))
			if shot[3] != "":
				stings.append((shot[3], at, shot[2]))
			at += shot[2]
		listing = os.path.join(work, "shots.txt")
		with open(listing, "w", encoding="utf-8") as f:
			f.writelines("file '%s'\n" % p.replace("\\", "/") for p in parts)
		picture = os.path.join(work, "picture.mp4")
		run(["-f", "concat", "-safe", "0", "-i", listing, "-vf", "fps=%d,format=yuv420p" % FPS, "-c:v", "libx264", "-preset", "medium", "-crf", "18", "-an", picture])  # (re-encoded: copying scrambled the shots' times)
		# The sound: the music under it all (its second time round faded in over its first's end),
		# fading out at the end; each shot's sting at its start, quieter, cut to its shot and faded;
		# then all of it brought to YouTube's loudness.
		music = os.path.join(ROOT, "sounds", MUSIC + ".wav")
		inputs = ["-i", picture, "-i", music, "-i", music]
		mix = ["[1:a]aresample=48000,aformat=channel_layouts=stereo[m1]", "[2:a]aresample=48000,aformat=channel_layouts=stereo[m2]",
			"[m1][m2]acrossfade=d=%.1f:c1=tri:c2=tri,apad,atrim=0:%.3f,afade=t=out:st=%.3f:d=2.5,volume=%.2f[m]" % (MUSIC_CROSSFADE, at, at - 2.5, MUSIC_VOLUME)]
		for j, (sting, when, length) in enumerate(stings):
			inputs += ["-i", os.path.join(ROOT, "sounds", sting + ".wav")]
			volume, lowpass = SOFTER.get(sting, (1.0, 0))
			mix.append("[%d:a]aresample=48000,aformat=channel_layouts=stereo,%satrim=0:%.3f,afade=t=out:st=%.3f:d=%.2f,volume=%.3f,adelay=%d|%d[s%d]" % (
				j + 3, ("lowpass=f=%d," % lowpass) if lowpass else "", length, max(0.0, length - STING_FADE), STING_FADE, STING_VOLUME * volume,
				when * 1000, when * 1000, j))
		mix.append("[m]%samix=inputs=%d:normalize=0:duration=first,%s[a]" % ("".join("[s%d]" % j for j in range(len(stings))), len(stings) + 1, LOUDNESS))
		run(inputs + ["-filter_complex", ";".join(mix), "-map", "0:v", "-map", "[a]", "-c:v", "copy", "-c:a", "aac", "-b:a", "192k", "-ar", "48000", "-ac", "2", "-shortest", options.out])
		print("wrote %s (%.1f s, %d shots)" % (options.out, at, len(SHOTS)))
	finally:
		shutil.rmtree(work, ignore_errors=True)


if __name__ == "__main__":
	main()
