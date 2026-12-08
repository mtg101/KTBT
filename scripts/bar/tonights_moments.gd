extends RefCounted
## Moments (docs/mockups/moments.html; the user, 5 Dec: "we need a way to see recent clips we can
## share if we missed them as they popped up"): the side panel's ▶ Moments tab, every moment
## tonight that can still be shared, not only as it pops up. Tonight's replays and tropes (the
## ones that played by themselves too, the cookie at 3am), newest first, up to KEEP, kept till the
## next night opens (decided: "yes tonight's"); then the clips the show kept, from the last few
## nights' diary pages. Each with Share ▸ (bar/share.gd: the video with its sound and a picture of
## each shape), Saved ✓ once it has been, here or on the replay itself; a click on its picture plays
## it again on the replay screen (the user: "need to be able to open the moment and see it as well"). Open at 3am too, the last
## chance to share. A replay's frames are kept small (each beat's close crop, as PNG bytes) and
## opened again only to share or to play its thumbnail. Counted (night.stats.shared "moments",
## "kept"), logged.

const Night = preload("res://scripts/bar/night.gd")
const Replays = preload("res://scripts/rules/replays.gd")
const ShowSeasons = preload("res://scripts/rules/show_seasons.gd")
const DebugLog = preload("res://scripts/debug_log.gd")
const SaveStore = preload("res://scripts/save/save_store.gd")
const Films = preload("res://scripts/rules/films.gd")
const Names = preload("res://scripts/rules/names.gd")

const KEEP := 12  # tonight's replays kept to share (the newest)
const CLIP_NIGHTS := 3  # the clips from this many nights' diary pages
const MARGIN := 2  # art pixels kept round each beat's crop (the pupil earthquake's shake)

var night: Night
var share_replay: Callable  # (aired): bar/share.gd's share_replay
var share_clip: Callable  # (clip): bar/share.gd's share_clip
## (beats, fps, words, share: Callable) -> bool: plays one again on the replay screen (bar/replays.gd's watch).
var watch: Callable
var diary: Callable = func() -> Array: return []  # () -> the bar's diary entries (oldest first)
var bar_id: Callable = func() -> String: return ""
var view: Control  # ui/moments_view.gd, in the side panel
var replays: Array = []  # tonight's, newest first: {"id", "kept" (packed), "picture", "title", "line", "at", "who", "trope", "seconds", "by_itself"}
var shared: Dictionary = {}  # what's been shared: a replay's id, a clip's film file -> true
var _next_id := 1


## A new night: tonight's go (decided: kept till the next night opens).
func new_night() -> void:
	replays = []
	refresh()


## A replay's id, given as it starts (so Share ▸ on the replay itself marks it too).
func next_id() -> int:
	_next_id += 1
	return _next_id


## A replay that's played (aired: the replay screen's aired(), its "id"), kept to share later;
## by_itself: it wasn't one the PD called from the desk's camera board.
func keep(aired: Dictionary, by_itself: bool) -> void:
	if (aired.get("beats", []) as Array).is_empty():
		return
	var kept := packed(aired)
	replays.push_front({"id": int(aired.get("id", 0)), "kept": kept, "picture": aired.get("picture"), "title": str(aired.get("title", "")),
		"line": str(aired.get("line", "")), "caption": str(aired.get("caption", "")), "at": str(aired.get("at", "")), "who": str(aired.get("who", "")),
		"trope": str(aired.get("trope", "replay")), "seconds": Replays.length(aired.get("beats", []), int(aired.get("fps", 24))), "by_itself": by_itself})
	if replays.size() > KEEP:
		replays.resize(KEEP)
	_count("kept")
	DebugLog.say("Share", "kept to share later: %s of %s at %s (%d tonight)" % [aired.get("trope", "replay"), aired.get("who", ""), aired.get("at", ""), replays.size()])
	refresh()


## Marks one shared (a replay's id, or a clip's film file), wherever it was shared from.
func mark_shared(key: Variant) -> void:
	shared[str(key)] = true
	refresh()


## How many of tonight's haven't been shared (the tab's count).
func unshared() -> int:
	return replays.filter(func(r): return not shared.has(str(r["id"]))).size()


## The kept clips with a film, newest night first: each the clip, its film, and its night's "tag" ("S1 EP 5").
func clips() -> Array:
	var out: Array = []
	var entries: Array = diary.call()
	for k in range(entries.size() - 1, maxi(entries.size() - 1 - CLIP_NIGHTS, -1), -1):
		var entry: Dictionary = entries[k]
		for clip in entry.get("clips", []):
			if str((clip as Dictionary).get("film", {}).get("file", "")) != "":
				out.append((clip as Dictionary).merged({"tag": ShowSeasons.tag(ShowSeasons.of(entry))}))
	return out


## Shares one of tonight's replays (its id) from the tab: opened up again, then saved as from the
## replay itself.
func share_kept(id: int) -> void:
	for r in replays:
		if int(r["id"]) == id and share_replay.is_valid():
			_count("moments")
			mark_shared(id)
			var aired := unpacked(r["kept"])
			aired.merge({"picture": r["picture"], "title": r["title"], "line": r["line"], "caption": r["caption"], "at": r["at"], "who": r["who"], "trope": r["trope"], "id": id}, true)
			share_replay.call(aired)
			return


