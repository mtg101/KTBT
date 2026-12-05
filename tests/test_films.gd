extends GdUnitTestSuite
## Tests for the videos (Stage 4 of the instant replays: docs/mockups/videos.html): the rules
## (scripts/rules/films.gd: the cut, the strip, the key), the night's films (scripts/bar/films.gd:
## cut as each line's said, held, let go, pinned, kept with the bar), the player
## (scripts/ui/film_view.gd), and where they play: 3am's clips (ui/clips_row.gd), the teaser
## (ui/next_time_screen.gd), a post (ui/social_post.gd) and "Previously on…" (ui/recap_screen.gd).

const Films = preload("res://scripts/rules/films.gd")
const FilmsPart = preload("res://scripts/bar/films.gd")
const Replays = preload("res://scripts/rules/replays.gd")
const Recorder = preload("res://scripts/bar/recorder.gd")
const SoundRecorder = preload("res://scripts/bar/sound_recorder.gd")
const Night = preload("res://scripts/bar/night.gd")
const NightEvents = preload("res://scripts/bar/night_events.gd")
const SaveStore = preload("res://scripts/save/save_store.gd")
const ClipsRow = preload("res://scripts/ui/clips_row.gd")
const SocialPost = preload("res://scripts/ui/social_post.gd")
const Socials = preload("res://scripts/rules/socials.gd")
const ThreeAm = preload("res://scripts/bar/three_am.gd")
const NextTimeScreen = preload("res://scripts/ui/next_time_screen.gd")
const RecapScreen = preload("res://scripts/ui/recap_screen.gd")

const TEST_FOLDER := "user://test_saves_films/"
const STUDENT := {"age_range": "20s", "hair": "long", "hair_colour": "black", "clothes": "hoodie", "colour": "charcoal", "glasses": true, "skin": 2}
const FACE := {"key": "w_20s_long_glasses", "look": STUDENT}

var _real_folder := ""
var _rec: Recorder


func before_test() -> void:
	_real_folder = SaveStore.folder
	SaveStore.folder = TEST_FOLDER
	SaveStore.delete_bar("bar1")
	_rec = _recorder(72)


func after_test() -> void:
	SaveStore.delete_bar("bar1")
	SaveStore.folder = _real_folder


## A frame k of count: each a different shade, so which frame's which can be told.
func _frames(count: int, size := Vector2i(624, 127)) -> Array:
	var out := []
	for k in count:
		var image := Image.create(size.x, size.y, false, Image.FORMAT_RGB8)
		image.fill(Color(k / float(count), 0.2, 0.4))
		out.append(image)
	return out


func _recorder(count: int) -> Recorder:
	var rec := Recorder.new()
	rec.size = Vector2i(624, 127)
	rec.fps = 24
	var images := _frames(count)
	for k in images.size():
		rec.keep(images[k], 10.0 + k / 24.0)
	return rec


func _part() -> FilmsPart:
	var night := Night.new()
	night.events = NightEvents.new()
	var host := Control.new()
	add_child(host)
	auto_free(host)
	var part := FilmsPart.new()
	part.night = night
	part.host = host
	part.recorder = func(): return _rec
	part.stage_at = func(): return Vector2(24, 141)
	part.aim = func(who: String) -> Variant:
		if who == "Kim Ji-ho":
			return Vector2(24 + 300, 141 + 150)
		return null
	part.scaled = func(seconds: float) -> float: return seconds * 0.01
	part.bar_id = func() -> String: return "bar1"
	return part


# --- The rules -----------------------------------------------------------------------------------

func test_a_film_is_the_last_two_seconds_every_other_frame_close_on_them() -> void:
	var frames := _frames(72)
	var centre := Vector2(300, 60)
	var film := Films.cut(frames, 24, centre, Vector2i(624, 127))
	@warning_ignore("integer_division")
	assert_int(film.size()).is_equal(roundi(Films.SECONDS * 24) / Films.STEP)
	assert_object((film[0] as Image).get_size()).is_equal(Films.CROP)
	var rect := Replays.crop(centre, Vector2i(624, 127), Films.CROP)
	var first_of_last: Image = frames[72 - roundi(Films.SECONDS * 24)]
	assert_object((film[0] as Image).get_pixel(0, 0)).is_equal(first_of_last.get_pixel(rect.position.x, rect.position.y))
	assert_object((film[-1] as Image).get_pixel(0, 0)).is_equal((frames[70] as Image).get_pixel(0, 0))  # (every 2nd, oldest first)
	assert_int(Films.fps_of(24)).is_equal(12)
	assert_array(Films.cut(_frames(Films.MIN_FRAMES * Films.STEP - 2), 24, centre, Vector2i(624, 127))).is_empty()  # (too few: none)


