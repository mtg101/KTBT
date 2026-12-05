extends RefCounted
## 3am at the tent: how tonight goes out (the PD's cut, or the writers'), the next-episode teaser,
## tonight's ratings and its clips, the end card, and the owner's diary with the customers' posts
## and the viewers' comments round it. The tent's scene closes up, saves the night and opens the
## pages; this plays the 3am screens over it (the cut's choice, the teaser), asks the AI for their
## words, keeps what they made (tonight's cut, ratings, clips and teaser, and the diary entry), and
## counts, logs and narrates it. What's worked out without the scene is in bar/wind_down.gd; the
## rules are in scripts/rules/. (Part 10 of splitting visit.gd: see DEVLOG.md, 5 December 2026.)

const Night = preload("res://scripts/bar/night.gd")
const WindDown = preload("res://scripts/bar/wind_down.gd")
const PdDesk = preload("res://scripts/bar/pd_desk.gd")
const CaptionsOnScreen = preload("res://scripts/bar/captions_on_screen.gd")
const CutChoice = preload("res://scripts/ui/cut_choice.gd")
const NextTimeScreen = preload("res://scripts/ui/next_time_screen.gd")
const ClipsRow = preload("res://scripts/ui/clips_row.gd")
const Ktv = preload("res://scripts/ui/ktv_style.gd")
const Prompts = preload("res://scripts/ai/prompts.gd")
const PinCut = preload("res://scripts/rules/pin_cut.gd")
const NextTime = preload("res://scripts/rules/next_time.gd")
const Ratings = preload("res://scripts/rules/ratings.gd")
const Ladder = preload("res://scripts/rules/ladder.gd")
const ShowSeasons = preload("res://scripts/rules/show_seasons.gd")
const Story = preload("res://scripts/rules/story.gd")
const Keepsakes = preload("res://scripts/rules/keepsakes.gd")
const Captions = preload("res://scripts/rules/captions.gd")
const Socials = preload("res://scripts/rules/socials.gd")
const Viewers = preload("res://scripts/rules/viewers.gd")
const Leads = preload("res://scripts/rules/leads.gd")
const NightRules = preload("res://scripts/rules/night_rules.gd")
const Text = preload("res://scripts/rules/text.gd")
const SaveStore = preload("res://scripts/save/save_store.gd")
const Films = preload("res://scripts/rules/films.gd")
const Hooks = preload("res://scripts/test_hooks.gd")
const DebugLog = preload("res://scripts/debug_log.gd")
const MUTED := Ktv.MUTED  # (the transcript's lines about the night, not in it)
const CAMERA_RED := PdDesk.CAMERA_RED  # (the transcript's lines about the edit)

var night: Night  # tonight (its stats, events, owner, lines said, the show's place...)

# What tonight's 3am made (a new night clears it: new_night).
var night_cut := {}  # how tonight went out (PinCut.cut): {"by", "points", "words", "pins"...}
var night_ratings := {}  # tonight's rating once it's in (WindDown.rated: with "band", "banner", "record"...)
var night_clips: Array = []  # tonight's clips (PinCut.clips)
var next_time := {}  # tonight's next-episode teaser, once it's played: {"clips", "line", "line_by", "bait", "by"}
var teaser_switch := ""  # the PD's switch on the cut's screen: "straight", "bait", or "" (left to the writers)
var cut_choice: CutChoice  # the cut's choice, while it's up
var next_time_screen: NextTimeScreen  # the teaser, while it plays
var writing_up := false  # the owner's writing tonight up (the summary page's buttons wait)

# The scene's parts and nodes, handed over once they're made.
var screens: Control  # where the 3am screens go up (the whole window)
var ambience: Ambience
var captions: CaptionsOnScreen
var pd: PdDesk
var diary_page: Control
var feed: Control
var clips_row: ClipsRow
var summary_buttons: Array = []
var ratings_dice: RandomNumberGenerator

