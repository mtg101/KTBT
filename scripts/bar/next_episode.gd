extends RefCounted
## Last night's episode, the next morning: "Previously on…" written (the AI's, checked, or the
## game's own from the same facts) and played full screen (a K-TV style each time, its music, its
## stings and the show's theme, last night's faces, the posts and comments it cuts to, last time's
## teaser paid off or owned up to); the PD's chance to step in and cut it, from the loading screen
## until it's aired (the edit suite: the title, the cliffhanger, the scenes the recap's rewritten
## from, tonight's hours, a guest booked), counted and kept with the episode's diary entry; and the
## episode's titles drafted (at 3am, or on the loading screen if they weren't). The tent's scene
## opens the night round it; this is the episode.
## (Part 14 of splitting visit.gd: see DEVLOG.md, 5 December 2026.)

const Night = preload("res://scripts/bar/night.gd")
const StoryKeeper = preload("res://scripts/bar/story_keeper.gd")
const NightStats = preload("res://scripts/bar/night_stats.gd")
const PdDesk = preload("res://scripts/bar/pd_desk.gd")
const EditSuite = preload("res://scripts/ui/edit_suite.gd")
const CaptionReel = preload("res://scripts/ui/caption_reel.gd")
const RecapScreen = preload("res://scripts/ui/recap_screen.gd")
const Ktv = preload("res://scripts/ui/ktv_style.gd")
const Prompts = preload("res://scripts/ai/prompts.gd")
const Glossary = preload("res://scripts/rules/glossary.gd")
const NightRules = preload("res://scripts/rules/night_rules.gd")
const Story = preload("res://scripts/rules/story.gd")
const ShowSeasons = preload("res://scripts/rules/show_seasons.gd")
const PortraitRules = preload("res://scripts/rules/portraits.gd")
const Hooks = preload("res://scripts/test_hooks.gd")
const DebugLog = preload("res://scripts/debug_log.gd")
const Text = preload("res://scripts/rules/text.gd")
const MUTED := Ktv.MUTED  # (the transcript's lines about the night, not in it)
const CAMERA_RED := PdDesk.CAMERA_RED  # (the transcript's lines about the edit)
const SCREEN := Vector2(1920, 1080)
const RECAP_MUSIC_WHY := "Previously on…"  # (what brought the recap's music in: Music.over_why begins with it)

## While the recap's rewritten from the PD's scenes: the show goes on, TV pop-ups about the
## edit drifting over the night, never a dead screen.
const EDIT_LINES := [
	["편집 중…", "PYEONJIP JUNG… EDITING", "✂", "ff4f6d"],
	["재편집!", "JAEPYEONJIP! RE-CUT!", "🎬", "ffd27f"],
	["PD 등판!", "THE PD STEPS IN", "📣", "7ee8c8"],
	["작가 멘붕", "JAKGA MENBUNG: THE WRITERS PANIC", "😱", "ff7eb6"],
	["밤샘 편집", "BAMSAEM PYEONJIP: AN ALL-NIGHT EDIT", "☕", "c79bff"],
]

var night: Night  # tonight (the AI, the owner, the stats, what happened before it opened...)

# The episode's own state.
var step_in_open := false  # the PD can step in, now: from the loading screen until "Previously on…" has aired
var step_in_wanted := false  # ...and has (the edit suite opens as soon as it can)
var step_in_when := ""  # when they did: "loading" or "recap" (for the stats; "night" in older nights' stats)
var editing := false  # the edit suite's open
var recap_screen: Control  # "Previously on…", while it's playing
var writers_recap := {}  # last night's recap as the writers cut it (the PD's cut is made from it)
var recap_said := ""  # tonight's "Previously on…", as the transcript has it
var titles_drafting := false  # the AI's drafting episode titles (draft_titles: at 3am, in the background)

# The scene's parts and nodes, handed over once they're made.
var screens: Node  # where the recap, the edit suite and the editing screen go up (the whole window)
var ambience: Ambience
var music: Music
var loading: LoadingScreen
var scenery_dice: RandomNumberGenerator  # (the recap's facts: the same dice the tent's look uses)

