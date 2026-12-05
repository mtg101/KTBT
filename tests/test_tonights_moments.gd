extends GdUnitTestSuite
## Tests for the side panel's ▶ Moments (docs/mockups/moments.html): tonight's replays kept to
## share later, small (scripts/bar/tonights_moments.gd), the clips from the last nights' diary
## pages, the list (scripts/ui/moments_view.gd), its tab (scripts/bar/stats_panel.gd), and a
## replay kept once it's played (scripts/bar/replays.gd).

const MomentsPart = preload("res://scripts/bar/tonights_moments.gd")
const MomentsView = preload("res://scripts/ui/moments_view.gd")
const StatsPanel = preload("res://scripts/bar/stats_panel.gd")
const ReplaysPart = preload("res://scripts/bar/replays.gd")
const Replays = preload("res://scripts/rules/replays.gd")
const ReplayScreen = preload("res://scripts/ui/replay_screen.gd")
const Night = preload("res://scripts/bar/night.gd")

const ART := Vector2i(624, 127)


func _frames(count: int) -> Array:
	var out: Array = []
	for k in count:
		var image := Image.create(ART.x, ART.y, false, Image.FORMAT_RGB8)
		image.fill(Color(k / float(count), 0.3, 0.5))
		image.set_pixel(300, 60, Color.WHITE)  # (a mark inside the crop, to find again)
		out.append(image)
	return out


## A replay screen's aired(), as tonight's would be.
func _aired(id: int, trope: String = "replay") -> Dictionary:
	var beats := Replays.trope_beats(trope, _frames(24), 24, {}, Vector2(300, 60), ART)
	return {"picture": Image.create(160, 90, false, Image.FORMAT_RGB8), "material": null, "title": str(Replays.TROPES[trope]["title"]), "caption": "뭐야?",
		"line": "JI-HO «You kept it?»", "at": "1:12am", "who": "Ji-ho", "trope": trope, "stamp": "", "box": null, "box_name": "", "beats": beats, "fps": 24, "id": id}


func _part() -> MomentsPart:
	var part := MomentsPart.new()
	part.night = Night.new()
	return part


func test_a_replay_kept_small_and_opened_again_as_it_was() -> void:
	var aired := _aired(1)
	var beat: Dictionary = aired["beats"][0]
	var kept := MomentsPart.packed(aired)
	var packed_beat: Dictionary = kept["beats"][0]
	assert_bool(packed_beat.has("frames")).is_false()  # (only the PNGs kept)
	assert_int((packed_beat["png"] as Array).size()).is_equal((beat["frames"] as Array).size())
	var opened := MomentsPart.unpacked(kept)
	var frame: Image = opened["beats"][0]["frames"][0]
	var crop: Rect2i = opened["beats"][0]["crop"]
	assert_object(frame.get_size()).is_equal((beat["crop"] as Rect2i).grow(MomentsPart.MARGIN).size)  # (its crop, a margin round it)
	assert_object(crop.size).is_equal((beat["crop"] as Rect2i).size)
	var mark := Vector2i(300, 60) - (beat["crop"] as Rect2i).position + crop.position  # (the same pixel, found again)
	assert_object(frame.get_pixelv(mark)).is_equal(Color.WHITE)


func test_tonights_kept_newest_first_up_to_twelve_and_gone_next_night() -> void:
	var part := _part()
	for id in range(1, 15):
		part.keep(_aired(id), id % 2 == 0)
	assert_int(part.replays.size()).is_equal(MomentsPart.KEEP)
	assert_int(int(part.replays[0]["id"])).is_equal(14)  # (newest first)
	assert_bool(bool(part.replays[0]["by_itself"])).is_true()
	assert_int(part.unshared()).is_equal(12)
	part.mark_shared(14)  # (from the replay itself, say)
	assert_int(part.unshared()).is_equal(11)
	assert_int(int(part.night.stats.shared["kept"])).is_equal(14)
	part.new_night()
	assert_array(part.replays).is_empty()


func test_shared_from_the_tab_as_from_the_replay() -> void:
	var part := _part()
	var given: Array = []
	part.share_replay = func(aired: Dictionary): given.append(aired)
	part.keep(_aired(7, "freeze"), true)
	part.share_kept(7)
	assert_int(given.size()).is_equal(1)
	assert_str(str(given[0]["trope"])).is_equal("freeze")
	assert_int(int(given[0]["id"])).is_equal(7)
	assert_object(given[0]["beats"][0]["frames"][0]).is_instanceof(Image)  # (opened again, for its video)
	assert_int(part.unshared()).is_equal(0)
	assert_int(int(part.night.stats.shared["moments"])).is_equal(1)


func test_the_clips_from_the_last_nights_with_a_film() -> void:
	var part := _part()
	var entry := func(episode: int, file: String) -> Dictionary:
		return {"season": 1, "season_episode": episode, "clips": [{"speaker": "Kim Ji-ho", "text": "Hm.", "film": {"file": file, "frames": 12}}, {"speaker": "Kim Ji-ho", "text": "No film."}]}
	part.diary = func() -> Array: return [entry.call(1, "a.png"), entry.call(2, "b.png"), entry.call(3, "c.png"), entry.call(4, "d.png")]
	var clips := part.clips()
	assert_array(clips.map(func(c): return c["film"]["file"])).is_equal(["d.png", "c.png", "b.png"])  # (the last three nights, newest first; none without a film)
	assert_str(str(clips[0]["tag"])).is_not_empty()