# The scene's live state and doings (Callables, as the PD's desk has them).
var guests: Callable  # () -> Array: whoever's on a stool (Guest)
var clock: Callable  # () -> float: the night's clock (game minutes)
var cat: Callable  # () -> Dictionary: the cat
var snaps: Callable  # () -> Snapshots: tonight's snapshots, or null
var films: Callable = func(): return null  # () -> tonight's films (bar/films.gd), or null
var autopilot: Callable  # () -> Autopilot: the crew's PD in a batch, or null
var is_closed: Callable  # () -> bool: the bar's gone (left, quit, a test tidied it)
var scaled: Callable  # (seconds) -> float: a pause, as the tests scale it
var screen_speed: Callable  # () -> float: the crew's speed through the TV screens
var show_text: Callable  # (bbcode): a line in the transcript
var show_rung: Callable  # () -> String: the show's rung
var update_ratings: Callable  # (): the desk's ratings brought up to date
var minutes_at_3am: Callable  # () -> Dictionary: the minute-by-minute ratings up to 3am (MinuteLine.counts), in the stats and logged
var minute_name: Callable  # (who) -> String: someone as the screen names them
var autopilot_did: Callable  # (what): the crew's doing, noted
var owner_display: Callable  # () -> String: the owner, as the narration names them
var draft_titles: Callable  # (entry): the episode's titles drafted (awaitable)
var night_quote: Callable  # () -> Dictionary: the night's line
var tv_face: Callable  # (name, mood) -> Dictionary: someone's face for the TV ({"texture", "name", "how"...}, or {})
var sync_feed: Callable  # (): the posts and clips shown or hidden with the diary page
var diary_facts: Callable  # () -> Dictionary: what the owner's diary is written from


func _init(the_night: Night) -> void:
	night = the_night


## A new night: last night's cut, ratings, clips and teaser gone.
func new_night() -> void:
	night_cut = {}
	night_ratings = {}
	night_clips = []
	next_time = {}
	teaser_switch = ""


## 3am: tonight's episode gets its ratings (Ratings.score), from what happened, the PD's cards
## taken up and a little luck from its own dice; a new best or a hit gets a banner on the diary
## page. Counted in the stats and logged.
func rate_night() -> void:
	var cards := WindDown.taken_cards(night.stats.plants()).size()
	var before := Ratings.from_log(Game.bar.get("night_log", []))
	var minute_counts: Dictionary = minutes_at_3am.call()  # (up to 3am: in the stats and logged)
	var teaser := NextTime.points(Game.bar.get("night_log", []))  # (last time's next-episode teaser: tonight's audience came for it, or learnt)
	if str(teaser["words"]) != "":
		night.stats.teaser_paid = {"points": float(teaser["points"]), "words": str(teaser["words"]), "payoff_by": str(night.stats.story.get("payoff_by", ""))}
		DebugLog.say("Ratings", "last time's teaser: %s %+.1f" % [teaser["words"], float(teaser["points"])])
	var rung: String = show_rung.call()
	night_ratings = WindDown.rated(night.events.timeline, {"cards_taken_up": cards, "peak_points": minute_counts["points"], "peak_words": minute_counts["peak_words"],
		"cut_points": float(night_cut.get("points", 0.0)), "cut_words": str(night_cut.get("words", "")),
		"teaser_points": float(teaser["points"]), "teaser_words": str(teaser["words"]), "recent": before}, ratings_dice.randf(),
		rung, int(Game.bar["show"].get("subscribers", 0)), str(night_cut.get("by", "writers")))
	if night_ratings.has("subscribers"):
		Game.bar["show"]["subscribers"] = int(night_ratings["subscribers"])
	_make_clips(float(night_ratings["rating"]), rung)
	night.stats.story.merge(WindDown.ratings_story(night_ratings), true)
	DebugLog.say("Ratings", "night %d, %s%s · %s" % [night.number, Ratings.log_text(night_ratings), (" · " + str(night_ratings["banner"])) if str(night_ratings["banner"]) != "" else "", night.stats.story["ratings_shown"]])
	update_ratings.call()


