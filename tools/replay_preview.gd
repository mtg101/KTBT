extends SceneTree
## A look at the instant replay's screen (ui/replay_screen.gd) without playing a night: frames cut
## from a strip the recorder saved (logs/recorder/*_async60.png, from -- --recorder-bench), played
## as a big moment's replay and as the triple, and the window saved part-way through each into
## logs/recorder/ (preview_single.png, preview_triple.png). Needs a window (it draws):
##   godot --path . --script tools/replay_preview.gd

const Replays = preload("res://scripts/rules/replays.gd")
const ReplayScreen = preload("res://scripts/ui/replay_screen.gd")
const Recorder = preload("res://scripts/bar/recorder.gd")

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
	var centre := Vector2(330, 75)
	await _shot(Replays.beats(frames, 60, {"mood": "sad", "hangul": "눈물주의", "size": 4}, centre, FRAME, false), "Ji-ho", "I bought it two years ago. I still carry it.", 0, "single")
	await _shot(Replays.beats(frames, 60, {"mood": "shock", "hangul": "헐!", "size": 4}, centre, FRAME, true), "Ji-ho", "You kept it? All this time?", 2, "triple")
	quit()


func _shot(beat_list: Array, who: String, said: String, beat: int, name: String) -> void:
	var screen := ReplayScreen.new()
	screen.setup(beat_list, 60, who, said, "1:12am")
	root.add_child(screen)
	while is_instance_valid(screen) and screen.beat_now() < beat:
		await process_frame
	for _k in 30:  # (half a second in: the slams settled)
		await process_frame
	await RenderingServer.frame_post_draw
	var path := "res://logs/recorder/preview_%s.png" % name
	root.get_texture().get_image().save_png(path)
	print("Saved ", ProjectSettings.globalize_path(path))
	if is_instance_valid(screen):
		screen.end(true)
