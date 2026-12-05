extends RefCounted
## The shared clips' and stills' rules (Stage 5 of the instant replays: docs/mockups/share.html):
## what the game saves for the player to post, branded with its own mark (the bug: KTBT top left,
## as the loading screen's, the channel under it; the show top right; the game's full name small
## bottom right), in both shapes (16:9 as it aired, 9:16 for shorts and reels), into Downloads\KTBT.
## Pure rules: the words, the sizes, the files' names and where they go.

const GAME := "KTBT"
const GAME_NAME := "Korean Tent Bar Tropes"
const TAGLINE := "the night runs itself · you're the PD"
const WHERE := "coming to PC"  # (the end card's where to get it: no store page yet, the user, 5 Dec)
const SMALL_NAME := "ktbt · korean tent bar tropes"  # bottom right on every frame
const FOLDER := "KTBT"  # in the player's Downloads
const WIDE := Vector2i(1920, 1080)  # 16:9: the replay's 160 x 90 art pixels, 12 times over
const TALL := Vector2i(608, 1080)  # 9:16: shorts, reels, 1080 tall (the user, 5 Dec: 1920 "too big, make it 1080p tall"; 608, not 607.5: even, for H.264)
const TALL_SCALE := 1080.0 / 1920.0  # the tall one's layout (drawn for 1920 tall) at its size
const PICTURE_TOP := 186  # the tall one's picture: its top, under the bug, the show and the title card
const SQUARE := 90  # the tall one's picture: a square of the moment's art pixels, close on whoever it's about
const NOTE_SECONDS := 5.0  # the note saying where it went (real seconds; kept while hovered)

## What each moment is called in its file's name ("Byeolbit Pocha S1E5 - Ji-ho, the triple replay").
const WHAT := {"replay": "the replay", "triple": "the triple replay", "first_bite": "the first bite", "bite_triple": "the first bite",
	"freeze": "the freeze", "reaction": "the reaction", "rewind": "the rewind", "cctv": "CCTV", "pupil": "the pupil earthquake",
	"reveal": "the reveal", "cookie": "the cookie", "clip": "a clip"}

## A file's name can't have these on Windows (or a slash anywhere).
const NOT_IN_NAMES := ["<", ">", ":", "\"", "/", "\\", "|", "?", "*"]


## The shared files' folder: Downloads\KTBT (downloads: the system's Downloads folder); an
## autoplay batch's in logs (test nights don't fill Downloads); with no Downloads, the fallback
## (the bar's own, beside its save).
static func folder(downloads: String, autoplay: bool, logs: String, fallback: String) -> String:
	if autoplay:
		return logs.path_join("shared")
	if downloads == "":
		return fallback
	return downloads.path_join(FOLDER)


## How the note names the folder: "Downloads\KTBT" for the usual one (and "Downloads\KTBT\<a share's
## own>" in it), else its whole path.
static func folder_words(path: String, downloads: String) -> String:
	if downloads != "":
		var usual := downloads.path_join(FOLDER)
		if path == usual or path.begins_with(usual + "/"):
			return ("Downloads/" + FOLDER + path.substr(usual.length())).replace("/", "\\")
	return path.replace("/", "\\")


## A shared file's name, without its .png: the bar, the episode, whose and what
## ("Byeolbit Pocha S1E5 - Ji-ho, the triple replay"), safe for any folder.
static func file_stem(bar_name: String, place: Dictionary, who: String, what: String) -> String:
	var words := str(WHAT.get(what, what))
	var stem := "%s S%dE%d - %s" % [bar_name, int(place.get("season", 1)), int(place.get("episode", 1)), ("%s, %s" % [who, words]) if who != "" else words]
	for bad in NOT_IN_NAMES:
		stem = stem.replace(bad, "")
	return stem.strip_edges().left(120)


## The first name not taken in the folder (taken: file names there): stem.png, else "stem 2.png"...
static func free_name(stem: String, ext: String, taken: Array) -> String:
	var file := "%s.%s" % [stem, ext]
	var k := 2
	while taken.has(file):
		file = "%s %d.%s" % [stem, k, ext]
		k += 1
	return file