# The scene's live state and doings (Callables, as the PD's desk has them).
var autopilot: Callable  # () -> Autopilot: the crew's PD in a batch, or null
var is_closed: Callable  # () -> bool: the bar's gone (left, quit, a test tidied it)
var regulars: Callable  # () -> Array: the bar's regulars
var booking_offer: Callable  # () -> Dictionary: a guest the edit suite can book ({}: none)
var book: Callable  # (booking, by): a guest booked for the coming night
var show_text: Callable  # (bbcode): a line in the transcript
var last_ratings_text: Callable  # () -> String: last night's 시청률, for the recap's corner
var scaled: Callable  # (seconds) -> float: a pause, as the tests scale it
var screen_speed: Callable  # () -> float: the crew's speed through the TV screens
var autopilot_cuts: Callable  # (suite, titles, options, scenes, offer): the crew's PD cutting it


func _init(the_night: Night) -> void:
	night = the_night


## "Previously on…": what the recap's written from (see StoryKeeper.recap_facts), and the post
## or comment the writers end on ("online": Story.online_pick, from dice of last night's own, so
## it's the same each time it's asked for).
func recap_facts() -> Dictionary:
	var facts := StoryKeeper.recap_facts(Game.bar, night.owner, regulars.call(), scenery_dice)
	var diary: Array = Game.bar.get("diary", [])
	var last: Dictionary = diary[-1] if not diary.is_empty() else {}
	var dice := RandomNumberGenerator.new()
	dice.seed = hash("%s night %d online" % [Game.bar.get("id", ""), int(last.get("night", 0))])
	var roll := dice.randf()
	facts["online"] = Story.online_pick(last, Hooks.online_roll if Hooks.online_roll >= 0.0 else roll, dice.randi())
	return facts


## The recap for tonight: the AI's, checked, or the game's own from the same facts.
## scenes: the PD's, from the edit suite (Story.scene_options): the beats are those, one each.
func write_recap(scenes: Array = []) -> Dictionary:
	var facts := recap_facts()
	facts["scenes"] = scenes
	if not scenes.is_empty():
		facts["online"] = {}  # (the PD's scenes are the beats: any post or comment is one of them)
	var reply: Dictionary = await night.ai.ask_json(Prompts.recap_messages(facts), _validate_recap.bind(facts), {"temperature": 0.85},
		{"purpose": "recap", "facts": facts, "tries": 2})  # (two goes, then the game's own: it's on the loading screen)
	if is_closed.call():  # (the bar closed while it was waiting)
		return {}
	night.before_night["recap_by"] = "game" if reply.is_empty() else "ai"
	if reply.is_empty():
		reply = Story.stitched_recap(facts)
	if str(reply.get("payoff", "")) != "":  # (last time's next-episode teaser, paid off or owned up to)
		night.before_night["payoff_by"] = str(reply.get("payoff_by", "game"))
		DebugLog.say("Recap", "last time's teaser, %s: «%s» (the %s)" % ["owned up to" if bool(facts.get("last", {}).get("next_time", {}).get("bait", false)) else "paid off",
			reply["payoff"], "AI's" if str(reply.get("payoff_by", "")) == "ai" else "game's"])
	reply["online"] = Story.online_beats(reply.get("beats", []), scenes, facts.get("online", {}))  # (each beat's post or comment, for its card)
	return reply


func _validate_recap(data: Variant, facts: Dictionary) -> String:
	return Story.validate_recap(data, facts)


## The PD can step in and cut last night's episode, from now until "Previously on…" has aired
## (watched or skipped): said on the loading screen, and on "Previously on…" as it plays. (Until
## 3 Dec the desk offered it again until the first customer: "the deck still shows step in".)
func offer_step_in() -> void:
	step_in_open = true
	step_in_wanted = false
	step_in_when = ""
	if loading != null and loading.visible:
		var crew := Game.autoplay != null
		var button: Button = loading.show_step_in(("✂  The writers are cutting %s…  (the crew decide whether to step in)" if crew else "✂  The writers are cutting %s…  Step in as the PD (Enter)") % _last_episode_words())
		button.disabled = crew
		button.pressed.connect(func():
			if Game.autoplay == null:
				step_in())
	if autopilot.call() != null and autopilot.call().steps_in():
		autopilot.call().counts["stepped_in"] = "yes"
		step_in.call_deferred()


## The PD steps in (Enter, or a click): the edit suite opens as soon as it can (once loading's
## done; or at once mid-recap, which stops to play again once it's cut).
## Never waits on them: not stepping in, everything runs straight through.
func step_in() -> void:
	if not step_in_open or editing or step_in_wanted:
		return
	step_in_wanted = true
	if recap_screen != null and is_instance_valid(recap_screen):
		step_in_when = "recap"
		recap_screen.end()  # (it plays again with the cut: see air_episode)
	else:
		step_in_when = "loading"