func test_a_strip_and_back() -> void:
	var film := Films.cut(_frames(48), 24, Vector2(100, 50), Vector2i(624, 127))
	var sheet := Films.strip(film)
	assert_int(sheet.get_width()).is_equal(Films.CROP.x)
	assert_int(sheet.get_height()).is_equal(Films.CROP.y * film.size())
	var back := Films.unstrip(sheet, film.size())
	assert_int(back.size()).is_equal(film.size())
	for k in film.size():
		assert_object((back[k] as Image).get_pixel(5, 5)).is_equal((film[k] as Image).get_pixel(5, 5))
	assert_object(Films.strip([])).is_null()
	assert_array(Films.unstrip(null, 3)).is_empty()


func test_found_by_who_said_what() -> void:
	assert_str(Films.key("Kim Ji-ho", " I quit today. ")).is_equal("Kim Ji-ho|I quit today.")
	var films := [{"who": "Park Min-seo", "file": "a.png"}, {"who": "Kim Ji-ho", "file": "b.png"}, {"who": "Kim Ji-ho", "file": "c.png"}]
	assert_str(str(Films.for_who(films, "Kim Ji-ho")["file"])).is_equal("b.png")
	assert_dict(Films.for_who(films, "Lee Do-yun")).is_empty()


# --- The night's films ---------------------------------------------------------------------------

func test_a_line_s_film_cut_a_moment_after_it_s_said_close_on_them() -> void:
	var part := _part()
	part.line_said("Kim Ji-ho", "I quit today.")
	assert_dict(part.film("Kim Ji-ho", "I quit today.")).is_empty()  # (not yet: a moment after)
	await get_tree().create_timer(0.1).timeout
	var film := part.film("Kim Ji-ho", "I quit today.")
	assert_str(str(film["who"])).is_equal("Kim Ji-ho")
	assert_int(int(film["fps"])).is_equal(12)
	var centre := Replays.to_art(Vector2(24 + 300, 141 + 150), Vector2(24, 141), Recorder.PIXEL) + Vector2(0, Replays.AIM_DOWN)
	var rect := Replays.crop(centre, _rec.size, Films.CROP)
	var last: Image = _rec.frames[-2]
	assert_object((film["frames"][-1] as Image).get_pixel(0, 0)).is_equal(last.get_pixel(rect.position.x, rect.position.y))
	assert_int(int(part.night.stats.films["cut"])).is_equal(1)
	part.line_said("", "nobody")
	part.line_said("Kim Ji-ho", "  ")
	assert_int(part.held.size()).is_equal(1)


func test_no_frames_no_film_counted() -> void:
	var part := _part()
	_rec = _recorder(4)
	assert_bool(part.cut("Kim Ji-ho|Hi.", "Kim Ji-ho")).is_false()
	part.recorder = func(): return null
	assert_bool(part.cut("Kim Ji-ho|Hi.", "Kim Ji-ho")).is_false()
	assert_int(int(part.night.stats.films["no_frames"])).is_equal(2)
	assert_dict(part.held).is_empty()