## 3am: how tonight goes out (rules/pin_cut.gd). With pins kept, the PD picks the writers' cut
## or theirs (ui/cut_choice.gd, over the closed tent), and when its bar runs down the writers'
## goes out (it never waits); in a batch the autopilot picks. No pins: the writers', nothing to
## ask. Its points go into tonight's rating; counted, logged and in the transcript.
func pick_cut() -> void:
	var moments := night.events.of_kind("big_moment")
	var pins := PinCut.judged([] if pd == null else pd.pins, moments, night.card_lines)
	var by := "writers"
	var how := "none"
	if autopilot.call() != null:  # (the crew flips the teaser's switch, pins or none)
		teaser_switch = autopilot.call().teaser_switch()
	if not pins.is_empty() and autopilot.call() != null:
		by = PinCut.crew_pick(pins)
		how = "crew"
		autopilot.call().counts["night_cut"] = by
		autopilot_did.call("picks tonight's cut: %s" % ("its own, from its pins" if by == "pd" else "the writers'"))
	elif not pins.is_empty():
		cut_choice = CutChoice.new()
		screens.add_child(cut_choice)
		cut_choice.open(WindDown.with_faces(pins, _clip_face), WindDown.writers_rows(moments, minute_name), ShowSeasons.tag(night.show_place), Hooks.cut_seconds if Hooks.cut_seconds >= 0.0 else scaled.call(PinCut.SECONDS))
		DebugLog.say("Edit", "3am: tonight's cut offered (%d pins, %d worth keeping)" % [pins.size(), PinCut.good(pins)])
		var picked: Array = await cut_choice.picked
		if is_instance_valid(cut_choice):
			teaser_switch = cut_choice.teaser_switch
			screens.remove_child(cut_choice)
			cut_choice.queue_free()
		cut_choice = null
		if is_closed.call():
			return
		by = str(picked[0])
		how = str(picked[1])
	night_cut = PinCut.cut(by, how, pins)
	night.stats.night_cut = {"by": night_cut["by"], "how": how, "points": night_cut["points"], "pins": pins.size(), "worth_keeping": PinCut.good(pins),
		"yours_would_be": PinCut.yours(pins), "writers": PinCut.WRITERS}
	DebugLog.say("Edit", "3am: tonight goes out with %s" % PinCut.log_text(night_cut))
	if not pins.is_empty():
		show_text.call("[i][color=#%s]✂ Tonight goes out with %s.[/color][/i]\n\n" % [CAMERA_RED.to_html(false), Text.esc(str(night_cut["words"]))])


## 3am, once the cut's picked: the next-episode teaser (rules/next_time.gd, ui/next_time_screen.gd),
## two or three clips of the cut and the narrator's line (the AI's, asked while the clips play,
## or the game's own), straight or bait (the PD's switch, or the writers'). Plays itself and
## never waits; a writers' cut with fewer than two moments said is topped up from the pins and the
## night's lines, so there's none only on a night with nothing said. Kept for the diary entry (tomorrow's "Previously on…" pays
## it off) and the night log (tomorrow's rating); counted, logged and in the transcript.
func play_next_time() -> void:
	var fill := WindDown.teaser_fill(([] if pd == null else pd.pins.duplicate()) + [night_quote.call()], night.said)  # (a writers' cut with few moments said: topped up)
	var made := NextTime.clips(night_cut, night.events.of_kind("big_moment"), fill)
	if made.is_empty():
		DebugLog.say("Edit", "3am: no next-episode teaser (nothing said to cut from)")
		return
	var dice := RandomNumberGenerator.new()
	dice.seed = hash("%s night %d teaser" % [Game.bar.get("id", ""), night.number])
	var decided := NextTime.decide(teaser_switch, dice.randf())
	var bait := bool(decided["bait"])
	for clip in made:
		clip["shown"] = NextTime.clip_words(str(clip["text"]), bait)
	var bar_name := str(Game.bar.get("name", ""))
	var fallback := NextTime.stitched_line(made, bait, bar_name, dice.randf())
	var shown := WindDown.with_faces(made, _clip_face)
	if films.call() != null:  # (each its real seconds, where the line's film is held: Stage 4's videos)
		for clip in shown:
			var held: Dictionary = films.call().film(str(clip["speaker"]), str(clip["text"]))
			if not held.is_empty():
				clip["film"] = held
	var screen := NextTimeScreen.new()
	screen.time_scale = Hooks.next_time_scale if Hooks.next_time_scale >= 0.0 else scaled.call(1.0) / screen_speed.call()
	screen.sting = func(sound: String): ambience.cue(sound, 1.0, 0.0, "Next time")
	screens.add_child(screen)
	next_time_screen = screen
	_ask_next_time_line(made, bait, bar_name, screen)
	screen.play(shown, ShowSeasons.tag(night.show_place), bar_name, bait, fallback)
	await screen.finished
	if is_instance_valid(screen):
		screens.remove_child(screen)
		screen.queue_free()
	next_time_screen = null
	if is_closed.call():
		return
	next_time = {"clips": made.map(func(c): return {"speaker": str(c["speaker"]), "text": str(c["text"]), "shown": str(c["shown"]), "at": int(c["at"])}),
		"line": screen.line, "line_by": screen.line_by, "bait": bait, "by": str(decided["by"])}
	night.stats.next_time = {"bait": bait, "by": str(decided["by"]), "switch": teaser_switch, "clips": made.size(), "line_by": screen.line_by, "skipped": screen.skipped,
		"words": screen.line}
	DebugLog.say("Edit", "3am: the next-episode teaser, %s%s" % [NextTime.log_text(next_time), " (skipped)" if screen.skipped else ""])
	show_text.call("[i][color=#%s]🎬 Next time (%s): %s%s[/color][/i]\n\n" % [CAMERA_RED.to_html(false), NextTime.WORD, Text.esc(screen.line), " 🎣 (bait)" if bait else ""])


