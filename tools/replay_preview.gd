extends SceneTree
## A look at the instant replay's screen (ui/replay_screen.gd) without playing a night: frames cut
## from a strip the recorder saved (logs/recorder/*_async60.png, from -- --recorder-bench), played
## as a big moment's replay, the triple, and each of the camera's tropes (the first bite, a freeze,
## the reaction box, rewind, CCTV, the pupil earthquake, the cookie), the NG reel (ui/ng_screen.gd), after the break
## (ui/break_screen.gd), and a bubble's bleep and the bottles' mosaic, the window saved part-way through each into logs/recorder/
## (preview_<name>.png). Needs a window (it draws):
##   godot --path . --script tools/replay_preview.gd

const Replays = preload("res://scripts/rules/replays.gd")
const ReplayScreen = preload("res://scripts/ui/replay_screen.gd")
const Recorder = preload("res://scripts/bar/recorder.gd")
const NgScreen = preload("res://scripts/ui/ng_screen.gd")
const BreakScreen = preload("res://scripts/ui/break_screen.gd")
const Plants = preload("res://scripts/rules/plants.gd")
const Kitchen = preload("res://scripts/bar/kitchen.gd")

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