## "Previously on…" goes out: the writers' cut, unless the PD steps in (before, or while it
## plays: then it plays again with theirs).
func air_episode(recap: Dictionary) -> void:
	writers_recap = Story.apply_cut(recap, {"title": _writers_title()})
	var airing := writers_recap
	while true:
		if step_in_wanted:
			airing = await _cut_episode()
			if is_closed.call():
				return
		await play_recap(airing, false)
		if not step_in_wanted:
			break
	step_in_open = false  # (it's aired: the PD's chance to cut it is over)


## The edit suite on last night's episode; returns the recap with the PD's cut in (the
## writers', if they leave it). Kept with the episode's diary entry, and counted.
func _cut_episode() -> Dictionary:
	step_in_wanted = false
	editing = true
	var entry: Dictionary = Game.bar.get("diary", [])[-1]
	var suite := EditSuite.new()
	screens.add_child(suite)
	var offered := Story.scene_options(entry.get("facts", {}), entry.get("socials", []), entry.get("viewers", {}))  # (with last night's posts and comments)
	var can_set_hours := not night.is_open and Game.autoplay == null  # (tonight's hours: only before it opens, and not while the crew run it)
	var offer: Dictionary = booking_offer.call() if not night.is_open and night.booking.is_empty() else {}  # (booking a guest: only before it opens, once)
	suite.tick_pins = not Story.cut_pins(entry.get("facts", {})).is_empty()  # (the cut picked at 3am: the PD's pins ticked, or the writers' to choose)
	suite.open(ShowSeasons.words(ShowSeasons.of(entry)), entry.get("titles", []), str(writers_recap.get("teaser", "")), Story.cliffhanger_options(entry.get("facts", {})),
		offered, entry.get("faces", {}), NightRules.bar_hours(Game.bar) if can_set_hours else {}, offer)
	var scene_faces := [suite.scenes_with_faces, offered.size()]  # (scenes with faces, of all: for the stats)
	DebugLog.say("Keepsakes", "the edit suite: %d of %d scenes with faces (%d faces kept with the entry)" % [suite.scenes_with_faces, offered.size(), (entry.get("faces", {}) as Dictionary).size()])
	DebugLog.say("Socials", "the edit suite offers %s as scenes" % (Story.online_counts(offered) if Story.online_counts(offered) != "" else "no posts or comments"))
	if autopilot.call() != null:
		autopilot_cuts.call_deferred(suite, entry.get("titles", []).size(), Story.cliffhanger_options(entry.get("facts", {})).size(), offered.size(), offer)
	var cut: Dictionary = await suite.finished
	var used: Dictionary = suite.used() if is_instance_valid(suite) else {}  # (the filters, and ticks from the strip or the list)
	DebugLog.say("Edit", "the edit suite closes (%s): %s" % ["cut" if not cut.is_empty() else "left to the writers", NightStats.edit_use_text(used)])
	var base := writers_recap
	var rewrite := {}
	if cut.has("scenes"):  # (the PD's scenes: the recap's rewritten from them, with the show going on meanwhile)
		var started := Time.get_ticks_msec()
		var screen := _editing_screen()
		var scenes: Array = cut["scenes"]
		base = await write_recap(scenes)
		if is_instance_valid(screen):
			screen.queue_free()
		if is_closed.call():
			editing = false
			return {}
		base["quotes"] = scenes.map(func(s): return s.get("quote", {}))  # (a pinned line, quoted under its beat)
		rewrite = {"scenes": scenes.size(), "kept": Story.scenes_kept(base.get("beats", []), scenes), "seconds": snappedf((Time.get_ticks_msec() - started) / 1000.0, 0.1),
			"online": Story.online_counts(scenes)}
		entry["scenes"] = scenes.map(func(s): return {"kind": s["kind"], "at": s["at"], "text": s["text"]})
	editing = false
	if not cut.has("title"):
		cut["title"] = _writers_title()
	var airing := Story.apply_cut(base, cut)
	entry["title"] = airing.get("title", {}).duplicate()
	entry["cut_by"] = {"title": str(cut.get("title_by", "writers")), "cliffhanger": str(cut.get("cliffhanger_by", "writers")), "scenes": str(cut.get("scenes_by", "writers"))}
	if cut.has("booking") and not night.is_open:  # (booking a guest: the night brings them)
		book.call(cut["booking"], "autopilot" if autopilot.call() != null else "pd")
	if cut.has("hours") and not night.is_open:  # (tonight's hours, the PD's: the night opens on them)
		night.pd_hours = cut["hours"].duplicate()
		DebugLog.say("Night", "the PD sets tonight's hours in the edit suite: %s" % NightRules.hours_text(night.pd_hours))
	Game.save()
	var noted := {"stepped_in": step_in_when, "title_by": str(cut.get("title_by", "writers")), "cliffhanger_by": str(cut.get("cliffhanger_by", "writers")),
		"scenes_by": str(cut.get("scenes_by", "writers")), "rewrite": rewrite, "hours": NightRules.hours_text(cut["hours"]) if cut.has("hours") else "",
		"own_teaser": bool(cut.get("own_teaser", false)), "left_to_writers": not cut.has("title_by"), "title": Story.title_text(airing.get("title", {})),
		"scene_faces": scene_faces, "used": used}
	if night.is_open:
		night.stats.story["edit"] = noted
	else:
		night.before_night["edit"] = noted
	show_text.call("[i][color=#%s]✂ The PD steps in: %s, %s%s.[/color][/i]\n\n" % [CAMERA_RED.to_html(false), ShowSeasons.words(ShowSeasons.of(entry)),
		Text.esc("\"%s\"" % Story.title_text(airing.get("title", {}))), " (left to the writers)" if not cut.has("title_by") else (", cliffhanger «%s»" % Text.esc(airing.get("teaser", "")))])
	return airing