## The teaser's narrator line from the AI, while the clips play: handed to the screen if it's
## still up (it shows the game's own otherwise). Never awaited by the night.
func _ask_next_time_line(made: Array, bait: bool, bar_name: String, screen: NextTimeScreen) -> void:
	var facts := {"bar": bar_name, "bait": bait, "clips": made.map(func(c): return {"speaker": str(c["speaker"]), "text": str(c["text"]), "shown": str(c["shown"])})}
	var known: Array = made.map(func(c): return str(c["speaker"])) + [str(night.owner.get("name", "")), bar_name, str(cat.call().get("name", ""))]
	var reply: Dictionary = await night.ai.ask_json(Prompts.next_time_messages(facts), NextTime.validate_line.bind(known, Story.unknown_name), {"temperature": 0.9},
		{"purpose": "next_time", "facts": facts, "tries": 2})
	if reply.is_empty() or not is_instance_valid(screen) or night.ai.offline:  # (offline: the canned AI's is the game's own: the screen's fallback says so)
		return
	screen.set_line(str(reply.get("line", "")))


## Tonight's clips, one a pin kept (PinCut.clips: views from tonight's rating, on the night's own
## dice), for the 3am page and the viewers. Counted and logged.
func _make_clips(rating: float, rung: String) -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = hash("%s night %d clips" % [Game.bar.get("id", ""), night.number])
	night_clips = PinCut.clips(night_cut.get("pins", []), rating, rung, dice)
	night.stats.clips = night_clips.map(func(c): return {"speaker": str(c["speaker"]), "views": int(c["views"]), "why": str(c["why"]), "best": bool(c["best"])})
	for clip in night_clips:
		DebugLog.say("Edit", "a clip: %s «%s», %s (%s)%s" % [clip["speaker"], Text.shorten(str(clip["text"]), 50), PinCut.views_text(clip), PinCut.WHY[clip["why"]],
			", the most watched" if clip["best"] else ""])


## Someone's face for a clip: their calm portrait, or null.
func _clip_face(person_name: String) -> Variant:
	var face: Dictionary = tv_face.call(person_name, "calm")
	return face.get("texture", null)