## A share's own folder (its two videos and two pictures together), named as its files: the stem,
## else "stem 2"... (taken: the folders there).
static func free_folder(stem: String, taken: Array) -> String:
	var folder_name := stem
	var k := 2
	while taken.has(folder_name):
		folder_name = "%s %d" % [stem, k]
		k += 1
	return folder_name


## The tall one's name beside the wide one's: "... (vertical).png".
static func tall_name(wide_name: String) -> String:
	return "%s (vertical).%s" % [wide_name.get_basename(), wide_name.get_extension()]


## The show, top right: "BYEOLBIT POCHA · S1 EP 5" (and the time under it, if given).
static func show_line(bar_name: String, place: Dictionary) -> String:
	return "%s · S%d EP %d" % [bar_name.to_upper(), int(place.get("season", 1)), int(place.get("episode", 1))]


## The square of a moment's picture (its art pixels: size) for the tall one, close on its middle.
static func square(size: Vector2i) -> Rect2i:
	var side := mini(mini(size.x, size.y), SQUARE)
	@warning_ignore("integer_division")
	return Rect2i((size.x - side) / 2, (size.y - side) / 2, side, side)


## How many times over the picture's drawn: whole pixels, as big as fits (at least once).
static func times(picture: Vector2i, room: Vector2i) -> int:
	if picture.x <= 0 or picture.y <= 0:
		return 1
	@warning_ignore("integer_division")
	return maxi(mini(room.x / picture.x, room.y / picture.y), 1)


## The wide one's picture covering its room in whole pixels: how many times over (the fewest that
## fill it) and the part of the picture shown (its middle; a wider crop's edges trimmed evenly).
## {"times", "rect"}.
static func cover(picture: Vector2i, room: Vector2i) -> Dictionary:
	if picture.x <= 0 or picture.y <= 0:
		return {"times": 1, "rect": Rect2i()}
	var over := maxi(ceili(maxf(room.x / float(picture.x), room.y / float(picture.y))), 1)
	var shown := Vector2i(mini(ceili(room.x / float(over)), picture.x), mini(ceili(room.y / float(over)), picture.y))
	@warning_ignore("integer_division")
	return {"times": over, "rect": Rect2i((picture.x - shown.x) / 2, (picture.y - shown.y) / 2, shown.x, shown.y)}


# --- The videos: MP4 with sound, made by ffmpeg (python tools/get_ffmpeg.py) ---------------------

const VIDEO_FPS := 24
const END_SECONDS := 1.5  # the end card at the end of every video
const AUDIO_RATE := 48000  # every piece's sound (the same in each, so they're joined without re-encoding)
const STAMP_SOUND := "screen_stamp"  # under a freeze's hold, as its stamp lands
const END_SOUND := "tv_fanfare"  # the ta-da under the end card
## The moment's own sound is what was heard (bar/sound_recorder.gd), slowed and backwards as its
## frames are; remade from the game's sounds out of their moment, it was "just scratches" (the user, 5 Dec).


## Where ffmpeg may be: beside the game (exported), or in the project's ffmpeg/ (the editor's).
static func ffmpeg_places(game_dir: String, project_dir: String) -> Array:
	return [game_dir.path_join("ffmpeg").path_join("ffmpeg.exe"), game_dir.path_join("ffmpeg.exe"), project_dir.path_join("ffmpeg").path_join("ffmpeg.exe")]


## A beat's frames as the video shows them, at VIDEO_FPS: which of its count of frames (taken at
## fps) each video frame is, played at speed (half speed shows each twice as long), backwards if
## reverse.
static func timeline(count: int, fps: int, speed: float, reverse: bool = false) -> Array:
	var out := []
	if count <= 0:
		return out
	var each := 1.0 / (maxf(float(fps), 1.0) * maxf(speed, 0.01))  # (seconds a frame's up)
	var total := ceili(count * each * VIDEO_FPS - 0.0001)
	for j in maxi(total, 1):
		var k := mini(int(j / float(VIDEO_FPS) / each), count - 1)
		out.append(count - 1 - k if reverse else k)
	return out


## How many video frames a hold of seconds is.
static func hold_frames(seconds: float) -> int:
	return maxi(roundi(seconds * VIDEO_FPS), 0)