## The last MOST_LINES lines' held; older let go (counted), unless pinned; a post's snapshot's
## kept whatever its age; a new night lets them all go.
func test_held_the_last_lines_and_any_pinned() -> void:
	var part := _part()
	part.cut(Films.key("Kim Ji-ho", "line 0"), "Kim Ji-ho")
	part.cut(Films.key("Kim Ji-ho", "line 1"), "Kim Ji-ho")
	part.pin("Kim Ji-ho", "line 1")
	part.snapshot("food_1", "Kim Ji-ho", func(): return Vector2(200, 200))
	for k in range(2, Films.MOST_LINES + 3):
		part.cut(Films.key("Park Min-seo", "line %d" % k), "Park Min-seo")
	assert_dict(part.film("Kim Ji-ho", "line 0")).is_empty()
	assert_dict(part.film("Kim Ji-ho", "line 1")).is_not_empty()
	assert_bool(part.held.has("snap:food_1")).is_true()
	assert_dict(part.film("Park Min-seo", "line 2")).is_empty()
	assert_dict(part.film("Park Min-seo", "line 3")).is_not_empty()
	assert_int(int(part.night.stats.films["let_go"])).is_equal(2)
	part.pin("Kim Ji-ho", "line 1", false)
	part.cut(Films.key("Park Min-seo", "one more"), "Park Min-seo")
	assert_dict(part.film("Kim Ji-ho", "line 1")).is_empty()  # (unpinned: the oldest, let go)
	part.new_night()
	assert_dict(part.held).is_empty()
	# A line said as the night closes (the tent gone before its film's cut): nothing, no error.
	part.line_said("Kim Ji-ho", "Bye.")
	part.host.get_parent().remove_child(part.host)  # (gone now, as a closed night's tent: freed after)
	part.host.queue_free()
	await get_tree().create_timer(0.1).timeout
	assert_dict(part.held).is_empty()


func test_kept_with_the_bar_as_a_strip_and_played_back() -> void:
	var part := _part()
	part.cut(Films.key("Kim Ji-ho", "I quit today."), "Kim Ji-ho")
	var kept := part.keep(Films.key("Kim Ji-ho", "I quit today."), "night3_film0")
	assert_dict(kept).is_equal({"file": "night3_film0.png", "frames": 24, "fps": 12, "who": "Kim Ji-ho", "sound": ""})  # (nothing heard: no sound)
	assert_bool(FileAccess.file_exists(SaveStore.pictures_folder("bar1").path_join("night3_film0.png"))).is_true()
	assert_int(int(part.night.stats.films["kept"])).is_equal(1)
	assert_dict(part.keep("nobody|nothing", "x")).is_empty()
	var view: FilmView = auto_free(FilmView.from_kept("bar1", kept))
	assert_int(view.frames.size()).is_equal(24)
	assert_object(view.texture.get_size()).is_equal(Vector2(Films.CROP))
	assert_object(FilmView.from_kept("bar1", {"file": "gone.png", "frames": 3})).is_null()
	assert_object(FilmView.from_kept("", kept)).is_null()
	assert_object(FilmView.from_kept("bar1", {})).is_null()


func test_it_keeps_what_was_heard_while_it_was_filmed() -> void:
	var heard := SoundRecorder.new()
	heard.rate = 1000.0
	var samples := PackedVector2Array()
	for k in 3000:  # (heard from 10 s to 13 s, as the frames were: each sample its own time's value)
		samples.append(Vector2(k / 10000.0, 0.0))
	heard.keep(samples, 13.0)
	_rec.heard = heard
	var part := _part()
	part.cut(Films.key("Kim Ji-ho", "I quit today."), "Kim Ji-ho")
	var held := part.film("Kim Ji-ho", "I quit today.")
	var span := Films.heard_span(_rec.last_stamps(Films.SECONDS + 0.05), 24)
	assert_float(span.x).is_equal_approx(10.0 + 24 / 24.0, 0.001)  # (from its first frame: the last 2 seconds' of 3)
	assert_float(span.y).is_equal_approx(10.0 + 72 / 24.0, 0.001)  # (to the end of its last)
	assert_int((held["pcm"] as PackedByteArray).size()).is_equal(2000 * 4)  # (2 seconds, 16-bit, both sides)
	assert_int((held["pcm"] as PackedByteArray).decode_s16(0)).is_equal(roundi(1000 / 10000.0 * 32767))  # (the sample heard as its first frame was)
	var kept := part.keep(Films.key("Kim Ji-ho", "I quit today."), "night3_film0")
	assert_str(str(kept["sound"])).is_equal("night3_film0.wav")
	assert_str(Films.sound_file("night3_film0.png")).is_equal("night3_film0.wav")
	var wav := FileAccess.open(SaveStore.pictures_folder("bar1").path_join("night3_film0.wav"), FileAccess.READ)
	assert_object(wav).is_not_null()
	wav.seek(24)
	assert_int(int(wav.get_32())).is_equal(1000)  # (at the rate it was heard)
	wav.close()
	assert_int(int(part.night.stats.films["kept_sound"])).is_equal(1)
	assert_str(part.night.stats.films_text()).contains("1 with its sound")
	assert_object(Films.heard_span(PackedFloat64Array(), 24)).is_equal(Vector2.ZERO)  # (no frames: no stretch)


