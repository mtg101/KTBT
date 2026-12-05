extends SceneTree
## A look at the instant replay's screen (ui/replay_screen.gd) without playing a night: frames cut
## from a strip the recorder saved (logs/recorder/*_async60.png, from -- --recorder-bench), played
## as a big moment's replay, the triple, and each of the camera's tropes (the first bite, a freeze,
## the reaction box, rewind, CCTV, the pupil earthquake, the cookie), the NG reel (ui/ng_screen.gd), after the break
## (ui/break_screen.gd), a bubble's bleep and the bottles' mosaic, and the films (Stage 4: 3am's
## clips, a post's reel, the teaser; rules/films.gd), the window saved part-way through each into logs/recorder/
## (preview_<name>.png). Needs a window (it draws):
##   godot --path . --script tools/replay_preview.gd

const Replays = preload("res://scripts/rules/replays.gd")
const ReplayScreen = preload("res://scripts/ui/replay_screen.gd")
const Recorder = preload("res://scripts/bar/recorder.gd")
const NgScreen = preload("res://scripts/ui/ng_screen.gd")
const BreakScreen = preload("res://scripts/ui/break_screen.gd")
const Plants = preload("res://scripts/rules/plants.gd")
const Kitchen = preload("res://scripts/bar/kitchen.gd")
const Films = preload("res://scripts/rules/films.gd")
const SaveStore = preload("res://scripts/save/save_store.gd")
const ClipsRow = preload("res://scripts/ui/clips_row.gd")
const SocialPost = preload("res://scripts/ui/social_post.gd")
const Socials = preload("res://scripts/rules/socials.gd")
const NextTimeScreen = preload("res://scripts/ui/next_time_screen.gd")
const SharePart = preload("res://scripts/bar/share.gd")
const SoundRecorder = preload("res://scripts/bar/sound_recorder.gd")
const ReplaysPart = preload("res://scripts/bar/replays.gd")
const Night = preload("res://scripts/bar/night.gd")

const FRAME := Vector2i(624, 127)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var folder := "res://logs/recorder/"
	var strips := Array(DirAccess.get_files_at(folder)).filter(func(f): return str(f).ends_with("_async60.png"))
	if strips.is_empty():
		print("No strip in logs/recorder/: run a night with -- --recorder-bench first.")
		quit(1)
		return
	strips.sort()
	var sheet := Image.load_from_file(ProjectSettings.globalize_path(folder + str(strips[-1])))
	sheet.convert(Image.FORMAT_RGB8)
	var frames := []
	@warning_ignore("integer_division")
	var rows := sheet.get_height() / FRAME.y
	for k in rows * 2:
		@warning_ignore("integer_division")
		frames.append(sheet.get_region(Rect2i((k % 2) * FRAME.x, (k / 2) * FRAME.y, FRAME.x, FRAME.y)))
	while not frames.is_empty() and _blank(frames[-1]):  # (an odd count leaves the sheet's last cell empty)
		frames.pop_back()
	var centre := Vector2(330, 75)
	var other := Vector2(420, 75)
	var sad := {"mood": "sad", "hangul": "눈물주의", "size": 4}
	await _shot(Replays.trope_beats("replay", frames, 60, sad, centre, FRAME), "replay", "Ji-ho", "I bought it two years ago. I still carry it.", 0, "single")
	await _shot(Replays.trope_beats("triple", frames, 60, {"mood": "shock", "hangul": "헐!", "size": 4}, centre, FRAME), "triple", "Ji-ho", "You kept it? All this time?", 2, "triple")
	await _shot(Replays.trope_beats("first_bite", frames, 60, {}, centre, FRAME), "first_bite", "Ji-ho", "", 0, "first_bite", {"line": "JI-HO · the first bite of the tteokbokki"})
	await _shot(Replays.trope_beats("freeze", frames, 60, {}, centre, FRAME), "freeze", "", "", 0, "freeze", {"line": "And that's when Ji-ho and Min-ho both grabbed for the bill…"}, true)
	await _shot(Replays.trope_beats("reaction", frames, 60, sad, centre, FRAME, other), "reaction", "Ji-ho", "I quit today. Just walked out.", 0, "reaction", {"box_name": "the owner"})
	await _shot(Replays.trope_beats("rewind", frames, 60, {}, centre, FRAME), "rewind", "Ji-ho", "I'm a dentist. Well, I was.", 0, "rewind_tape", {}, false, 6)
	await _shot(Replays.trope_beats("rewind", frames, 60, {}, centre, FRAME), "rewind", "Ji-ho", "I'm a dentist. Well, I was.", 1, "rewind_again")
	await _shot(Replays.trope_beats("cctv", frames, 60, {}, centre, FRAME), "cctv", "", "", 0, "cctv", {"line": "", "timestamp": Replays.cctv_time(23 * 60 + 41.1, "2026-12-05")})
	var eyes := Vector2(295, 64)  # (the owner's, in the bench's strip)
	await _shot(Replays.trope_beats("pupil", frames, 60, {}, eyes, FRAME), "pupil", "", "", 1, "pupil", {"line": "THE OWNER · CAUGHT ON CAMERA"}, false, 20)
	await _shot(Replays.trope_beats("cookie", frames, 60, {}, centre, FRAME), "cookie", "", "", 0, "cookie", {"line": ""})
	await _ng()
	await _break(frames[-1], centre)
	await _censored()
	await _films(frames, centre, other)
	await _shared(frames, centre, other)
	quit()


