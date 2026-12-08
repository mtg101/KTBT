"""The itch.io page's own pictures (PLAN: pretending to release it), into docs/release/:

  banner.png      the show's title, smooth, over the stage, cut from a still of a real night (a --stills
                  run's, half or full size: the stage is where the game draws it)
  background.png  the game's street fronts in a row under the night sky, dimmed, its edges fading into
                  the page's colour: set in itch's theme with Repeat off and Fixed ticked (it stays put
                  as the page scrolls, with no seam on a screen wider or taller than it)
  cover.png       630 x 500 (itch's 315:250), from a still of the title screen
  screenshot_N.png  stills of the game as they are, in the order given

    python tools/art/itch_art.py --still <a night's still> [--cover <the title's still>] [--shots <still> ...] [--out <folder>]

The art is the game's own (art/streets, fonts/galmuri), so it's CC BY-SA as the rest (LICENSE-ASSETS).
"""
import argparse
import os
import random

from PIL import Image, ImageChops, ImageDraw, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, "docs", "release")
STAGE = (24, 60, 1896, 516)  # the stage in a 1920 x 1080 window (halved for a half-size still)
NIGHT = (20, 22, 42)  # the sky behind the tent late in the night (as the stills show it)
GOLD = (242, 193, 74)  # the sign's yellow
PAPER = (239, 230, 210)
PAGE = (15, 16, 32)  # the page's own colour in itch's theme (#0f1020, RELEASE.md's step 20)
# The banner's words smooth, as the game's screens are (Godot's, Malgun Gothic for Korean on Windows): the
# pixel font scaled up came out blocky (8 Dec, the user, as the trailer's cards).
FONT_BOLD = "C:/Windows/Fonts/malgunbd.ttf"
FONT = "C:/Windows/Fonts/malgun.ttf"
BANNER_WIDTH = 960  # itch's page is about this wide