## 3am: the owner writes tonight up in their diary (the AI, from the facts the game picks, or
## the game itself if it can't), shown as the end-of-night page and kept with the bar.
func write_diary() -> void:
	writing_up = true
	for button in summary_buttons:
		button.disabled = true
	var facts: Dictionary = diary_facts.call()
	diary_page.visible = true
	feed.show_posts([], "")  # (last night's come down: tonight's go up with the entry)
	clips_row.show_clips([], _clip_face)
	diary_page.show_writing(ShowSeasons.tag(night.show_place), night.day, night.weather, owner_display.call())
	var text := ""
	var by := "game"
	if Hooks.diaries:
		var reply: Dictionary = await night.ai.ask_json(Prompts.diary_messages(night.owner, facts), Story.validate_diary.bind(facts), {"temperature": 0.8},
			{"purpose": "diary", "facts": facts})
		if is_closed.call():
			return
		text = str(reply.get("entry", ""))
		by = "owner" if text != "" else "game"
	if text == "":
		text = Story.stitched_diary(facts)
	var turned: Dictionary = night.stats.story.get("weather_turn", {})  # (the weather turned in the night: both, bar/weather_turns.gd)
	var weather_words := night.weather if turned.is_empty() else "%s, then %s" % [turned["from"], turned["to"]]
	var entry := {"episode": night.number, "night": night.number, "day": night.day, "weather": weather_words,
		"text": text, "stamp": Story.diary_stamp(facts), "by": by, "facts": facts, "when": int(Time.get_unix_time_from_system()),
		"ratings": night_ratings.duplicate(true), "clips": night_clips.duplicate(true),
		"season": int(night.show_place["season"]), "season_episode": int(night.show_place["episode"]), "finale": bool(night.show_place["finale"])}
	_keep_faces(entry)
	_keep_films(entry)
	await _post_socials(entry)
	if is_closed.call():
		return
	await _viewers_comment(entry)
	if is_closed.call():
		return
	SaveStore.record_diary(Game.bar, entry)
	if bool(entry["finale"]):
		_thin_films(int(entry["season"]))
	if night.season_ended.is_empty():
		draft_titles.call(Game.bar["diary"][-1])  # (in the background: for the edit, next time)
	else:  # a finale: the season page comes next, and needs its title for the last row
		await draft_titles.call(Game.bar["diary"][-1])
		if is_closed.call():
			return
	Game.save()
	night.stats.story["diary_by"] = "ai" if by == "owner" else "game"
	night.stats.story["diary_stamp"] = str(entry["stamp"])
	_sounds_at_3am(entry)
	diary_page.show_entry(entry, "%s's diary" % night.owner["name"])
	feed.show_posts(entry.get("socials", []), str(Game.bar.get("id", "")), entry.get("viewers", {}))
	clips_row.show_clips(entry.get("clips", []), _clip_face, str(Game.bar.get("id", "")))
	sync_feed.call()
	show_text.call("[i][color=#%s]%s's diary, %s: %s[/color][/i]\n\n" % [MUTED.to_html(false), night.owner["name"], ShowSeasons.words(night.show_place), Text.esc(text)])
	if not entry.get("socials", []).is_empty():
		show_text.call("[i][color=#%s]On %s %s tonight: %s[/color][/i]\n\n" % [MUTED.to_html(false), Socials.APP, Socials.APP_ENGLISH,
			Text.esc(" · ".join(PackedStringArray(entry["socials"].map(func(post): return "%s %s %s" % [post["handle"], post["text"], " ".join(PackedStringArray(post["tags"]))]))))])
	var viewers: Dictionary = entry.get("viewers", {})
	if not (viewers.get("comments", []) as Array).is_empty():
		show_text.call("[i][color=#%s]Viewers, %s: %s[/color][/i]\n\n" % [MUTED.to_html(false), Text.esc(Viewers.title(viewers)),
			Text.esc(" · ".join(PackedStringArray(viewers["comments"].map(func(comment): return "%s: %s (%s)" % [comment["viewer"], comment["text"], Viewers.likes_text(viewers, comment)]))))])
	writing_up = false
	for button in summary_buttons:
		button.disabled = Game.autoplay != null  # (the crew open the next night, while they're running it)


## 3am, the diary page up: the ratings' drumroll and reveal (if it has them), then a blip for each
## post as it goes up and a tick for each viewer's comment (Ambience.screen; the page's own:
## its stamp and polaroids). Logged and counted with the rest.
func _sounds_at_3am(entry: Dictionary) -> void:
	var at := 0.0
	if not entry.get("ratings", {}).is_empty():
		ambience.cue("screen_drumroll", 1.0, 0.0, "the ratings coming")
		Ambience.screen("screen_reveal", "the ratings: %s" % Ladder.short(float(entry["ratings"].get("rating", 0.0)), show_rung.call()), 1.7)
		at = 2.4
	var posts: Array = entry.get("socials", [])
	for k in posts.size():
		Ambience.screen("screen_post", "a Dalbam post going up (%d of %d)" % [k + 1, posts.size()], at + 0.8 + k * 0.4)
	var comments: Array = entry.get("viewers", {}).get("comments", [])
	for k in mini(comments.size(), 8):  # (a tick for each, the first few)
		Ambience.screen("screen_comment", "a viewer's comment scrolling in", at + 1.0 + posts.size() * 0.4 + k * 0.18)