## Plays one of tonight's again (its id), opened up, on the replay screen; its Share ▸ there as here.
func watch_kept(id: int) -> bool:
	for r in replays:
		if int(r["id"]) == id and watch.is_valid():
			var opened := unpacked(r["kept"])
			var played: bool = watch.call(opened["beats"], int(opened.get("fps", 24)), {"who": r["who"], "at": r["at"], "trope": r["trope"], "line": r["line"],
				"box_name": str(opened.get("box_name", ""))}, func(_aired: Dictionary): share_kept(id))
			if played:
				_count("watched")
			return played
	return false


## Plays a kept clip again on the replay screen (its film, as it went out).
func watch_clip(clip: Dictionary) -> bool:
	var film: Dictionary = clip.get("film", {})
	var path := SaveStore.pictures_folder(str(bar_id.call())).path_join(str(film.get("file", "")))
	if not watch.is_valid() or str(film.get("file", "")) == "" or not FileAccess.file_exists(path):
		return false
	var frames := Films.unstrip(Image.load_from_file(path), int(film.get("frames", 0)))
	if frames.is_empty():
		return false
	var beat := {"frames": frames, "crop": Rect2i(Vector2i.ZERO, (frames[0] as Image).get_size()), "caption": "", "speed": 1.0, "tag": "클립 · CLIP"}
	var played: bool = watch.call([beat], int(film.get("fps", 12)), {"who": Names.given_name(str(clip.get("speaker", ""))), "at": "", "trope": "replay",
		"line": "%s «%s»" % [Names.given_name(str(clip.get("speaker", ""))).to_upper(), str(clip.get("text", ""))]}, func(_aired: Dictionary): share_kept_clip(clip))
	if played:
		_count("watched")
	return played


## Shares a kept clip from the tab.
func share_kept_clip(clip: Dictionary) -> void:
	if share_clip.is_valid():
		_count("moments")
		mark_shared(str(clip.get("film", {}).get("file", "")))
		share_clip.call(clip)


## The tab shown again, as things are now.
func refresh() -> void:
	if view != null and is_instance_valid(view):
		view.show_moments(replays, clips(), shared, str(bar_id.call()))


## A replay's aired, kept small: each beat's frames cut to its crop (and MARGIN round it), as PNG
## bytes, the crop moved to match; the rest of each beat as it was.
static func packed(aired: Dictionary) -> Dictionary:
	var beats: Array = []
	for beat in aired.get("beats", []):
		var kept: Dictionary = (beat as Dictionary).duplicate()
		var frames: Array = beat.get("frames", [])
		var crop: Rect2i = beat.get("crop", Rect2i())
		var pngs: Array = []
		if not frames.is_empty():
			var whole := Rect2i(Vector2i.ZERO, (frames[0] as Image).get_size())
			var cut := crop.grow(MARGIN)
			if beat.get("box") is Dictionary:  # (the reaction box's face is cut from the same frames: keep it too)
				cut = cut.merge(beat["box"]["crop"])
			cut = cut.intersection(whole)
			if cut.size.x <= 0 or cut.size.y <= 0:
				cut = whole
			var done := {}  # (a frame shown twice cut once)
			for image in frames:
				var key := (image as Image).get_instance_id()
				if not done.has(key):
					done[key] = (image as Image).get_region(cut).save_png_to_buffer()
				pngs.append(done[key])
			kept["crop"] = Rect2i(crop.position - cut.position, crop.size)
			if beat.get("box") is Dictionary:
				var box: Dictionary = (beat["box"] as Dictionary).duplicate()
				box["crop"] = Rect2i((box["crop"] as Rect2i).position - cut.position, (box["crop"] as Rect2i).size)
				kept["box"] = box
		kept.erase("frames")
		kept["png"] = pngs
		beats.append(kept)
	var out := {"beats": beats, "fps": int(aired.get("fps", 24)), "sound": aired.get("sound", {})}  # (what was heard: its video's sound)
	if aired.get("box") is Image:
		out["box"] = aired["box"]
		out["box_name"] = str(aired.get("box_name", ""))
	return out


## A packed replay opened again: its beats' frames as Images.
static func unpacked(kept: Dictionary) -> Dictionary:
	var beats: Array = []
	for beat in kept.get("beats", []):
		var opened: Dictionary = (beat as Dictionary).duplicate()
		var images := {}
		var frames: Array = []
		for bytes in beat.get("png", []):
			var key := hash(bytes)
			if not images.has(key):
				var image := Image.new()
				image.load_png_from_buffer(bytes)
				images[key] = image
			frames.append(images[key])
		opened.erase("png")
		opened["frames"] = frames
		beats.append(opened)
	var out := kept.duplicate()
	out["beats"] = beats
	return out


func _count(what: String) -> void:
	if night != null and night.stats != null:
		night.stats.shared[what] = int(night.stats.shared.get(what, 0)) + 1
