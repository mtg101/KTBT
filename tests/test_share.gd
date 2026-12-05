extends GdUnitTestSuite
## Tests for Share ▸ (Stage 5 of the instant replays: docs/mockups/share.html): the rules
## (scripts/rules/share.gd: the folder, the files' names, the sizes), the still's layout in both
## shapes (scripts/ui/share_frame.gd), saving it (scripts/bar/share.gd, drawn by a stand-in: the
## tests have no screen), the note (scripts/ui/share_note.gd), and the buttons on the replay screen
## (ui/replay_screen.gd) and 3am's clips (ui/clips_row.gd).

const Share = preload("res://scripts/rules/share.gd")
const SharePart = preload("res://scripts/bar/share.gd")
const ShareFrame = preload("res://scripts/ui/share_frame.gd")
const ShareNote = preload("res://scripts/ui/share_note.gd")
const Replays = preload("res://scripts/rules/replays.gd")
const ReplayScreen = preload("res://scripts/ui/replay_screen.gd")
const Films = preload("res://scripts/rules/films.gd")
const Night = preload("res://scripts/bar/night.gd")
const NightEvents = preload("res://scripts/bar/night_events.gd")
const SaveStore = preload("res://scripts/save/save_store.gd")
const ClipsRow = preload("res://scripts/ui/clips_row.gd")
const ReplaysPart = preload("res://scripts/bar/replays.gd")
const SoundRecorder = preload("res://scripts/bar/sound_recorder.gd")

const TEST_FOLDER := "user://test_saves_share/"
const PLACE := {"season": 1, "episode": 5, "of": 8, "finale": false}

var _real_folder := ""
var _out := ""
var _opened: Array = []


func before_test() -> void:
	_real_folder = SaveStore.folder
	SaveStore.folder = TEST_FOLDER
	SaveStore.delete_bar("bar1")
	_out = ProjectSettings.globalize_path("user://test_shared")
	_empty(_out)
	_opened = []


func after_test() -> void:
	SaveStore.delete_bar("bar1")
	SaveStore.folder = _real_folder
	_empty(_out)


func _empty(path: String) -> void:
	for inner in DirAccess.get_directories_at(path):  # (each share's own folder)
		_empty(path.path_join(inner))
		DirAccess.remove_absolute(path.path_join(inner))
	for file in DirAccess.get_files_at(path):
		DirAccess.remove_absolute(path.path_join(file))


func _frame(size := Vector2i(160, 90), colour := Color("e8833a")) -> Image:
	var image := Image.create(size.x, size.y, false, Image.FORMAT_RGB8)
	image.fill(colour)
	return image


func _aired() -> Dictionary:
	return {"picture": _frame(), "material": null, "title": Replays.TITLE, "caption": "뭐야???", "line": "JI-HO «You kept it?»", "at": "1:12am",
		"who": "Ji-ho", "trope": "triple", "stamp": "", "box": null, "box_name": ""}


func _part() -> SharePart:
	var night := Night.new()
	night.events = NightEvents.new()
	var host := Control.new()
	add_child(host)
	auto_free(host)
	var part := SharePart.new()
	part.night = night
	part.host = host
	part.words = func() -> Dictionary: return {"bar_name": "Byeolbit Pocha", "place": PLACE, "channel": "on 달빛TV"}
	part.bar_id = func() -> String: return "bar1"
	part.folder_override = _out
	part.capture = func(_frame_node: Control, room: Vector2i) -> Image: return Image.create(room.x, room.y, false, Image.FORMAT_RGB8)
	part.opener = func(path: String): _opened.append(path)
	part.ffmpeg = func() -> String: return ""  # (no videos unless a test gives its own: never the real ffmpeg)
	return part


# --- The rules -----------------------------------------------------------------------------------