## ffmpeg's arguments for one beat's piece: its frames (pattern: "b0_%04d.png", at the art's own
## pixels) scaled up over times by whole pixels (the wide one cropped to the frame, the tall one's
## square put at its place on the page), the beat's words on top (overlay: a transparent PNG the
## size of the frame), into out (H.264), seconds long; its sound (heard: a WAV at heard_rate, played
## at speed, backwards if reverse; "" for silence) made to fit.
static func piece_args(pattern: String, overlay: String, over: int, tall: bool, out: String, seconds: float, heard: String = "", heard_rate: int = AUDIO_RATE,
		speed: float = 1.0, reverse: bool = false) -> PackedStringArray:
	var room := TALL if tall else WIDE
	var place := "pad=%d:%d:(ow-iw)/2:%d:color=0x14132a" % [room.x, room.y, PICTURE_TOP] if tall else "crop=%d:%d" % [room.x, room.y]
	var graph := "[0:v]scale=iw*%d:ih*%d:flags=neighbor,%s[p];[p][1:v]overlay=0:0,format=yuv420p[v];%s" % [over, over, place, _sound_graph(heard != "", heard_rate, speed, reverse, seconds)]
	return PackedStringArray(["-y", "-loglevel", "error", "-framerate", str(VIDEO_FPS), "-i", pattern, "-i", overlay] + _sound_input(heard)
		+ ["-filter_complex", graph, "-map", "[v]", "-map", "[a]"] + _encode(out))


## ffmpeg's arguments for a still held for seconds (the end card), as a piece, its sound under it.
static func still_args(picture: String, seconds: float, out: String, heard: String = "", heard_rate: int = AUDIO_RATE) -> PackedStringArray:
	return PackedStringArray(["-y", "-loglevel", "error", "-loop", "1", "-framerate", str(VIDEO_FPS), "-t", "%.3f" % seconds, "-i", picture] + _sound_input(heard)
		+ ["-filter_complex", "[0:v]format=yuv420p[v];" + _sound_graph(heard != "", heard_rate, 1.0, false, seconds).replace("[2:a]", "[1:a]"), "-map", "[v]", "-map", "[a]"] + _encode(out))


static func _sound_input(heard: String) -> Array:
	return ["-i", heard] if heard != "" else ["-f", "lavfi", "-i", "anullsrc=r=%d:cl=stereo" % AUDIO_RATE]


## A piece's sound: slowed (and lower, as slow motion on TV), backwards, then padded or cut to its
## picture's length exactly, so the pieces stay in step when joined.
static func _sound_graph(heard: bool, heard_rate: int, speed: float, reverse: bool, seconds: float) -> String:
	var steps := []
	if heard and absf(speed - 1.0) > 0.001:
		steps.append("asetrate=%d" % roundi(heard_rate * speed))
	steps.append("aresample=%d" % AUDIO_RATE)
	if heard and reverse:
		steps.append("areverse")
	steps.append("aformat=sample_rates=%d:channel_layouts=stereo" % AUDIO_RATE)
	if heard and seconds > 0.05:  # (a breath of fade at each end: no click where the pieces meet)
		steps.append("afade=t=in:d=0.01")
		steps.append("apad=whole_dur=%.3f" % seconds)
		steps.append("atrim=end=%.3f" % seconds)
		steps.append("afade=t=out:st=%.3f:d=0.01" % (seconds - 0.01))
	else:
		steps.append("apad=whole_dur=%.3f" % seconds)
		steps.append("atrim=end=%.3f" % seconds)
	return "[2:a]%s[a]" % ",".join(PackedStringArray(steps))


static func _encode(out: String) -> Array:
	return ["-c:v", "libx264", "-preset", "veryfast", "-crf", "18", "-pix_fmt", "yuv420p", "-r", str(VIDEO_FPS), "-c:a", "aac", "-b:a", "160k", "-ar", str(AUDIO_RATE), "-ac", "2", out]


## The pieces' list for ffmpeg's concat (each made alike, so they're joined without re-encoding).
static func concat_list(pieces: Array) -> String:
	var lines := []
	for piece in pieces:
		lines.append("file '%s'" % str(piece).replace("\\", "/").replace("'", "'\\''"))
	return "\n".join(PackedStringArray(lines)) + "\n"


static func concat_args(list_file: String, out: String) -> PackedStringArray:
	return PackedStringArray(["-y", "-loglevel", "error", "-f", "concat", "-safe", "0", "-i", list_file, "-c", "copy", "-movflags", "+faststart", out])
