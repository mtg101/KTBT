extends RefCounted
## The videos' rules (Stage 4 of the instant replays: docs/mockups/videos.html): a "film" is a
## second or two of the recorder's frames (bar/recorder.gd), cut as a line's said (or a snapshot's
## taken), close on whoever it's about, kept with the bar at 3am if the show uses it (3am's clips,
## the next-episode teaser, a customer's post, the next night's "Previously on…") as a strip: its
## frames one under another in a PNG beside the bar's save (SaveStore.pictures_folder). Pure
## rules: the cut, the strip, which to keep, and finding one by who said what.

const Replays = preload("res://scripts/rules/replays.gd")

const SECONDS := 2.0  # a film: the last 2 seconds of frames when it's cut
const AFTER := 1.0  # real seconds after the line's said that it's cut (a second before it, a second after)
const STEP := 2  # every 2nd frame: the recorder's 24 a second, kept as 12
const CROP := Vector2i(160, 90)  # art pixels: whoever it's about, as the replay frames them
const MOST_LINES := 30  # lines' films held a night at once (the oldest let go, unless pinned)
const MOST_KEPT := 8  # films kept with the bar a night (the clips, the teaser's, the posts', the recap's)
const RECAP_SLOW := 0.75  # "Previously on…": last night's playing behind a beat, a little slowed
const MIN_FRAMES := 6  # fewer than this: no film
const SEASON_KEEP := 10  # films a season keeps once it's ended: its finale's, then its most watched clips' (the rest let go)


## A film from the recorder's frames (at fps a second): the last SECONDS, every STEP-th, each cut
## to CROP round centre (art pixels) inside frame (the frames' size). [] if too few.
static func cut(frames: Array, fps: int, centre: Vector2, frame: Vector2i) -> Array:
	var last := frames.slice(maxi(frames.size() - roundi(SECONDS * fps), 0))
	var rect := Replays.crop(centre, frame, CROP)
	var out := []
	for k in range(0, last.size(), STEP):
		var image: Image = last[k]
		out.append(image.get_region(rect.intersection(Rect2i(Vector2i.ZERO, image.get_size()))))
	return out if out.size() >= MIN_FRAMES else []


## The frames a second a film plays at (the recorder's, kept every STEP-th).
static func fps_of(recorder_fps: int) -> int:
	@warning_ignore("integer_division")
	return maxi(recorder_fps / STEP, 1)


## The sound kept beside a film's strip (its file: the strip's name, as a WAV).
static func sound_file(file: String) -> String:
	return file.get_basename() + ".wav" if file != "" else ""


## The stretch of the recorder's frames' times a film's cut from (its stamps: the recorder's last
## SECONDS', as cut's frames), from its first frame to the end of its last: Vector2(from, to), or
## Vector2.ZERO with none.
static func heard_span(stamps: PackedFloat64Array, fps: int) -> Vector2:
	var first := maxi(stamps.size() - roundi(SECONDS * fps), 0)
	if first >= stamps.size():
		return Vector2.ZERO
	return Vector2(stamps[first], stamps[-1] + 1.0 / maxi(fps, 1))


## A film's frames as one strip (one under another), for the PNG.
static func strip(frames: Array) -> Image:
	if frames.is_empty():
		return null
	var first: Image = frames[0]
	var out := Image.create(first.get_width(), first.get_height() * frames.size(), false, first.get_format())
	for k in frames.size():
		out.blit_rect(frames[k], Rect2i(Vector2i.ZERO, first.get_size()), Vector2i(0, k * first.get_height()))
	return out


## A strip back into its frames (count of them).
static func unstrip(sheet: Image, count: int) -> Array:
	var out := []
	if sheet == null or count <= 0:
		return out
	@warning_ignore("integer_division")
	var height := sheet.get_height() / count
	for k in count:
		out.append(sheet.get_region(Rect2i(0, k * height, sheet.get_width(), height)))
	return out


## The key a line's film is held under: who said what (the clips, the teaser and the recap all
## carry the speaker and their words).
static func key(speaker: String, text: String) -> String:
	return "%s|%s" % [speaker, text.strip_edges()]


## A kept film for a recap beat about someone (last night's entry's "films"): theirs, the first
## kept; {} if none.
static func for_who(films: Array, who: String) -> Dictionary:
	for film in films:
		if str(film.get("who", "")) == who:
			return film
	return {}


## A season ended: which of its films to keep (file -> true), of the diary's entries in it. The
## finale's all (tomorrow's "Previously on…" plays them), then its most watched clips' films, up
## to SEASON_KEEP in all (the season page and the diary's best are what's looked back at).
static func season_keeps(entries: Array) -> Dictionary:
	var keep := {}
	var clips := []
	for entry in entries:
		for file in films_of(entry):
			if bool(entry.get("finale", false)):
				keep[file] = true
		for clip in entry.get("clips", []):
			if not (clip.get("film", {}) as Dictionary).is_empty():
				clips.append(clip)
	clips.sort_custom(func(a, b): return int(a.get("views", 0)) > int(b.get("views", 0)))
	for clip in clips:
		if keep.size() >= SEASON_KEEP:
			break
		keep[str(clip["film"].get("file", ""))] = true
	return keep


## Every film file a diary entry names: its clips', its "films" (for the recap), its posts' reels.
static func films_of(entry: Dictionary) -> Array:
	var files := []
	var held: Array = entry.get("clips", []).map(func(clip): return clip.get("film", {})) + entry.get("films", []) 		+ entry.get("socials", []).map(func(post): return post.get("film", {}))
	for film in held:
		var file := str((film as Dictionary).get("file", ""))
		if file != "" and not files.has(file):
			files.append(file)
	return files


## An entry with the films not in keep taken off it (so its screens show the face, as an older
## night's); the files let go, to delete.
static func thinned(entry: Dictionary, keep: Dictionary) -> Array:
	var gone := films_of(entry).filter(func(file): return not keep.has(file))
	for clip in entry.get("clips", []):
		if gone.has(str(clip.get("film", {}).get("file", ""))):
			clip.erase("film")
	for post in entry.get("socials", []):
		if gone.has(str(post.get("film", {}).get("file", ""))):
			post.erase("film")
	if entry.has("films"):
		entry["films"] = entry["films"].filter(func(film): return not gone.has(str(film.get("file", ""))))
	return gone
