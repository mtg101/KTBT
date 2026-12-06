"""The itch.io page's own pictures (PLAN: pretending to release it), into docs/release/:

  banner.png      the show's title in the game's pixel font over the stage, cut from a still of a real
                  night (a --stills run's, half or full size: the stage is where the game draws it)
  background.png  the game's street fronts in a row under the night sky, dimmed, for behind the page

    python tools/art/itch_art.py --still logs/stills/<when>/<still>.png

The art is the game's own (art/streets, fonts/galmuri), so it's CC BY-SA as the rest (LICENSE-ASSETS).
"""
import argparse
import os
import random

from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, "docs", "release")
STAGE = (24, 60, 1896, 516)  # the stage in a 1920 x 1080 window (halved for a half-size still)
NIGHT = (20, 22, 42)  # the sky behind the tent late in the night (as the stills show it)
GOLD = (242, 193, 74)  # the sign's yellow
PAPER = (239, 230, 210)
FONT = os.path.join(ROOT, "fonts", "galmuri", "Galmuri11.ttf")
BANNER_WIDTH = 960  # itch's page is about this wide


def pixel_text(text: str, size: int, colour, scale: int) -> Image.Image:
	"""Text drawn at the font's own pixel size, then scaled up square (crisp pixels, as the game's)."""
	font = ImageFont.truetype(FONT, size)
	left, top, right, bottom = font.getbbox(text)
	small = Image.new("RGBA", (right - left + 2, bottom - top + 2), (0, 0, 0, 0))
	draw = ImageDraw.Draw(small)
	draw.text((1 - left, 1 - top), text, font=font, fill=(0, 0, 0, 255))  # (a drop shadow, one pixel)
	draw.text((-left, -top), text, font=font, fill=colour + (255,))
	return small.resize((small.width * scale, small.height * scale), Image.NEAREST)


def banner(still_path: str) -> Image.Image:
	still = Image.open(still_path).convert("RGB")
	half = still.width < 1920
	box = tuple(v // 2 for v in STAGE) if half else STAGE
	stage = still.crop(box)
	stage = stage.resize((BANNER_WIDTH, round(stage.height * BANNER_WIDTH / stage.width)), Image.LANCZOS)
	title = pixel_text("KOREAN TENT BAR TROPES", 11, GOLD, 3)
	line = pixel_text("포장마차  ·  a Korean tent bar at night, as a reality show", 11, PAPER, 1)
	band = 12 + title.height + 8 + line.height + 12
	out = Image.new("RGB", (BANNER_WIDTH, band + stage.height), NIGHT)
	out.paste(title, ((BANNER_WIDTH - title.width) // 2, 12), title)
	out.paste(line, ((BANNER_WIDTH - line.width) // 2, 12 + title.height + 8), line)
	out.paste(stage, (0, band))
	return out


def background(seed: int = 7) -> Image.Image:
	"""A night street: the game's building fronts side by side along the bottom, scaled up 3x, dimmed."""
	width, height, scale = 1920, 1080, 3
	out = Image.new("RGB", (width, height), NIGHT)
	draw = ImageDraw.Draw(out)
	for y in range(height):  # the sky a little lighter towards the street's glow
		t = y / height
		draw.line([(0, y), (width, y)], fill=tuple(round(c + (d - c) * t * t) for c, d in zip(NIGHT, (44, 34, 52))))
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
	return Image.blend(Image.new("RGB", out.size, NIGHT), out, 0.55)  # (dimmed: the page's text goes over it)


def main() -> None:
	parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
	parser.add_argument("--still", required=True, help="a still of a night (logs/stills/...), for the banner's stage")
	options = parser.parse_args()
	os.makedirs(OUT, exist_ok=True)
	made = banner(options.still)
	made.save(os.path.join(OUT, "banner.png"))
	background().save(os.path.join(OUT, "background.png"))
	print("wrote docs/release/banner.png (%d x %d) and background.png (1920 x 1080)" % made.size)


if __name__ == "__main__":
	main()