func test_counted_in_the_night_s_stats() -> void:
	var part := _part()
	part.cut(Films.key("Kim Ji-ho", "Hi."), "Kim Ji-ho")
	part.keep(Films.key("Kim Ji-ho", "Hi."), "night1_film0")
	assert_str(part.night.stats.films_text()).contains("1 cut").contains("1 kept")


# --- The player ----------------------------------------------------------------------------------

func test_it_plays_loops_or_stops_on_its_last() -> void:
	var view: FilmView = auto_free(FilmView.new())
	view.setup(_frames(12, Vector2i(16, 9)), 12)
	add_child(view)
	assert_int(view.shown).is_equal(0)
	assert_float(view.length()).is_equal_approx(1.0, 0.001)
	view.play()
	view._process(0.5)
	assert_int(view.shown).is_equal(6)
	view._process(0.6)
	assert_int(view.shown).is_equal(1)  # (round again)
	view.loop = false
	view._process(1.0)
	assert_bool(view.playing).is_false()
	view.stop()
	assert_int(view.shown).is_equal(0)
	view.speed = 0.5
	assert_float(view.length()).is_equal_approx(2.0, 0.001)


func test_hovered_it_plays() -> void:
	var view: FilmView = auto_free(FilmView.new())
	view.setup(_frames(12, Vector2i(16, 9)), 12)
	view.hover_plays = true
	add_child(view)
	view.mouse_entered.emit()
	assert_bool(view.playing).is_true()
	view._process(0.3)
	view.mouse_exited.emit()
	assert_bool(view.playing).is_false()
	assert_int(view.shown).is_equal(0)


# --- Where they play -----------------------------------------------------------------------------

func _kept(who: String, text: String, stub: String) -> Dictionary:
	var part := _part()
	part.cut(Films.key(who, text), who)
	return part.keep(Films.key(who, text), stub)


func test_3am_s_clips_play_their_films() -> void:
	var film := _kept("Kim Ji-ho", "I quit today.", "night3_film0")
	var other := _kept("Park Min-seo", "Me too.", "night3_film1")
	var row: ClipsRow = auto_free(ClipsRow.new())
	add_child(row)
	var clips := [{"speaker": "Kim Ji-ho", "text": "I quit today.", "views": 900, "best": true, "film": film},
		{"speaker": "Park Min-seo", "text": "Me too.", "views": 300, "film": other},
		{"speaker": "Lee Do-yun", "text": "Hm.", "views": 100}]
	row.show_clips(clips, func(_who): return null, "bar1")
	var shown := row.find_children("Film", "TextureRect", true, false)
	assert_int(shown.size()).is_equal(2)  # (Do-yun's has none: his face, as ever)
	assert_bool((shown[0] as FilmView).playing).is_true()  # (the most watched, on a loop)
	assert_bool((shown[1] as FilmView).playing).is_false()
	assert_bool((shown[1] as FilmView).hover_plays).is_true()
	assert_str((shown[1] as FilmView).tooltip_text).is_not_empty()