func test_where_they_go() -> void:
	assert_str(Share.folder("C:/Users/x/Downloads", false, "res://logs", "C:/saves/bar1_pictures/Shared")).is_equal("C:/Users/x/Downloads/KTBT")
	assert_str(Share.folder("C:/Users/x/Downloads", true, "C:/game/logs", "x")).is_equal("C:/game/logs/shared")  # (a batch's: not Downloads)
	assert_str(Share.folder("", false, "x", "C:/saves/bar1_pictures/Shared")).is_equal("C:/saves/bar1_pictures/Shared")
	assert_str(Share.folder_words("C:/Users/x/Downloads/KTBT", "C:/Users/x/Downloads")).is_equal("Downloads\\KTBT")
	assert_str(Share.folder_words("C:/Users/x/Downloads/KTBT/Pocha S1E5 - Ji-ho, a clip", "C:/Users/x/Downloads")).is_equal("Downloads\\KTBT\\Pocha S1E5 - Ji-ho, a clip")  # (a share's own)
	assert_str(Share.folder_words("C:/game/logs/shared", "C:/Users/x/Downloads")).is_equal("C:\\game\\logs\\shared")


func test_named_for_what_they_are() -> void:
	assert_str(Share.file_stem("Byeolbit Pocha", PLACE, "Ji-ho", "triple")).is_equal("Byeolbit Pocha S1E5 - Ji-ho, the triple replay")
	assert_str(Share.file_stem("Byeolbit Pocha", PLACE, "", "cookie")).is_equal("Byeolbit Pocha S1E5 - the cookie")
	assert_str(Share.file_stem("A/B: \"Pocha\"?", PLACE, "Ji-ho", "clip")).is_equal("AB Pocha S1E5 - Ji-ho, a clip")  # (nothing Windows refuses)
	assert_str(Share.free_name("x", "png", ["x.png", "x 2.png"])).is_equal("x 3.png")
	assert_str(Share.free_name("x", "png", [])).is_equal("x.png")
	assert_str(Share.free_folder("x", ["x", "x 2"])).is_equal("x 3")  # (each share's own folder)
	assert_str(Share.free_folder("x", [])).is_equal("x")
	assert_str(Share.tall_name("x 2.png")).is_equal("x 2 (vertical).png")
	assert_str(Share.show_line("Byeolbit Pocha", PLACE)).is_equal("BYEOLBIT POCHA · S1 EP 5")


func test_whole_pixels_in_both_shapes() -> void:
	assert_int(Share.times(Vector2i(160, 90), Share.WIDE)).is_equal(12)  # (1920 x 1080 exactly)
	assert_int(Share.times(Vector2i(32, 18), Share.WIDE)).is_equal(60)
	assert_object(Share.square(Vector2i(160, 90))).is_equal(Rect2i(35, 0, 90, 90))
	assert_int(Share.times(Vector2i(90, 90), Vector2i(1080, 1080))).is_equal(12)
	assert_dict(Share.cover(Vector2i(160, 90), Share.WIDE)).is_equal({"times": 12, "rect": Rect2i(0, 0, 160, 90)})
	assert_dict(Share.cover(Vector2i(224, 126), Share.WIDE)).is_equal({"times": 9, "rect": Rect2i(5, 3, 214, 120)})  # (a triple's first: its edges trimmed)


# --- The still -----------------------------------------------------------------------------------

func test_wide_as_it_aired_branded() -> void:
	var frame: ShareFrame = auto_free(ShareFrame.new())
	var parts := _aired()
	parts.merge({"show": "BYEOLBIT POCHA · S1 EP 5", "channel": "on 달빛TV", "stamp": Replays.FREEZE_STAMP}, true)
	frame.setup(parts, false)
	assert_object(frame.size).is_equal(Vector2(Share.WIDE))
	var wider: ShareFrame = auto_free(ShareFrame.new())
	wider.setup({"picture": _frame(Vector2i(224, 126))}, false)
	assert_float(wider.picture.size.x).is_greater_equal(1920.0)
	assert_float(wider.picture.size.y).is_greater_equal(1080.0)  # (covering it)
	assert_object(frame.picture.size).is_equal(Vector2(1920, 1080))
	assert_int(frame.picture.texture_filter).is_equal(CanvasItem.TEXTURE_FILTER_NEAREST)
	assert_str((frame.find_child("ShareMark", true, false) as Label).text).is_equal("KTBT")
	assert_str((frame.find_child("ShareChannel", true, false) as Label).text).is_equal("on 달빛TV")
	assert_object(frame.find_child("ShareShow", true, false)).is_not_null()
	assert_object(frame.find_child("ShareTitle", true, false)).is_not_null()
	assert_str((frame.find_child("ShareCaption", true, false) as Label).text).is_equal("뭐야???")
	assert_str((frame.find_child("ShareLine", true, false) as Label).text).is_equal("JI-HO «You kept it?»")
	assert_str((frame.find_child("ShareName", true, false) as Label).text).is_equal(Share.SMALL_NAME)
	assert_object(frame.find_child("ShareStamp", true, false)).is_not_null()
	var bug := frame.find_child("ShareBug", true, false) as Control
	assert_float(bug.position.x).is_less(100.0)  # (top left)
	assert_float(bug.position.y).is_less(100.0)


