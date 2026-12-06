extends RefCounted
## Share ▸ (Stage 5 of the instant replays: docs/mockups/share.html): a moment saved for the player
## to post, branded with the game's mark, in both shapes (rules/share.gd): a replay's (or any
## trope's) still as it aired, from the replay screen's Share ▸ (ui/replay_screen.gd), and a clip's
## from 3am's (ui/clips_row.gd: its film's middle frame). Laid out (ui/share_frame.gd), drawn in a
## SubViewport off screen, saved as PNGs into Downloads\KTBT (an autoplay batch's into logs), and
## a note says where (ui/share_note.gd, opening the folder with them selected). Counted
## (night.stats.shared), logged. With no screen to draw on (headless): nothing saved, said so.

const Night = preload("res://scripts/bar/night.gd")
const Share = preload("res://scripts/rules/share.gd")
const Films = preload("res://scripts/rules/films.gd")
const Names = preload("res://scripts/rules/names.gd")
const NightRules = preload("res://scripts/rules/night_rules.gd")
const Censor = preload("res://scripts/rules/censor.gd")
const SaveStore = preload("res://scripts/save/save_store.gd")
const ShareFrame = preload("res://scripts/ui/share_frame.gd")
const ShareNote = preload("res://scripts/ui/share_note.gd")
const ShareVideo = preload("res://scripts/bar/share_video.gd")
const Replays = preload("res://scripts/rules/replays.gd")
const DebugLog = preload("res://scripts/debug_log.gd")

const CLIP_TITLE := "클립 ▸ CLIP"

var night: Night
var host: Control  # the tent's scene: the drawing and the note go in it
var words: Callable = func() -> Dictionary: return {}  # () -> {"bar_name", "place" (ShowSeasons'), "channel" ("on 달빛TV")}
var autoplay: Callable = func() -> bool: return false  # () -> whether the crew's running a batch (theirs go in logs)
var bar_id: Callable = func() -> String: return ""  # () -> the bar's id (its pictures, and the fallback folder)
var folder_override := ""  # (tests: where they go instead)
## (frame: Control, room: Vector2i) -> Image: draws a frame off screen (tests give their own).
var capture: Callable
## (path): opens the folder with that file selected (tests give their own).
var opener: Callable
var note: Control  # the last note, while it's up
var saved_in := ""  # the last share's own folder (its files are in it)
var video := ShareVideo.new()  # the MP4s' maker (its run: tests give their own)
## () -> ffmpeg.exe's path, or "" (none: stills only, and the note says why).
var ffmpeg: Callable = func() -> String:
	for place in Share.ffmpeg_places(OS.get_executable_path().get_base_dir(), ProjectSettings.globalize_path("res://")):
		if FileAccess.file_exists(place):
			return place
	return ""


func _init() -> void:
	capture = _draw_off_screen
	opener = _open_folder
	# A method, not a lambda: a lambda here holds this part, which holds the video maker that holds
	# the lambda, so none of them was ever freed, nor tonight's Night with its stats and events (the
	# leak, 6 Dec: memory climbing every night of every batch).
	video.capture = _capture_for_video


func _capture_for_video(frame: Control, room: Vector2i) -> Image:
	return await capture.call(frame, room)


func _count(what: String, by: int = 1) -> void:
	night.stats.shared[what] = int(night.stats.shared.get(what, 0)) + by


## Where they go now (rules/share.gd's folder).
func folder() -> String:
	if folder_override != "":
		return folder_override
	return Share.folder(OS.get_system_dir(OS.SYSTEM_DIR_DOWNLOADS), bool(autoplay.call()), ProjectSettings.globalize_path("res://logs"),
		SaveStore.pictures_folder(str(bar_id.call())).path_join("Shared"))


## A replay's Share ▸ (aired: the replay screen's aired()): saved in both shapes. The files' names.
func share_replay(aired: Dictionary) -> Array:
	_count("replay")
	var trope := str(aired.get("trope", "replay"))
	return await _save(aired, str(aired.get("who", "")), trope, _replay_pieces(aired))