## 3am, before the diary page: a TV-style end card, the night's biggest moment again
## (Keepsakes.biggest_moment) with the Hangul it aired with, its face slapped on at the zoom's
## size over the whole window, under "오늘의 명장면" (captions_on_screen.gd end_card). No moment
## tonight, or no face for whoever it was about: no card. Counted and noted.
func end_card() -> void:
	var moment := Keepsakes.biggest_moment(night.events.timeline)
	if moment.is_empty():
		DebugLog.say("Keepsakes", "no end card: no big moment tonight")
		return
	var mood := str(moment.get("mood", ""))
	var face: Dictionary = tv_face.call(str(moment.get("who", "")), mood) if Captions.REACTIONS.has(mood) else {}
	if face.is_empty():
		night.stats.keepsakes["end_card_faceless"] = 1
		DebugLog.say("Keepsakes", "no end card: no face for %s (%s)" % [moment.get("who", "?"), mood])
		return
	face["node"] = null  # (the end card's: no clipart stuck on anyone on stage at closing)
	var data: Dictionary = Captions.REACTIONS[mood]
	var words := Captions.reaction_words(mood, str(moment.get("caption", "")))
	if str(moment.get("hangul", "")) != "":
		words["hangul"] = str(moment["hangul"])
	captions.end_card(words, str(data["icon"]), str(data["colour"]), str(data["sound"]), [face], Keepsakes.END_CARD_SECONDS)
	night.stats.keepsakes["end_card"] = "%s, %s (size %d)" % [face["name"], mood, int(moment.get("size", 0))]
	DebugLog.say("Keepsakes", "end card: %s's %s moment, size %d, «%s» (%s face)" % [face["name"], mood, int(moment.get("size", 0)), words["english"], face["how"]])


## The diary entry's faces: the polaroids (Keepsakes.polaroids: the biggest moment's, then a
## regular or whoever stayed longest) and everyone tonight's portrait and colours, so the
## diary book (and later "Previously on…") can show them after the night's gone. Counted and noted.
func _keep_faces(entry: Dictionary) -> void:
	var kept := WindDown.kept_faces(night.events.timeline, night.faces_kept, int(clock.call()), str(night.owner.get("name", "")))
	var faces: Dictionary = kept["faces"]
	var photos: Array = kept["photos"]
	entry["faces"] = faces
	entry["photos"] = photos
	night.stats.keepsakes["polaroids"] = photos.size()
	night.stats.keepsakes["faces_kept"] = faces.size()
	DebugLog.say("Keepsakes", "polaroids: %s; %d faces kept with the entry" % [", ".join(PackedStringArray(photos.map(func(p): return "%s (%s)" % [p["name"], p["mood"]]))) if not photos.is_empty() else "none", faces.size()])


## 3am: the customers post about their night (Socials.pick, from tonight's events), the AI writing
## the words, one call for all of them, each in its poster's voice (_write_socials: the game's own
## where it's offline or its words fail the check); each checked again (Socials.check: one that
## fails isn't posted); the snapshots of the ones picked (bar/snapshots.gd) kept beside the bar's
## save, named in the posts; a picture that wasn't taken is drawn. Kept with the entry, counted, logged.
func _post_socials(entry: Dictionary) -> void:
	var posts_dice := RandomNumberGenerator.new()
	posts_dice.seed = hash("%s night %d posts" % [Game.bar.get("id", ""), night.number])
	var faces: Dictionary = entry.get("faces", {})
	var posts := Socials.pick(night.events.timeline, {"owner": str(night.owner.get("name", "")), "cat": str(cat.call().get("name", "")), "faces": faces,
		"taken_cards": WindDown.taken_cards(night.stats.plants()), "seats": NightRules.SEATS}, posts_dice)
	var served := Socials.served_tonight(night.events.timeline, WindDown.still_in(guests.call()))
	var posters := WindDown.posters(faces, night.events.timeline)
	var facts := {"posters": posters, "served": served, "known": posters + [str(night.owner.get("name", "")), str(cat.call().get("name", ""))]}
	var counts := {"posts": 0, "pictures": 0, "drawn": 0, "text": 0, "dropped": 0, "viewer_comments": 0, "picked": posts.size(),
		"words_ai": 0, "words_game": 0, "ai_turned_down": 0, "tags_from_words": 0}
	await _write_socials(posts, facts, counts)
	if is_closed.call():
		return
	var kept := WindDown.kept_posts(posts, facts, counts, _keep_snapshot)
	if snaps.call() != null:
		counts["snapshots"] = snaps.call().counts.duplicate()
	entry["socials"] = kept
	night.stats.socials = counts
	if kept.is_empty():
		DebugLog.say("Socials", "a quiet feed tonight: no posts (%d picked, %d not posted)" % [posts.size(), int(counts["dropped"])])