func test_tall_close_on_them_words_under() -> void:
	var frame: ShareFrame = auto_free(ShareFrame.new())
	var parts := _aired()
	parts.merge({"show": "BYEOLBIT POCHA · S1 EP 5", "channel": "on 달빛TV", "stamp": Replays.FREEZE_STAMP, "box": _frame(Vector2i(48, 27))}, true)
	frame.setup(parts, true)
	assert_object(frame.size).is_equal(Vector2(Share.TALL))
	assert_object(frame.picture.size).is_equal(Vector2(540, 540))  # (the middle 90 x 90, 6 times over: 1080 tall, 608 wide)
	assert_float(frame.picture.position.x).is_equal(34.0)  # (in the middle)
	assert_object(frame.size).is_equal(Vector2(608, 1080))
	var caption := frame.find_child("ShareCaption", true, false) as Label
	assert_float(caption.position.y).is_greater(frame.picture.position.y + frame.picture.size.y - 1.0)  # (under the picture)
	assert_float((frame.find_child("ShareTitle", true, false) as Control).position.y).is_less(frame.picture.position.y)  # (above it)
	assert_object(frame.find_child("ShareStamp", true, false)).is_null()  # (wide only)
	assert_object(frame.find_child("ShareBox", true, false)).is_null()


# --- Saving --------------------------------------------------------------------------------------

func test_a_replay_saved_in_both_shapes_and_said_where() -> void:
	var part := _part()
	var saved: Array = await part.share_replay(_aired())
	assert_array(saved).is_equal(["Byeolbit Pocha S1E5 - Ji-ho, the triple replay.png", "Byeolbit Pocha S1E5 - Ji-ho, the triple replay (vertical).png"])
	var own := _out.path_join("Byeolbit Pocha S1E5 - Ji-ho, the triple replay")  # (its own folder, named as its files)
	assert_str(part.saved_in).is_equal(own)
	for file in saved:
		assert_bool(FileAccess.file_exists(own.path_join(file))).is_true()
	assert_object(Image.load_from_file(own.path_join(saved[1])).get_size()).is_equal(Share.TALL)
	var note := part.note as ShareNote
	assert_str(note.said).is_equal("✓ Saved to " + own.replace("/", "\\"))
	note.open_folder.emit()
	assert_array(_opened).is_equal([own.path_join(saved[0])])
	assert_int(int(part.night.stats.shared["replay"])).is_equal(1)
	assert_int(int(part.night.stats.shared["files"])).is_equal(2)
	var again: Array = await part.share_replay(_aired())
	assert_str(str(again[0])).is_equal("Byeolbit Pocha S1E5 - Ji-ho, the triple replay.png")
	assert_str(part.saved_in).is_equal(own + " 2")  # (never over one already there: a folder of its own)
	assert_bool(FileAccess.file_exists(own.path_join(saved[0]))).is_true()
	assert_str(part.night.stats.shared_text()).is_equal("Shared: 2 (2 replay, 0 clip), 4 files saved")


func test_no_screen_to_draw_on_nothing_saved_said_why() -> void:
	var part := _part()
	part.capture = func(_frame_node: Control, _room: Vector2i) -> Image: return null
	var saved: Array = await part.share_replay(_aired())
	assert_array(saved).is_empty()
	assert_array(Array(DirAccess.get_files_at(_out))).is_empty()
	assert_array(Array(DirAccess.get_directories_at(_out))).is_empty()  # (its folder not left behind, empty)
	assert_str((part.note as ShareNote).said).starts_with("Not saved")
	assert_int(int(part.night.stats.shared["no_picture"])).is_equal(2)
	assert_str(part.night.stats.shared_text()).contains("2 not drawn (no screen)")