func _break(frame: Image, centre: Vector2) -> void:
	var screen := BreakScreen.new()
	screen.setup(frame, Replays.crop(centre, FRAME), "JI-HO «I got in. I actually—»", Plants.SPONSORS["dalbit_taxi"])
	root.add_child(screen)
	for _k in 30:
		await process_frame
	await _save("break_cut")
	screen.show_ad()
	for _k in 10:
		await process_frame
	await _save("break_ad")
	screen.end(true)


func _censored() -> void:
	var stage := Control.new()
	stage.size = Vector2(1920, 1080)
	stage.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	root.add_child(stage)
	var kitchen := Kitchen.new()
	kitchen.stove_row = HBoxContainer.new()
	for k in 3:
		var bottle := kitchen.dish_shape("soju")
		bottle.position = Vector2(700 + k * 140, 500)
		bottle.scale = Vector2(6, 6)
		stage.add_child(bottle)
	var speaker := Control.new()
	speaker.position = Vector2(900, 480)
	speaker.size = Vector2(40, 100)
	stage.add_child(speaker)
	var bubble := Bubble.new()
	bubble.speaker = speaker
	stage.add_child(bubble)
	bubble.setup("→ the owner", Color.WHITE)
	bubble.show_page("That damn boss of mine, I swear…")
	for _k in 10:
		await process_frame
	await _save("censored")
	stage.queue_free()
	kitchen.stove_row.free()


## The films (Stage 4): two clips' on 3am's row (the best on a loop), a post's reel, and the
## teaser playing one; kept in a preview bar's folder (deleted after), as the game keeps them.
func _films(frames: Array, centre: Vector2, other: Vector2) -> void:
	var real_folder := SaveStore.folder
	SaveStore.folder = "user://preview_films/"
	var kept := []
	for k in 2:
		var film := Films.cut(frames.slice(0, frames.size() - k * 12), 24, [centre, other][k], FRAME)
		SaveStore.save_picture("preview", "film%d.png" % k, Films.strip(film))
		kept.append({"file": "film%d.png" % k, "frames": film.size(), "fps": 12, "who": ["Kim Ji-ho", "Park Mi-sook"][k]})
	var back := ColorRect.new()
	back.color = Color("14132a")
	back.size = Vector2(1920, 1080)
	root.add_child(back)
	var row := ClipsRow.new()
	row.position = Vector2(80, 80)
	root.add_child(row)
	row.show_clips([{"speaker": "Kim Ji-ho", "text": "I bought it two years ago. I still carry it.", "views": 41000, "best": true, "at": 1300, "film": kept[0]},
		{"speaker": "Park Mi-sook", "text": "Then keep carrying it.", "views": 12000, "at": 1310, "film": kept[1]},
		{"speaker": "Lee Do-yun", "text": "Same again.", "views": 3000, "at": 1320}], func(_who): return null, "preview")
	row.visible = true
	var post := SocialPost.new()
	post.setup({"about": "food", "poster": "Kim Ji-ho", "handle": Socials.handle("Kim Ji-ho"), "shot": "food", "at": 1290, "dish": "Tteokbokki",
		"dish_id": "tteokbokki", "picture": "", "face": {}, "text": "late tteokbokki under the tarp. perfect", "tags": ["#야식"], "film": kept[0]}, "preview", 0.03)
	post.position = Vector2(1300, 420)
	root.add_child(post)
	for _k in 20:
		await process_frame
	await _save("films_clips_post")
	for node in [back, row, post]:
		node.queue_free()
	var screen := NextTimeScreen.new()
	root.add_child(screen)
	screen.play([{"speaker": "Kim Ji-ho", "shown": "I bought it two years ago…", "at": 1300, "face": null,
		"film": {"frames": Films.cut(frames, 24, centre, FRAME), "fps": 12}}], "S1 · EP 5", "Haneul Pocha", true, "Will he come back?")
	for _k in 900:
		await process_frame
		if screen.film != null and is_instance_valid(screen.film) and screen.film.shown >= 6:
			break
	await _save("films_teaser")
	screen.queue_free()
	SaveStore.delete_bar("preview")
	SaveStore.folder = real_folder