func test_the_teaser_plays_a_clip_s_real_seconds() -> void:
	var part := _part()
	part.cut(Films.key("Park Ji-woo", "Same time tomorrow?"), "Park Ji-woo")
	var screen: NextTimeScreen = auto_free(NextTimeScreen.new())
	screen.time_scale = 0.02
	add_child(screen)
	var shown := [{"speaker": "Park Ji-woo", "shown": "Same time tomorrow?", "at": 1240, "face": null, "film": part.film("Park Ji-woo", "Same time tomorrow?")},
		{"speaker": "Han Soo-ah", "shown": "I bought it two years…", "at": 1300, "face": null}]
	var films_seen := []
	var faces_seen := []
	screen.finished.connect(func(): pass)
	screen.play(shown, "S1 · EP 5", "Haneul Pocha", true, "The game's own line.")
	for _k in 200:
		await get_tree().process_frame
		if screen.film != null and is_instance_valid(screen.film) and not films_seen.has("Park Ji-woo"):
			films_seen.append("Park Ji-woo")
		if films_seen.size() > 0 and screen.film == null:
			faces_seen.append("Han Soo-ah")
			break
	assert_array(films_seen).is_equal(["Park Ji-woo"])
	assert_array(faces_seen).is_equal(["Han Soo-ah"])  # (no film held: their face, as before)


func test_a_post_plays_its_seconds_as_a_reel() -> void:
	var film := _kept("Kim Ji-ho", "snap", "night3_reel0")
	var post := {"about": "food", "poster": "Kim Ji-ho", "handle": Socials.handle("Kim Ji-ho"), "shot": "food", "at": 1290, "dish": "Tteokbokki",
		"dish_id": "tteokbokki", "picture": "", "face": {"key": FACE["key"], "look": STUDENT, "mood": "calm"},
		"text": "late tteokbokki under the tarp. perfect", "tags": ["#야식"], "film": film}
	var card: SocialPost = auto_free(SocialPost.new())
	card.setup(post, "bar1", 0.0)
	add_child(card)
	assert_str(card.how).is_equal("film")
	var view := card.find_child("Film", true, false) as FilmView
	assert_bool(view.playing).is_true()
	assert_bool(view.loop).is_true()
	post.erase("film")
	var still: SocialPost = auto_free(SocialPost.new())
	still.setup(post, "bar1", 0.0)
	assert_str(still.how).is_equal("drawn")  # (no film, no snapshot: drawn, as before)


func test_previously_on_plays_last_night_s_film_behind_their_beat() -> void:
	var film := _kept("Kim Ji-ho", "I quit today.", "night4_film0")
	var screen := RecapScreen.new()
	screen.time_scale = 0.02
	add_child(screen)
	screen.play(["Ji-ho quits.", "Min-seo laughs."], "Will he come back?", 5, "Golmok Pocha", false,
		{"people": {"Kim Ji-ho": "김지호", "Park Min-seo": "박민서"}, "films": [film], "bar_id": "bar1", "place": {"season": 1, "episode": 5}})
	await screen.finished
	assert_array(screen.films_shown).is_equal(["Kim Ji-ho"])  # (Min-seo's beat: none kept, so none)


## At 3am: each clip's film kept (in the entry's clip), the teaser's for tomorrow's recap (the
## entry's "films"), none twice, and a post's seconds kept with it.
func test_3am_keeps_the_films_the_show_uses() -> void:
	var bar_before := Game.bar
	Game.bar = {"id": "bar1", "night_log": [], "show": {}}
	var films := _part()
	films.cut(Films.key("Kim Ji-ho", "I quit today."), "Kim Ji-ho")
	films.cut(Films.key("Park Min-seo", "Me too."), "Park Min-seo")
	films.snapshot("food_1", "Kim Ji-ho", func(): return Vector2(200, 200))
	var night := Night.new()
	night.events = NightEvents.new()
	night.number = 3
	var part := ThreeAm.new(night)
	part.films = func(): return films
	part.next_time = {"clips": [{"speaker": "Kim Ji-ho", "text": "I quit today."}, {"speaker": "Park Min-seo", "text": "Me too."}]}
	var entry := {"clips": [{"speaker": "Kim Ji-ho", "text": "I quit today."}, {"speaker": "Lee Do-yun", "text": "Hm."}]}
	part._keep_films(entry)
	assert_str(str(entry["clips"][0]["film"]["file"])).is_equal("night3_film0.png")
	assert_bool(entry["clips"][1].has("film")).is_false()
	assert_array((entry["films"] as Array).map(func(f): return str(f["who"]))).is_equal(["Kim Ji-ho", "Park Min-seo"])
	assert_str(str(entry["films"][0]["file"])).is_equal("night3_film0.png")  # (the same one: kept once)
	assert_int(int(films.night.stats.films["kept"])).is_equal(2)
	var post := {"snap": "food_1"}
	part.snaps = func(): return null
	part._keep_snapshot(post, 0)
	assert_str(str(post["film"]["file"])).is_equal("night3_reel0.png")
	Game.bar = bar_before