func test_a_clip_saved_from_its_film() -> void:
	var part := _part()
	var frames := []
	for k in 12:
		frames.append(_frame(Films.CROP, Color(k / 12.0, 0.2, 0.4)))
	SaveStore.save_picture("bar1", "night3_film0.png", Films.strip(frames))
	var drawn: Array = []
	part.capture = func(frame_node: Control, room: Vector2i) -> Image:
		drawn.append(frame_node)
		return Image.create(room.x, room.y, false, Image.FORMAT_RGB8)
	var clip := {"speaker": "Kim Ji-ho", "text": "I quit today.", "at": 1300, "film": {"file": "night3_film0.png", "frames": 12, "fps": 12, "who": "Kim Ji-ho"}}
	var saved: Array = await part.share_clip(clip)
	assert_str(str(saved[0])).is_equal("Byeolbit Pocha S1E5 - Ji-ho, a clip.png")
	var line := (drawn[0] as Control).find_child("ShareLine", true, false) as Label
	assert_str(line.text).is_equal("JI-HO «I quit today.»")
	assert_str(((drawn[0] as Control).find_child("ShareTitle", true, false) as PanelContainer).get_child(0).text).is_equal(SharePart.CLIP_TITLE)
	var gone: Array = await part.share_clip({"speaker": "Kim Ji-ho", "text": "Hm.", "film": {"file": "gone.png", "frames": 3}})
	assert_array(gone).is_empty()
	assert_int(int(part.night.stats.shared["no_film"])).is_equal(1)


# --- The buttons ---------------------------------------------------------------------------------

func test_share_on_the_replay_hands_over_what_s_showing_and_it_plays_on() -> void:
	var frames := []
	for k in 30:
		frames.append(_frame(Vector2i(624, 127), Color(k / 30.0, 0.2, 0.4)))
	var beats := Replays.trope_beats("triple", frames, 24, {"mood": "shock", "hangul": "헐!", "size": 4}, Vector2(300, 60), Vector2i(624, 127))
	var got: Array = []
	var screen: ReplayScreen = auto_free(ReplayScreen.new())
	screen.share = func(parts: Dictionary): got.append(parts)
	screen.setup(beats, 24, "Ji-ho", "You kept it?", "1:12am", "triple")
	add_child(screen)
	var button := screen.find_child("ReplayShare", true, false) as Button
	assert_float(button.position.x).is_less(screen.skip.position.x)  # (beside Skip ▸)
	button.pressed.emit()
	assert_int(got.size()).is_equal(1)
	var aired: Dictionary = got[0]
	assert_object((aired["picture"] as Image).get_size()).is_equal((beats[0]["crop"] as Rect2i).size)
	assert_str(str(aired["title"])).is_equal(Replays.TITLE)
	assert_str(str(aired["caption"])).is_equal(screen.caption.text).is_not_empty()
	assert_str(str(aired["line"])).is_equal("JI-HO «You kept it?»")
	assert_str(str(aired["who"])).is_equal("Ji-ho")
	assert_bool(button.disabled).is_true()  # (once)
	assert_bool(is_instance_valid(screen) and not screen.is_queued_for_deletion()).is_true()  # (the replay plays on)
	var plain: ReplayScreen = auto_free(ReplayScreen.new())
	plain.setup(beats, 24, "Ji-ho", "You kept it?", "1:12am", "triple")
	assert_object(plain.find_child("ReplayShare", true, false)).is_null()  # (none unless wired)


func test_share_on_a_clip_with_its_film() -> void:
	var frames := []
	for k in 12:
		frames.append(_frame(Films.CROP))
	SaveStore.save_picture("bar1", "night3_film0.png", Films.strip(frames))
	var row: ClipsRow = auto_free(ClipsRow.new())
	var got: Array = []
	row.share = func(clip: Dictionary): got.append(clip)
	add_child(row)
	row.show_clips([{"speaker": "Kim Ji-ho", "text": "I quit today.", "views": 900, "best": true, "film": {"file": "night3_film0.png", "frames": 12, "fps": 12}},
		{"speaker": "Lee Do-yun", "text": "Hm.", "views": 100}], func(_who): return null, "bar1")
	var buttons := row.find_children("ClipShare", "Button", true, false)
	assert_int(buttons.size()).is_equal(1)  # (Do-yun's has no film: nothing to share)
	(buttons[0] as Button).pressed.emit()
	assert_str(str(got[0]["speaker"])).is_equal("Kim Ji-ho")
	assert_bool((buttons[0] as Button).disabled).is_true()