## A clip's Share ▸ on 3am's row (clip: the entry's, with its kept "film"): its film's middle frame,
## its line under it, saved in both shapes. The files' names ([] if its film's gone).
func share_clip(clip: Dictionary) -> Array:
	_count("clip")
	var film: Dictionary = clip.get("film", {})
	var path := SaveStore.pictures_folder(str(bar_id.call())).path_join(str(film.get("file", "")))
	var sheet := Image.load_from_file(path) if str(film.get("file", "")) != "" and FileAccess.file_exists(path) else null
	var frames := Films.unstrip(sheet, int(film.get("frames", 0)))
	if frames.is_empty():
		_count("no_film")
		_say([], "the clip's film isn't kept")
		return []
	var who := Names.given_name(str(clip.get("speaker", "")))
	var parts := {"picture": frames[int(frames.size() / 2.0)], "title": CLIP_TITLE, "caption": "",
		"line": "%s «%s»" % [who.to_upper(), Censor.bleeped(str(clip.get("text", "")))], "at": NightRules.clock_text(int(clip.get("at", 0)))}
	var shown: Array = Share.timeline(frames.size(), int(film.get("fps", 12)), 1.0).map(func(k): return frames[k])
	var piece := {"frames": shown, "parts": {"title": CLIP_TITLE, "line": parts["line"], "at": parts["at"]}}
	var sound := SaveStore.pictures_folder(str(bar_id.call())).path_join(str(film.get("sound", "")))
	if str(film.get("sound", "")) != "" and FileAccess.file_exists(sound):  # (what was heard as it was filmed; an older one, kept before, silent)
		piece["heard_file"] = sound
	return await _save(parts, who, "clip", [piece])


## A replay's pieces for its video (aired "beats", as the replay screen played them): each beat's
## frames in the order shown (its speed, backwards for a rewind), at its crop, its look (grey for
## CCTV, a shake for the pupil earthquake); a freeze's hold its own piece, greyed, its stamp on
## (the stamp's sound under it). Each beat's sound what was heard while its frames were (aired
## "sound", the beat's "heard": bar/replays.gd's), slowed and backwards as its frames are.
func _replay_pieces(aired: Dictionary) -> Array:
	var pieces: Array = []
	var fps := int(aired.get("fps", 24))
	var sound: Dictionary = aired.get("sound", {})
	for beat in aired.get("beats", []):
		var source: Array = beat["frames"]
		if source.is_empty():
			continue
		var crop: Rect2i = beat["crop"]
		var look := str(beat.get("look", ""))
		var quake := bool(beat.get("quake", false))
		var cut := {}  # (each source frame cut once)
		var frames: Array = []
		var order := Share.timeline(source.size(), fps, float(beat.get("speed", Replays.SLOW)), bool(beat.get("reverse", false)))
		for j in order.size():
			var k: int = order[j]
			var rect := crop
			if quake:  # (the picture shaking: a pixel or two each way)
				rect.position += Vector2i([-2, 1, 2, -1][j % 4], [1, -1, 0, 2][j % 4])
			var key := "%d,%d,%d" % [k, rect.position.x, rect.position.y]
			if not cut.has(key):
				var image: Image = source[k]
				var piece_image := image.get_region(rect.intersection(Rect2i(Vector2i.ZERO, image.get_size())))
				if piece_image.get_size() != crop.size:
					piece_image.resize(crop.size.x, crop.size.y, Image.INTERPOLATE_NEAREST)
				if look == "cctv":
					piece_image.adjust_bcs(1.0, 1.1, 0.0)
				cut[key] = piece_image
			frames.append(cut[key])
		var parts := {"title": str(aired.get("title", "")), "caption": str(beat.get("caption", "")), "line": str(aired.get("line", "")), "at": str(aired.get("at", ""))}
		if beat.has("box") and aired.get("box") is Image:
			parts["box"] = aired["box"]
			parts["box_name"] = str(aired.get("box_name", ""))
		var piece := {"frames": frames, "parts": parts}
		if not sound.is_empty() and beat.get("heard") is Vector2:
			var rate := int(sound["rate"])
			var heard: Vector2 = beat["heard"]
			piece["audio"] = {"samples": (sound["samples"] as PackedVector2Array).slice(roundi(heard.x * rate), roundi(heard.y * rate)), "rate": rate,
				"speed": float(beat.get("speed", Replays.SLOW)), "reverse": bool(beat.get("reverse", false))}
		pieces.append(piece)
		var hold := Share.hold_frames(float(beat.get("hold", 0.0)))
		if hold > 0:
			var still: Image = (frames[-1] as Image).duplicate()
			still.adjust_bcs(1.0, 1.0, 0.15)  # (the freeze's grey)
			var held := parts.duplicate()
			held["stamp"] = Replays.FREEZE_STAMP if str(beat.get("stamp", "")) != "" else ""
			var still_frames: Array = []
			still_frames.resize(hold)
			still_frames.fill(still)
			pieces.append({"frames": still_frames, "parts": held, "sound": Share.STAMP_SOUND if held["stamp"] != "" else ""})
	return pieces