## The screen while the recap's rewritten from the PD's scenes (EDIT_LINES drifting over it).
func _editing_screen() -> Control:
	var screen := Control.new()
	screen.name = "EditingScreen"
	screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	screen.mouse_filter = Control.MOUSE_FILTER_STOP
	screen.z_index = 40
	var dim := ColorRect.new()
	dim.color = Color(Ktv.BACKGROUND, 0.96)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	screen.add_child(dim)
	var note := Ktv.label("✂  Cutting your episode…  the writers are on it", 34, Ktv.CREAM, 8)
	note.position = Vector2(0, 500)
	note.size = Vector2(SCREEN.x, 60)
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	screen.add_child(note)
	var reel := CaptionReel.new()
	reel.size = SCREEN
	reel.lines = EDIT_LINES
	reel.areas = [Rect2(120, 140, 600, 300), Rect2(1200, 140, 600, 300), Rect2(300, 640, 1300, 300)]
	screen.add_child(reel)
	screens.add_child(screen)
	return screen


## The title the writers give last night's episode: the first drafted.
func _writers_title() -> Dictionary:
	var diary: Array = Game.bar.get("diary", [])
	var titles: Array = [] if diary.is_empty() else diary[-1].get("titles", [])
	return {} if titles.is_empty() else titles[0]


## Last night's episode's titles, if it hasn't any yet (the game closed before they were
## drafted at 3am, or a bar from before titles): drafted now, on the loading screen.
func ensure_titles() -> void:
	var diary: Array = Game.bar.get("diary", [])
	for entry in diary:  # (titles' Korean explains itself, as it did when they were drafted)
		for title in entry.get("titles", []):
			if str(title.get("hangul", "")) != "":
				Glossary.remember(str(title["hangul"]), "%s: %s" % [title["hangul"], title["english"]])
	if diary.is_empty() or not diary[-1].get("titles", []).is_empty():
		return
	await draft_titles(diary[-1])


## Three titles for an episode (its diary entry): the AI's, checked, or the game's own. Their
## Korean is told to the glossary, so it explains itself on screen. Kept with the entry.
func draft_titles(entry: Dictionary) -> void:
	titles_drafting = true
	var facts: Dictionary = entry.get("facts", {})
	var titles: Array = []
	var dropped: Array = []  # Korean the AI wrote that isn't Korean the game knows (Story.korean_title_problem)
	if Hooks.titles:
		var reply: Dictionary = await night.ai.ask_json(Prompts.title_messages(facts), Story.validate_titles.bind(facts), {"temperature": 0.9},
			{"purpose": "titles", "facts": facts, "tries": 2})
		titles = reply.get("titles", [])
		dropped = reply.get("dropped_hangul", [])
		if not dropped.is_empty():  # (Korean that wasn't: those titles go out in English only)
			DebugLog.say("Titles", "dropped Korean that isn't words the game knows: %s" % ", ".join(PackedStringArray(dropped)))
	var by := "ai" if not titles.is_empty() else "game"
	if titles.is_empty():
		titles = Story.stitched_titles(facts)
	night.stats.story["titles"] = {"titles": titles.map(func(t): return Story.title_text(t)), "by": by, "dropped_hangul": dropped.duplicate()}
	for title in titles:
		if str(title.get("hangul", "")) != "":
			Glossary.remember(str(title["hangul"]), "%s: %s" % [title["hangul"], title["english"]])
	entry["titles"] = titles
	entry["title"] = titles[0]
	titles_drafting = false
	Game.save()