# --- The videos ----------------------------------------------------------------------------------

func test_a_beat_s_frames_timed_as_it_played() -> void:
	assert_array(Share.timeline(4, 24, 0.5)).is_equal([0, 0, 1, 1, 2, 2, 3, 3])  # (half speed: each twice as long)
	assert_array(Share.timeline(3, 24, 1.0, true)).is_equal([2, 1, 0])  # (a rewind's, backwards)
	assert_array(Share.timeline(4, 12, 1.0)).is_equal([0, 0, 1, 1, 2, 2, 3, 3])  # (a film's 12 a second)
	assert_int(Share.hold_frames(1.5)).is_equal(36)


func test_ffmpeg_told_whole_pixels_words_on_top_and_the_sound() -> void:
	var wide := " ".join(Share.piece_args("w0_%04d.png", "w0_words.png", 12, false, "w0.mp4", 2.5))
	assert_str(wide).contains("scale=iw*12:ih*12:flags=neighbor,crop=1920:1080").contains("[p][1:v]overlay=0:0").contains("libx264").ends_with("w0.mp4")
	assert_str(wide).contains("anullsrc").contains("apad=whole_dur=2.500,atrim=end=2.500")  # (no sound: silence, as long as its picture)
	var tall := " ".join(Share.piece_args("t0_%04d.png", "t0_words.png", 12, true, "t0.mp4", 2.5))
	assert_str(tall).contains("pad=608:1080:(ow-iw)/2:%d" % Share.PICTURE_TOP)
	var heard := " ".join(Share.piece_args("w1_%04d.png", "w1_words.png", 12, false, "w1.mp4", 4.0, "w1_heard.wav", 48000, 0.5, true))
	assert_str(heard).contains("-i w1_heard.wav").contains("asetrate=24000,aresample=48000,areverse").contains("atrim=end=4.000").contains("afade=t=out:st=3.990")  # (slowed, lower, backwards; no click where it meets the next)
	assert_str(heard).contains("-c:a aac").contains("-ar 48000 -ac 2")
	var end := " ".join(Share.still_args("end.png", 1.5, "end.mp4", "ta-da.wav", 22050))
	assert_str(end).contains("-i ta-da.wav").contains("[1:a]aresample=48000").not_contains("asetrate")
	assert_str(Share.concat_list(["C:\\a\\it's.mp4"])).is_equal("file 'C:/a/it'\\''s.mp4'\n")


func _made(part: SharePart) -> Array:
	var ran: Array = []
	part.ffmpeg = func() -> String: return "ffmpeg.exe"
	part.video.run = func(args: PackedStringArray) -> bool:
		ran.append(args)
		var out := FileAccess.open(args[-1], FileAccess.WRITE)  # (the stand-in's "video")
		out.store_string("video")
		out.close()
		return true
	return ran