func _save(parts: Dictionary, who: String, what: String, pieces: Array = []) -> Array:
	var said: Dictionary = words.call()
	var place: Dictionary = said.get("place", {})
	parts = parts.duplicate()
	parts["show"] = Share.show_line(str(said.get("bar_name", "")), place)
	parts["channel"] = str(said.get("channel", ""))
	for piece in pieces:  # (the video's words: the show and the channel too, as the stills')
		piece["parts"] = (piece["parts"] as Dictionary).merged({"show": parts["show"], "channel": parts["channel"]}, true)
	var stem := Share.file_stem(str(said.get("bar_name", "")), place, who, what)
	var root := folder()
	var where := ""
	if DirAccess.make_dir_recursive_absolute(root) == OK or DirAccess.dir_exists_absolute(root):
		where = root.path_join(Share.free_folder(stem, Array(DirAccess.get_directories_at(root))))  # (each share its own folder: its four files together)
	if where == "" or DirAccess.make_dir_recursive_absolute(where) != OK:
		_count("failed")
		DebugLog.say("Share", "couldn't make the folder %s" % (where if where != "" else root))
		_say([], "couldn't make the folder")
		return []
	saved_in = where
	var wide_name := stem + ".png"
	var saved: Array = []
	for tall in [false, true]:
		var frame := ShareFrame.new()
		frame.setup(parts, tall)
		var image: Image = await capture.call(frame, Share.TALL if tall else Share.WIDE)
		if is_instance_valid(frame):
			frame.queue_free()
		if image == null or image.is_empty():
			_count("no_picture")
			DebugLog.say("Share", "no picture drawn for %s (no screen to draw on)" % what)
			continue
		var file: String = Share.tall_name(wide_name) if tall else wide_name
		if image.save_png(where.path_join(file)) != OK:
			_count("failed")
			DebugLog.say("Share", "couldn't save %s" % where.path_join(file))
			continue
		saved.append(file)
	var why := "no screen to draw it on" if saved.is_empty() else ""
	if saved.is_empty():
		DirAccess.remove_absolute(where)  # (its folder, empty)
	if not saved.is_empty() and not pieces.is_empty():  # (the videos, with their sound: a few seconds' work for ffmpeg)
		video.ffmpeg = str(ffmpeg.call())
		if video.ffmpeg == "" and video.run == video._run:
			_count("no_ffmpeg")
			why = "no videos: ffmpeg isn't installed (python tools/get_ffmpeg.py)"
		else:
			_say([], "", where, "Making the videos… (a few seconds)")
			video.work = OS.get_user_data_dir().path_join("share_work").path_join(str(Time.get_ticks_msec()))
			var made: Array = []
			for tall in [false, true]:
				var file: String = (Share.tall_name(wide_name) if tall else wide_name).get_basename() + ".mp4"
				if await video.make(pieces, tall, where.path_join(file)):
					made.append(file)
				else:
					_count("video_failed")
					why = "no %s video: %s" % ["vertical" if tall else "wide", video.why]
					DebugLog.say("Share", "no video for %s: %s" % [what, video.why])
			video.clean()
			_count("videos", made.size())
			saved = made + saved  # (the videos first: Open the folder ▸ selects the first)
	_count("files", saved.size())
	DebugLog.say("Share", "%s of %s saved: %s in %s" % [what, who if who != "" else "the tent", ", ".join(PackedStringArray(saved)) if not saved.is_empty() else "nothing", where])
	_say(saved, why, where)
	return saved


## The note, bottom right over everything: where they went (or why not).
func _say(saved: Array, why: String, where: String = "", busy: String = "") -> void:
	if host == null or not is_instance_valid(host) or not host.is_inside_tree():
		return
	if note != null and is_instance_valid(note):
		note.get_parent().remove_child(note)
		note.queue_free()
	note = ShareNote.new()
	note.setup(saved, Share.folder_words(where, OS.get_system_dir(OS.SYSTEM_DIR_DOWNLOADS)), why, busy)
	if not saved.is_empty():
		var first: String = where.path_join(str(saved[0]))
		note.open_folder.connect(func(): opener.call(first))
	host.add_child(note)
	note.reset_size()
	note.position = Vector2(1920, 1080) - note.get_combined_minimum_size() - Vector2(32, 120)


## Draws a frame in a SubViewport off screen and reads it back: null with no screen (headless).
func _draw_off_screen(frame: Control, room: Vector2i) -> Image:
	if DisplayServer.get_name() == "headless" or host == null or not host.is_inside_tree():
		return null
	var viewport := SubViewport.new()
	viewport.size = room
	viewport.transparent_bg = frame.has_meta("transparent")  # (a video's words, drawn on nothing)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.add_child(frame)
	host.add_child(viewport)
	for _k in 2:  # (one to lay it out, one to draw it)
		await RenderingServer.frame_post_draw
	var image: Image = null
	if is_instance_valid(viewport):
		image = viewport.get_texture().get_image()
		viewport.remove_child(frame)
		host.remove_child(viewport)
		viewport.queue_free()
	return image


## The folder opened with the file selected (Godot's own: Explorer's /select, quoted right).
func _open_folder(path: String) -> void:
	OS.shell_show_in_file_manager(path)
	DebugLog.say("Share", "opened %s" % path.get_base_dir())