## The recap's stings, and the show's theme under it (counted for tonight's stats: the opening).
func recap_sting(sound: String, opener: bool) -> void:
	if sound == "theme" or sound == "bumper":
		var heard: Array = night.before_night.get("theme", [])
		heard.append("%s (%s)" % [sound, "the series opener" if opener else "Previously on…'s title card"])
		night.before_night["theme"] = heard
	if sound == "theme" and not opener:
		recap_music_out("the title card: the show's theme")
	ambience.cue(sound, 1.0, 0.0, "the series opener" if opener else "Previously on…")


## The music under "Previously on…" (Story.RECAP_STYLES' "music": a tune over the night's
## music, Music.over), in as it starts; for the stats ("canon (melodrama)") and the log.
func recap_music_in(style: String) -> void:
	var tune := str(Story.RECAP_STYLES.get(style, {}).get("music", ""))
	if tune == "" or music == null:
		DebugLog.say("Recap", "no music under the %s recap%s" % [style, "" if tune != "" else " (the style has none)"])
		return
	var started := music.over(tune, "%s %s" % [RECAP_MUSIC_WHY, style], Music.RECAP_BOOST)
	night.before_night["recap_music"] = "%s (%s)%s" % [tune, style, "" if started else " (already playing)"]
	DebugLog.say("Recap", "music under the %s recap: %s%s" % [style, tune, "" if started else ", already playing"])


## Hands the night's music back from the recap's own (the title card's theme, or it ended
## early: Skip, or the PD stepping in): only if it's still the recap's tune that's over it.
func recap_music_out(why: String) -> void:
	if music == null or not music.over_why.begins_with(RECAP_MUSIC_WHY):
		return
	music.back(why)