func test_a_replay_s_videos_with_its_sound_and_a_picture_beside_each() -> void:
	var part := _part()
	var ran := _made(part)
	var frames := []
	for k in 30:
		frames.append(_frame(Vector2i(624, 127), Color(k / 30.0, 0.2, 0.4)))
	var aired := _aired()
	var beats := Replays.trope_beats("freeze", frames, 24, {}, Vector2(300, 60), Vector2i(624, 127))
	var stamps := PackedFloat64Array()
	for k in frames.size():
		stamps.append(100.0 + k / 24.0)
	ReplaysPart.mark_heard(beats, frames, stamps, 24)
	var heard := PackedVector2Array()
	heard.resize(48000 * 2)
	heard.fill(Vector2(0.25, -0.25))
	aired.merge({"trope": "freeze", "fps": 24, "beats": beats, "sound": {"samples": heard, "rate": 48000}}, true)
	var saved: Array = await part.share_replay(aired)
	assert_array(saved).is_equal(["Byeolbit Pocha S1E5 - Ji-ho, the freeze.mp4", "Byeolbit Pocha S1E5 - Ji-ho, the freeze (vertical).mp4",
		"Byeolbit Pocha S1E5 - Ji-ho, the freeze.png", "Byeolbit Pocha S1E5 - Ji-ho, the freeze (vertical).png"])  # (the videos first, a picture beside each)
	var said := "\n".join(ran.map(func(args): return " ".join(args)))
	assert_str(said).contains("sound_%s.wav" % Share.END_SOUND)  # (the ta-da under the end card)
	assert_str(said).contains("sound_%s.wav" % Share.STAMP_SOUND)  # (under the freeze's hold)
	assert_str(said).contains("w0_heard.wav").contains("asetrate")  # (what was heard, slowed as its frames)
	assert_str(said).contains("-f concat")
	for file in saved:
		assert_bool(FileAccess.file_exists(part.saved_in.path_join(file))).is_true()  # (all four in its own folder)
	assert_int(int(part.night.stats.shared["videos"])).is_equal(2)
	assert_bool(DirAccess.dir_exists_absolute(part.video.work)).is_false()  # (its pieces let go)


func test_a_clip_s_videos_with_what_was_heard_as_it_was_filmed() -> void:
	var part := _part()
	var ran := _made(part)
	var frames := []
	for k in 12:
		frames.append(_frame(Films.CROP, Color(k / 12.0, 0.2, 0.4)))
	SaveStore.save_picture("bar1", "night3_film0.png", Films.strip(frames))
	var pcm := PackedByteArray()
	pcm.resize(22050 * 4)
	SaveStore.save_sound("bar1", "night3_film0.wav", SoundRecorder.as_wav(pcm, 22050))
	var clip := {"speaker": "Kim Ji-ho", "text": "I quit today.", "at": 1300, "film": {"file": "night3_film0.png", "frames": 12, "fps": 12, "who": "Kim Ji-ho", "sound": "night3_film0.wav"}}
	var saved: Array = await part.share_clip(clip)
	assert_str(str(saved[0])).is_equal("Byeolbit Pocha S1E5 - Ji-ho, a clip.mp4")
	var said := "\n".join(ran.map(func(args): return " ".join(args)))
	assert_str(said).contains("night3_film0.wav")  # (its own sound under it)
	assert_str(said).contains("sound_%s.wav" % Share.END_SOUND)
	assert_int(part.video._wav_rate(SaveStore.pictures_folder("bar1").path_join("night3_film0.wav"))).is_equal(22050)
	assert_int(part.video._wav_rate("user://nothing_here.wav")).is_equal(Share.AUDIO_RATE)


func test_no_ffmpeg_stills_alone_and_said_why() -> void:
	var part := _part()
	part.ffmpeg = func() -> String: return ""
	var aired := _aired()
	aired.merge({"fps": 24, "beats": [{"frames": [_frame(Vector2i(624, 127))], "crop": Rect2i(0, 0, 160, 90), "caption": ""}]}, true)
	var saved: Array = await part.share_replay(aired)
	assert_int(saved.size()).is_equal(2)
	assert_str(str(saved[0])).ends_with(".png")
	assert_object(part.note.find_child("ShareMissing", true, false)).is_not_null()
	assert_int(int(part.night.stats.shared["no_ffmpeg"])).is_equal(1)


func test_a_clip_card_with_its_film_no_taller_than_before() -> void:
	var frames := []
	for k in 12:
		frames.append(_frame(Films.CROP))
	SaveStore.save_picture("bar1", "night3_film0.png", Films.strip(frames))
	var row: ClipsRow = auto_free(ClipsRow.new())
	row.share = func(_clip: Dictionary): pass
	add_child(row)
	row.show_clips([{"speaker": "Kang Soo-young", "text": "What's going on, Ajumma, it's dark!", "views": 160, "best": true, "film": {"file": "night3_film0.png", "frames": 12, "fps": 12}}],
		func(_who): return null, "bar1")
	await get_tree().process_frame
	var card := row.find_child("Clip", true, false) as Control
	assert_float(card.get_combined_minimum_size().y).is_less_equal(ClipsRow.CARD.y + 16.0)  # (3am's page fits the window: 7 Dec)