## Tonight's films kept with the bar (Stage 4's videos, rules/films.gd): each clip's (its pin's
## line), and for tomorrow's "Previously on…" the teaser's (the cut's moments: entry "films", each
## with who it's about); none twice, up to Films.MOST_KEPT (the posts' are kept with them, after).
func _keep_films(entry: Dictionary) -> void:
	if films.call() == null:
		return
	var kept := {}
	var keep_one := func(speaker: String, text: String) -> Dictionary:
		var key := Films.key(speaker, text)
		if not kept.has(key) and kept.size() < Films.MOST_KEPT:
			kept[key] = films.call().keep(key, "night%d_film%d" % [night.number, kept.size()])
		return kept.get(key, {})
	for clip in entry.get("clips", []):
		var film: Dictionary = keep_one.call(str(clip.get("speaker", "")), str(clip.get("text", "")))
		if not film.is_empty():
			clip["film"] = film
	var recap: Array = []
	for clip in next_time.get("clips", []):
		var film: Dictionary = keep_one.call(str(clip.get("speaker", "")), str(clip.get("text", "")))
		if not film.is_empty():
			recap.append(film)
	entry["films"] = recap


## A season's ended (3am after its finale): its films thinned to its best (Films.season_keeps),
## the rest let go from the diary and the bar's pictures. Counted, logged.
func _thin_films(season: int) -> void:
	var entries: Array = Game.bar.get("diary", []).filter(func(e): return int(e.get("season", 1)) == season)
	var keep := Films.season_keeps(entries)
	var gone := 0
	for entry in entries:
		for file in Films.thinned(entry, keep):
			SaveStore.delete_picture(str(Game.bar.get("id", "")), str(file))
			SaveStore.delete_picture(str(Game.bar.get("id", "")), Films.sound_file(str(file)))  # (its sound with it, if it had any)
			gone += 1
	night.stats.films["thinned"] = gone
	DebugLog.say("Films", "season %d ended: %d films kept (the finale's and the most watched), %d let go" % [season, keep.size(), gone])


## A post's snapshot kept beside the bar's save (the kept-th tonight): its file, or "" (none taken).
func _keep_snapshot(post: Dictionary, kept: int) -> String:
	if films.call() != null and str(post.get("snap", "")) != "":  # (its seconds up to the snapshot, as a reel: Stage 4's videos)
		var film: Dictionary = films.call().keep("snap:" + str(post["snap"]), "night%d_reel%d" % [night.number, kept])
		if not film.is_empty():
			post["film"] = film
	var image: Image = snaps.call().shots.get(str(post["snap"])) if snaps.call() != null else null
	if image == null:
		return ""
	var file := "night%d_%d.png" % [night.number, kept]
	if SaveStore.save_picture(str(Game.bar.get("id", "")), file, image) == OK:
		return file
	DebugLog.say("Socials", "couldn't keep the snapshot %s (as %s)" % [post["snap"], file])
	return ""


## The posts' words: the AI's, one call for them all (Prompts.socials_messages), each in its
## poster's voice and checked (Socials.validate_reply); offline, or where a post's words were
## turned down, the game's own (as Socials.pick stitched them; offline, the canned AI answers
## with the same templates). Each post's "by" says whose: "ai", or "game" (offline counts as the game's).
func _write_socials(posts: Array, facts: Dictionary, counts: Dictionary) -> void:
	var words := {}
	var by := "ai"
	if Hooks.socials and not posts.is_empty():
		var ai_facts := Socials.ai_facts(posts, {"owner": str(night.owner.get("name", "")), "cat": str(cat.call().get("name", "")),
			"weather": night.weather, "voices": night.voices_tonight})
		var reply: Dictionary = await night.ai.ask_json(Prompts.socials_messages(ai_facts), Socials.validate_reply.bind(posts, facts), {"temperature": 0.9},
			{"purpose": "socials", "facts": ai_facts, "tries": 2})
		if is_closed.call():
			return
		words = reply.get("words", {})
		by = "game" if night.ai.offline else "ai"  # (offline: the canned AI's words are the game's own)
		for why in reply.get("turned_down", []):
			DebugLog.say("Socials", "the AI's words turned down, the game's instead: %s" % why)
		counts["ai_turned_down"] = (reply.get("turned_down", []) as Array).size() if not reply.is_empty() else posts.size()
		for whose in reply.get("tags_from_words", []):
			DebugLog.say("Socials", "hashtags taken out of the AI's words (on the list: in the tags, once): %s" % whose)
		counts["tags_from_words"] = (reply.get("tags_from_words", []) as Array).size()
		if reply.is_empty():
			DebugLog.say("Socials", "the AI's posts couldn't be used (%s): the game's own words" % night.ai.last_error)
	WindDown.put_words(posts, words, by, counts)
	DebugLog.say("Socials", "words: the AI's %d, the game's %d%s" % [int(counts["words_ai"]), int(counts["words_game"]),
		" (offline)" if night.ai.offline else ("" if Hooks.socials else " (the AI's posts are off)")])