def words(text: str, size: int, colour, bold: bool = False) -> Image.Image:
	"""A line of words, smooth, with a soft drop shadow."""
	font = ImageFont.truetype(FONT_BOLD if bold else FONT, size)
	left, top, right, bottom = font.getbbox(text)
	drop = max(1, size // 16)
	out = Image.new("RGBA", (right - left + drop + 2, bottom - top + drop + 2), (0, 0, 0, 0))
	draw = ImageDraw.Draw(out)
	draw.text((drop - left, drop - top), text, font=font, fill=(0, 0, 0, 170))
	draw.text((-left, -top), text, font=font, fill=colour + (255,))
	return out


def banner(still_path: str) -> Image.Image:
	still = Image.open(still_path).convert("RGB")
	half = still.width < 1920
	box = tuple(v // 2 for v in STAGE) if half else STAGE
	stage = still.crop(box)
	stage = stage.resize((BANNER_WIDTH, round(stage.height * BANNER_WIDTH / stage.width)), Image.LANCZOS)
	title = words("Korean Tent Bar Tropes", 40, GOLD, True)
	line = words("포장마차  ·  a Korean tent bar at night, as a reality show", 17, PAPER)
	band = 12 + title.height + 8 + line.height + 12
	out = Image.new("RGB", (BANNER_WIDTH, band + stage.height), NIGHT)
	out.paste(title, ((BANNER_WIDTH - title.width) // 2, 12), title)
	out.paste(line, ((BANNER_WIDTH - line.width) // 2, 12 + title.height + 8), line)
	out.paste(stage, (0, band))
	return out


def background(seed: int = 7) -> Image.Image:
	"""A night street: the game's building fronts side by side along the bottom, scaled up 3x, dimmed."""
	width, height, scale = 1920, 1080, 3
	out = Image.new("RGB", (width, height), PAGE)
	draw = ImageDraw.Draw(out)
	for y in range(height):  # the sky from the page's own colour, a little lighter towards the street's glow
		t = y / height
		draw.line([(0, y), (width, y)], fill=tuple(round(c + (d - c) * t * t) for c, d in zip(PAGE, (44, 34, 52))))
	rng = random.Random(seed)
	for _ in range(120):  # a few stars
		out.putpixel((rng.randrange(width), rng.randrange(height // 2)), (90, 94, 130))
	fronts = sorted(f for f in os.listdir(os.path.join(ROOT, "art", "streets")) if f.endswith(".png") and not f.startswith("overpass"))  # (an overpass is wider than the page)
	rng.shuffle(fronts)
	x = -rng.randrange(40, 120)
	i = 0
	while x < width:
		front = Image.open(os.path.join(ROOT, "art", "streets", fronts[i % len(fronts)])).convert("RGBA")
		front = front.resize((front.width * scale, front.height * scale), Image.NEAREST)
		out.paste(front, (x, height - front.height), front)
		x += front.width + rng.randrange(0, 4) * scale
		i += 1
	out = Image.blend(Image.new("RGB", out.size, PAGE), out, 0.55)  # (dimmed: the page's text goes over it)
	# Its edges fade into the page's colour (left and right 240 px, the top 360, the bottom 24): fixed
	# behind the page, a wider or taller screen shows the plain colour past it, with no seam.
	mask = Image.new("L", out.size, 255)
	shade = ImageDraw.Draw(mask)
	for x in range(width):
		for edge in (240,):
			if x < edge or x >= width - edge:
				t = min(x, width - 1 - x) / edge
				shade.line([(x, 0), (x, height)], fill=round(255 * t * t * (3 - 2 * t)))
	fade = Image.new("L", out.size, 255)
	rows = ImageDraw.Draw(fade)
	for y in range(height):
		t = 1.0
		if y < 360:
			t = y / 360
		elif y >= height - 24:
			t = (height - 1 - y) / 24
		rows.line([(0, y), (width, y)], fill=round(255 * t * t * (3 - 2 * t)))
	mask = ImageChops.multiply(mask, fade)
	return Image.composite(out, Image.new("RGB", out.size, PAGE), mask)


def cover(still_path: str) -> Image.Image:
	"""The title screen's middle (the title, the tent), at itch's cover shape, 630 x 500."""
	still = Image.open(still_path).convert("RGB")
	k = still.width / 960.0
	# The top-left corner's badges (STANDBY, the bar's account) covered by the top-right's, mirrored: the rays match.
	corner = (0, 0, round(250 * k), round(62 * k))
	still.paste(still.crop((still.width - corner[2], 0, still.width, corner[3])).transpose(Image.FLIP_LEFT_RIGHT), corner[:2])
	box = (round(140 * k), 0, round(820 * k), round(540 * k))  # (680 x 540 of a 960 x 540 still: 315:250, the title whole)
	return still.crop(box).resize((630, 500), Image.LANCZOS)


CREW_BADGE = (280, 10, 564, 54)  # "CREW RUNNING · NIGHT 1 OF 1" in the top bar of a 1920 x 1080 still (autoplay's, not a player's)


def without_badge(still: Image.Image) -> Image.Image:
	"""The autoplay crew's badge painted out with the top bar's own colour, when it's there (its green)."""
	k = still.width / 1920.0
	box = tuple(round(v * k) for v in CREW_BADGE)
	r, g, b = still.getpixel((box[0] + round(8 * k), (box[1] + box[3]) // 2))
	if g > 150 and g > r + 40:
		still.paste(still.getpixel((box[0] - round(8 * k), box[1] + 2)), box)
	return still


def main() -> None:
	parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
	parser.add_argument("--still", required=True, help="a still of a night (logs/stills/...), for the banner's stage")
	parser.add_argument("--cover", default="", help="a still of the title screen, for the cover")
	parser.add_argument("--shots", nargs="*", default=[], help="stills to use as the page's screenshots, in order")
	parser.add_argument("--out", default=OUT, help="the folder (docs/release by default)")
	options = parser.parse_args()
	os.makedirs(options.out, exist_ok=True)
	made = banner(options.still)
	made.save(os.path.join(options.out, "banner.png"))
	background().save(os.path.join(options.out, "background.png"))
	print("wrote banner.png (%d x %d) and background.png (1920 x 1080)" % made.size)
	if options.cover != "":
		cover(options.cover).save(os.path.join(options.out, "cover.png"))
		print("wrote cover.png (630 x 500)")
	for i, shot in enumerate(options.shots):
		without_badge(Image.open(shot).convert("RGB")).save(os.path.join(options.out, "screenshot_%d.png" % (i + 1)))
	if options.shots:
		print("wrote %d screenshots" % len(options.shots))


if __name__ == "__main__":
	main()