# --- A season's thinned ----------------------------------------------------------------------------

func _entry(episode: int, finale: bool, clip_views: Array) -> Dictionary:
	var clips := []
	for k in clip_views.size():
		clips.append({"speaker": "Kim Ji-ho", "text": "line %d" % k, "views": clip_views[k], "film": {"file": "night%d_film%d.png" % [episode, k], "who": "Kim Ji-ho"}})
	return {"night": episode, "season": 1, "finale": finale, "clips": clips, "films": [{"file": "night%d_film0.png" % episode, "who": "Kim Ji-ho"}],
		"socials": [{"poster": "Kim Ji-ho", "film": {"file": "night%d_reel0.png" % episode}}]}


func test_a_season_keeps_its_finale_s_and_its_most_watched() -> void:
	var entries := [_entry(1, false, [500, 90000]), _entry(2, false, [300, 20000, 100]), _entry(3, true, [700])]
	for k in range(4, 12):
		entries.insert(0, _entry(k, false, [k * 1000]))
	var keep := Films.season_keeps(entries)
	assert_int(keep.size()).is_equal(Films.SEASON_KEEP)
	assert_bool(keep.has("night3_film0.png") and keep.has("night3_reel0.png")).is_true()  # (the finale's all)
	assert_bool(keep.has("night1_film1.png") and keep.has("night2_film1.png")).is_true()  # (the most watched)
	assert_bool(keep.has("night1_film0.png")).is_false()
	assert_array(Films.films_of(entries[-1])).is_equal(["night3_film0.png", "night3_reel0.png"])
	var first := _entry(1, false, [500, 90000])
	assert_array(Films.thinned(first, keep)).is_equal(["night1_film0.png", "night1_reel0.png"])
	assert_bool(first["clips"][0].has("film")).is_false()
	assert_str(str(first["clips"][1]["film"]["file"])).is_equal("night1_film1.png")
	assert_array(first["films"]).is_empty()
	assert_bool(first["socials"][0].has("film")).is_false()


func test_3am_after_a_finale_lets_the_rest_go() -> void:
	var bar_before := Game.bar
	var image := Image.create(4, 4, false, Image.FORMAT_RGB8)
	var diary := [_entry(1, false, [500, 90000]), _entry(2, true, [700]), _entry(3, false, [100])]
	diary[2]["season"] = 2
	for entry in diary:
		for file in Films.films_of(entry):
			SaveStore.save_picture("bar1", file, image)
	SaveStore.save_sound("bar1", "night1_reel0.wav", SoundRecorder.as_wav(PackedByteArray([0, 0, 0, 0]), 48000))
	Game.bar = {"id": "bar1", "diary": diary}
	var night := Night.new()
	night.events = NightEvents.new()
	var part := ThreeAm.new(night)
	part._thin_films(1)
	var folder := SaveStore.pictures_folder("bar1")
	assert_bool(FileAccess.file_exists(folder.path_join("night1_reel0.png"))).is_false()  # (a short season: every clip's kept, the posts' reels not)
	assert_bool(FileAccess.file_exists(folder.path_join("night1_reel0.wav"))).is_false()  # (its sound with it)
	for file in ["night1_film0.png", "night1_film1.png", "night2_film0.png", "night2_reel0.png", "night3_film0.png"]:
		assert_bool(FileAccess.file_exists(folder.path_join(file))).override_failure_message(file).is_true()  # (kept, or another season's)
	assert_bool(Game.bar["diary"][0]["socials"][0].has("film")).is_false()
	assert_bool(Game.bar["diary"][0]["clips"][0].has("film")).is_true()
	assert_int(int(night.stats.films["thinned"])).is_equal(1)
	assert_str(night.stats.films_text()).contains("the season's thinned: 1 let go")
	assert_int(SaveStore.delete_picture("bar1", "../x.png")).is_equal(ERR_INVALID_PARAMETER)
	Game.bar = bar_before