## Share ▸ (Stage 5): a triple's, a reaction's and a freeze's stills saved as the game saves them
## (drawn off screen, both shapes), into logs/recorder/shared/.
func _shared(frames: Array, centre: Vector2, other: Vector2) -> void:
	var host := Control.new()
	root.add_child(host)
	var part := SharePart.new()
	part.night = Night.new()
	part.host = host
	part.words = func() -> Dictionary: return {"bar_name": "Byeolbit Pocha", "place": {"season": 1, "episode": 5}, "channel": "on 달빛TV"}
	part.folder_override = ProjectSettings.globalize_path("res://logs/recorder/shared")
	DirAccess.make_dir_recursive_absolute(part.folder_override)
	for inner in DirAccess.get_directories_at(part.folder_override):  # (each share's own folder, from last time)
		for file in DirAccess.get_files_at(part.folder_override.path_join(inner)):
			DirAccess.remove_absolute(part.folder_override.path_join(inner).path_join(file))
		DirAccess.remove_absolute(part.folder_override.path_join(inner))
	for file in DirAccess.get_files_at(part.folder_override):
		DirAccess.remove_absolute(part.folder_override.path_join(file))
	# The sound, as the game's would be heard: a tune played through the real capture (bar/sound_recorder.gd),
	# the frames' times laid over the last of it.
	var heard := SoundRecorder.new()
	heard.start()
	var tune := AudioStreamPlayer.new()
	tune.stream = load("res://sounds/canon.wav")
	root.add_child(tune)
	tune.play()
	await create_timer(frames.size() / 60.0 + 0.5).timeout
	tune.stop()
	var stamps := PackedFloat64Array()
	var last_at := Time.get_ticks_usec() / 1000000.0 - 0.3
	for k in frames.size():
		stamps.append(last_at - (frames.size() - 1 - k) / 60.0)
	var sad := {"mood": "sad", "hangul": "눈물주의", "size": 4}
	for shot in [["triple", {"mood": "shock", "hangul": "헐!", "size": 4}, "You kept it? All this time?", 1, {}], ["reaction", sad, "I quit today. Just walked out.", 0, {"box_name": "the owner"}],
			["freeze", {}, "", 0, {"line": "And that's when Ji-ho and Min-ho both grabbed for the bill…"}]]:
		var screen := ReplayScreen.new()
		var beats := Replays.trope_beats(shot[0], frames, 60, shot[1], centre, FRAME, other)
		screen.setup(beats, 60, "Ji-ho", shot[2], "1:12am", shot[0], shot[4])
		ReplaysPart.mark_heard(beats, frames, stamps, 60)
		screen.set_meta("sound", ReplaysPart.sound_of(heard, stamps, 60))
		root.add_child(screen)
		for _k in 400:
			await process_frame
			if not is_instance_valid(screen) or (screen.beat_now() >= int(shot[3]) and screen.played > 20 and (shot[0] != "freeze" or screen.frozen())):
				break
		if is_instance_valid(screen):
			var saved: Array = await part.share_replay(screen.aired())
			print("Shared ", saved, " in ", part.saved_in)
			if is_instance_valid(screen):  # (it may have played out while the videos were made)
				screen.end(true)
	heard.stop()
	for _k in 5:
		await process_frame
	host.queue_free()


func _save(shot: String) -> void:
	await RenderingServer.frame_post_draw
	var path := "res://logs/recorder/preview_%s.png" % shot
	root.get_texture().get_image().save_png(path)
	print("Saved ", ProjectSettings.globalize_path(path))


func _ng() -> void:
	var screen := NgScreen.new()
	screen.setup([{"who": "Ji-ho", "line": "Another bottle of Soju Co, and one for the owner!", "why": "a real brand", "when": "11:40pm"}])
	root.add_child(screen)
	for _k in 40:
		await process_frame
	await RenderingServer.frame_post_draw
	var path := "res://logs/recorder/preview_ng.png"
	root.get_texture().get_image().save_png(path)
	print("Saved ", ProjectSettings.globalize_path(path))
	screen.end(true)


func _blank(image: Image) -> bool:
	for at in [Vector2i(100, 30), Vector2i(312, 63), Vector2i(500, 100)]:
		if image.get_pixelv(at) != Color.BLACK:
			return false
	return true


func _shot(beat_list: Array, trope: String, who: String, said: String, beat: int, name: String, extra: Dictionary = {}, when_frozen: bool = false, settle: int = 30) -> void:
	var screen := ReplayScreen.new()
	screen.setup(beat_list, 60, who, said, "1:12am", trope, extra)
	root.add_child(screen)
	while is_instance_valid(screen) and screen.beat_now() < beat:
		await process_frame
	while when_frozen and is_instance_valid(screen) and not screen.frozen():
		await process_frame
	for _k in settle if not when_frozen else 20:  # (half a second in: the slams settled)
		await process_frame
	await RenderingServer.frame_post_draw
	var path := "res://logs/recorder/preview_%s.png" % name
	root.get_texture().get_image().save_png(path)
	print("Saved ", ProjectSettings.globalize_path(path))
	if is_instance_valid(screen):
		screen.end(true)