func test_the_list_its_rows_and_share() -> void:
	var part := _part()
	var view := MomentsView.new()
	add_child(view)
	auto_free(view)
	part.view = view
	part.refresh()
	assert_object(view.find_child("MomentsNone", true, false)).is_not_null()  # (nothing yet, said)
	part.keep(_aired(3), true)
	part.keep(_aired(4), false)
	var rows := view.find_children("MomentReplay*", "", true, false)
	assert_int(rows.size()).is_equal(2)
	var shared: Array = []
	view.share_replay.connect(func(id: int): shared.append(id))
	var button := rows[0].find_child("MomentShare", true, false) as Button
	assert_str(button.text).is_equal("Share ▸")
	button.pressed.emit()
	assert_array(shared).is_equal([4])  # (the newest, first)
	part.mark_shared(4)
	var again := view.find_children("MomentReplay*", "", true, false)[0].find_child("MomentShare", true, false) as Button
	assert_str(again.text).is_equal("Saved ✓")
	assert_bool(again.disabled).is_true()
	var what := (rows[1].find_child("MomentWhat", true, false) as RichTextLabel).get_parsed_text()
	assert_str(what).contains("played by itself")


func test_the_tab_shows_the_list_and_its_count() -> void:
	var text := RichTextLabel.new()
	var tabs := HFlowContainer.new()
	add_child(text)
	add_child(tabs)
	auto_free(text)
	auto_free(tabs)
	var view := MomentsView.new()
	add_child(view)
	auto_free(view)
	var panel := StatsPanel.new(text, tabs, Color.WHITE, Color.GRAY)
	panel.moments = view
	var opened: Array = []
	panel.on_moments = func(): opened.append(true)
	panel.moments_count(3)
	var tab := tabs.find_child("PanelTab_MOMENTS", false, false) as Button
	assert_str(tab.text).is_equal("▶ Moments · 3")
	panel.show_tab(StatsPanel.MOMENTS)
	assert_bool(view.visible).is_true()
	assert_bool(text.visible).is_false()
	assert_array(opened).is_equal([true])
	panel.show_tab(StatsPanel.HERE)
	assert_bool(view.visible).is_false()
	panel.moments_count(0)
	assert_str(tab.text).is_equal(StatsPanel.MOMENTS_TAB)


func test_a_replay_kept_once_it_has_played() -> void:
	var replays := ReplaysPart.new()
	var got: Array = []
	replays.moment_id = func() -> int: return 9
	replays.kept = func(aired: Dictionary, by_itself: bool): got.append([aired, by_itself])
	var screen := ReplayScreen.new()
	screen.setup(_aired(0)["beats"], 24, "Ji-ho", "You kept it?", "1:12am", "replay", {})
	add_child(screen)
	replays._keep_when_done(screen, true)
	screen.end(false)
	assert_int(got.size()).is_equal(1)
	assert_int(int(got[0][0]["id"])).is_equal(9)
	assert_bool(got[0][1]).is_true()


func test_watched_again_from_the_tab_on_the_replay_screen_the_night_held() -> void:
	var part := _part()
	var replays := ReplaysPart.new()
	var host := Control.new()
	add_child(host)
	auto_free(host)
	replays.night = part.night
	replays.host = host
	replays.sting = func(_sound: String): pass
	part.watch = replays.watch
	var shared: Array = []
	part.share_replay = func(aired: Dictionary): shared.append(aired)
	part.keep(_aired(5, "freeze"), true)
	assert_bool(part.watch_kept(5)).is_true()
	var screen := host.find_child("ReplayScreen", false, false) as ReplayScreen
	assert_object(screen).is_not_null()
	assert_str(screen.trope).is_equal("freeze")
	assert_object(screen.beats[0]["frames"][0]).is_instanceof(Image)  # (opened again)
	assert_bool(part.night.held).is_true()
	assert_bool(part.watch_kept(5)).is_false()  # (one at a time)
	screen.share.call(screen.aired())  # (its Share ▸ there, as on the tab)
	assert_int(shared.size()).is_equal(1)
	assert_int(part.unshared()).is_equal(0)
	screen.end(true)
	assert_bool(part.night.held).is_false()
	assert_int(int(part.night.stats.shared["watched"])).is_equal(1)
	assert_str(part.night.stats.shared_text()).contains("Moments: 1 kept, 1 watched again, 1 shared from it")


func test_a_click_on_its_picture_asks_to_watch_it() -> void:
	var part := _part()
	var view := MomentsView.new()
	add_child(view)
	auto_free(view)
	part.view = view
	part.keep(_aired(8), false)
	var asked: Array = []
	view.watch_replay.connect(func(id: int): asked.append(id))
	var film := view.find_children("MomentReplay*", "", true, false)[0].find_child("Film", true, false) as Control
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	film.gui_input.emit(click)
	assert_array(asked).is_equal([8])


func test_the_reaction_box_kept_with_its_frames() -> void:
	var aired := _aired(2)
	var beat: Dictionary = aired["beats"][0]
	beat["box"] = {"crop": Rect2i(560, 20, 40, 30), "lag": 2}  # (the listener, far off at the side)
	var opened := MomentsPart.unpacked(MomentsPart.packed(aired))
	var frame: Image = opened["beats"][0]["frames"][0]
	var box: Rect2i = opened["beats"][0]["box"]["crop"]
	assert_object(box.size).is_equal(Vector2i(40, 30))
	assert_bool(Rect2i(Vector2i.ZERO, frame.get_size()).encloses(box)).is_true()  # (its face still there to cut)