## Plays a recap full screen and waits for it to finish (or be skipped).
func play_recap(recap: Dictionary, opener: bool) -> void:
	var cliff: Dictionary = recap.get("cliffhanger", {})
	night.cliffhanger = {} if opener or str(cliff.get("kind", "other")) == "other" else {"kind": cliff["kind"], "who": cliff.get("who", []), "teaser": str(recap.get("teaser", "")), "answered": false}
	var screen := RecapScreen.new()
	screen.time_scale = scaled.call(1.0) / screen_speed.call()
	screen.sting = func(sound: String): recap_sting(sound, opener)
	screens.add_child(screen)
	recap_screen = screen
	screen.step_in.connect(step_in)
	var facts := recap_facts()
	# A different K-TV style each time (Story.RECAP_STYLES), from last time's biggest moment.
	var style := Story.pick_recap_style(facts["last"], str(Game.bar.get("last_recap_style", "")), randf())
	Game.bar["last_recap_style"] = style
	night.before_night["recap_style"] = style
	if not opener:  # (the series opener: the show's theme under it is its music)
		recap_music_in(style)
	var premiere: bool = not opener and not facts.get("last_season", {}).is_empty()  # (last night's quotes, title and ratings aren't the season's)
	var extras := {"people": facts["hangul"], "moments": facts["last"].get("moments", []), "weather": str(facts["last"].get("weather", "")), "style": style,
		"quotes": [] if opener or premiere else recap.get("quotes", Story.cut_pins(facts["last"])),
		"episode_title": "" if opener or premiere or recap.get("title", {}).is_empty() else "%s · %s" % [ShowSeasons.tag(ShowSeasons.of(Game.bar.get("diary", [{}])[-1])), Story.title_text(recap["title"])],
		"step_in": not opener and step_in_open,
		"ratings": "" if opener or premiere else last_ratings_text.call(),
		"place": ShowSeasons.tonight(Game.bar.get("show", ShowSeasons.fresh())),
		"channel": LoadingScreen.channel_text(Game.bar),  # (where it goes out: on the episode card, "on 달빛TV")
		"premiere": premiere,  # (a new season: the whole of last season, 지난 시즌)
		"online": [] if opener else recap.get("online", []), "bar_id": str(Game.bar.get("id", "")),
		"payoff": {} if opener or str(recap.get("payoff", "")) == "" else {"text": str(recap["payoff"]), "bait": bool(facts["last"].get("next_time", {}).get("bait", false))}}
	var last_entry: Dictionary = Game.bar.get("diary", [{}])[-1] if not Game.bar.get("diary", []).is_empty() else {}
	if not opener:  # (last night's faces, as its diary entry kept them: none from before 22 Nov)
		extras["faces"] = last_entry.get("faces", {})
		extras["photos"] = last_entry.get("photos", [])
		extras["films"] = last_entry.get("films", [])  # (last night's moments playing behind the beats: Stage 4's videos)
	else:  # (a new show: the owner's face, just made for them (or the library's), beside their beat and on the card)
		var owner_name := str(night.owner.get("name", ""))
		if night.faces_kept.has(owner_name):
			var kept: Dictionary = night.faces_kept[owner_name]
			extras["faces"] = {owner_name: kept.duplicate(true)}
			extras["photos"] = [{"name": owner_name, "mood": "calm", "key": str(kept["key"]), "look": (kept["look"] as Dictionary).duplicate(true)}]
	if not opener and not Story.cut_pins(facts["last"]).is_empty():
		night.before_night["recap_pins"] = Story.pins_in_recap(Story.cut_pins(facts["last"]), recap.get("beats", []))  # (for the stats: tonight's start in them)
	screen.play(recap.get("beats", []), str(recap.get("teaser", "")), int(extras["place"]["episode"]), str(Game.bar.get("name", "")), opener, extras)
	await screen.finished
	recap_screen = null
	recap_music_out("Previously on… ended")
	# (the faces shown, the series opener's too: the owner's)
	var shown := {"beats": screen.beat_faces.duplicate(), "card": screen.card_faces.duplicate(), "kept": (extras.get("faces", {}) as Dictionary).size(),
		"films": screen.films_shown.duplicate()}
	if not screen.films_shown.is_empty():
		DebugLog.say("Films", "Previously on…: last night playing behind %s" % ", ".join(PackedStringArray(screen.films_shown)))
	if opener:
		shown["own"] = PortraitRules.is_own(str(extras.get("photos", [{}])[0].get("key", ""))) if not extras.get("photos", []).is_empty() else false
	var online := ", ".join(PackedStringArray(screen.online_shown))  # (the posts and comments it cut to: "post minji_eats")
	if night.is_open:  # (played once the night's open: the stats are tonight's)
		night.stats.story["recap_faces"] = shown
		night.stats.story["recap_online"] = online
	else:
		night.before_night["recap_faces"] = shown
		night.before_night["recap_online"] = online
	if online != "":
		DebugLog.say("Socials", "Previously on…: cut to %s" % online)
	DebugLog.say("Keepsakes", "%s: faces beside the beats %s; on the card %s (%d faces %s)" % ["Series opener" if opener else "Previously on…",
		", ".join(PackedStringArray(screen.beat_faces)) if not screen.beat_faces.is_empty() else "none",
		", ".join(PackedStringArray(screen.card_faces)) if not screen.card_faces.is_empty() else "none", (extras.get("faces", {}) as Dictionary).size(),
		("given: the owner's, %s" % ("their own" if shown.get("own", false) else "the library's")) if opener else "kept with last night's entry"])
	if step_in_wanted:
		return  # (stopped for the PD to cut it: what airs is logged when it plays again)
	var titled := "" if recap.get("title", {}).is_empty() else " (%s)" % Story.title_text(recap["title"])
	recap_said = "%s%s %s %s" % ["Series opener:" if opener else "Previously on…", titled, " ".join(PackedStringArray(recap.get("beats", []))), recap.get("teaser", "")]
	show_text.call("[i][color=#%s]%s[/color][/i]\n\n" % [MUTED.to_html(false), Text.esc(recap_said)])


## Last night's episode in words, for cutting it: "season 1, episode 4" (from its diary entry).
func _last_episode_words() -> String:
	var diary: Array = Game.bar.get("diary", [])
	return ShowSeasons.words(ShowSeasons.of(diary[-1])) if not diary.is_empty() else "last night's episode"