## 3am, after the posts: viewers comment on tonight's episode, where the show's rung has them
## (Viewers.pick: what about, how many, and their hearts, likes or recommends, all from the
## night's score), the AI writing the words in one call (Viewers.validate_reply checks each one;
## offline, or turned down, the game's own); each checked again (one that fails isn't shown).
## Kept with the entry ("viewers"), counted, logged. They talk about the ratings, never change them.
func _viewers_comment(entry: Dictionary) -> void:
	var ratings: Dictionary = entry.get("ratings", {})
	if ratings.is_empty():
		return
	var dice := RandomNumberGenerator.new()
	dice.seed = hash("%s night %d viewers" % [Game.bar.get("id", ""), night.number])
	var info := {"rung": str(ratings.get("rung", show_rung.call())), "score": float(ratings.get("rating", 0.0)), "record": bool(ratings.get("record", false)),
		"owner": str(night.owner.get("name", "")), "cat": str(cat.call().get("name", "")), "taken_cards": WindDown.taken_cards(night.stats.plants()), "clip": PinCut.best(entry.get("clips", []))}
	if not night.requests_followed.is_empty():  # (the first followed tonight: whoever asked cheers)
		info["request"] = {"viewer": str(night.requests_followed[0]["viewer"]), "who": str(night.requests_followed[0]["who"]), "cheer": Leads.cheer(night.requests_followed[0], dice)}
	var board := Viewers.pick(night.events.timeline, info, dice)
	var facts := Viewers.check_facts(night.events.timeline, info, Socials.served_tonight(night.events.timeline, WindDown.still_in(guests.call())))
	var counts := {"words_ai": 0, "words_game": 0, "ai_turned_down": 0, "dropped": 0}
	var words := {}
	var by := "game"
	if Hooks.viewers and not board["comments"].is_empty():
		var ai_facts := Viewers.ai_facts(board, info)
		var reply: Dictionary = await night.ai.ask_json(Prompts.viewers_messages(ai_facts), Viewers.validate_reply.bind(board["comments"], facts), {"temperature": 0.9},
			{"purpose": "viewers", "facts": ai_facts, "tries": 2})
		if is_closed.call():
			return
		words = reply.get("words", {})
		by = "game" if night.ai.offline else "ai"  # (offline: the canned AI's words are the game's own)
		for why in reply.get("turned_down", []):
			DebugLog.say("Viewers", "the AI's comment turned down, the game's instead: %s" % why)
		counts["ai_turned_down"] = (reply.get("turned_down", []) as Array).size() if not reply.is_empty() else board["comments"].size()
		if reply.is_empty():
			DebugLog.say("Viewers", "the AI's comments couldn't be used (%s): the game's own words" % night.ai.last_error)
	var kept := WindDown.kept_comments(board, words, by, facts, counts, night.baited_last, dice.randf())  # (last night's bait teaser: someone calls it out)
	board["comments"] = kept
	entry["viewers"] = board
	night.stats.socials["viewer_comments"] = kept.size()
	for key in counts:
		night.stats.socials["viewer_" + str(key)] = counts[key]
	DebugLog.say("Viewers", "%d on %s's %s (%s, tonight's figure %s); words: the AI's %d, the game's %d%s" % [kept.size(), Ladder.rung(str(board["rung"]))["name"],
		Viewers.place_of(str(board["rung"]))["english"], board["crowd"], board["figure"], int(counts["words_ai"]), int(counts["words_game"]),
		" (offline)" if night.ai.offline else ("" if Hooks.viewers else " (the AI's comments are off)")])
