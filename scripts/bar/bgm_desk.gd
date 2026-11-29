extends VBoxContainer
## The PD's BGM 선곡 (picking the music) on the desk, in the Monitor column: a button for each
## of the desk's tunes (sound/tunes.gd), grouped by mood (Tunes.moods()), to put under what's
## happening now (sad piano under a confession, a comic tune under the cat's theft). A pick
## fades the night's music down and plays over it (Music.over), handing back when it's done;
## "back to the night's music" stops it sooner. The tunes are made ahead on the worker thread
## (Music.make_ahead): one that isn't made yet is greyed out, never made on the spot (a long
## one froze the night for seconds). Nothing here pauses the night. Every pick and stop is
## logged ("Music") and counted in Music's counts ("picks": NightStats.bgm_text).

const Tunes = preload("res://scripts/sound/tunes.gd")
const Text = preload("res://scripts/rules/text.gd")
const Glossary = preload("res://scripts/rules/glossary.gd")
const Ktv = preload("res://scripts/ui/ktv_style.gd")
const DebugLog = preload("res://scripts/debug_log.gd")
const HoverButton = preload("res://scripts/ui/hover_button.gd")

## A tune's gone under the moment (by: "pd" or "crew"): the soundboard hears of it (now and then the counter notices).
signal picked(tune: String, by: String)

## The block's heading's hover.
const MEANS := "BGM 선곡 (seongok): picking the music. Put a tune under what's happening now: the night's music fades down, the tune plays over the moment, and the night's music comes back when it's done. Nothing pauses."
const CREW_HAS_IT := "The crew are at the desk (Let the crew run it): stop them from the menu to play it yourself."
const WHY := {"pd": "the PD's pick", "crew": "the crew's pick"}  # (what brought it in, for Music.over's log)
const REFRESH_SECONDS := 0.25  # how often the buttons catch up (a tune made, one done)
const COLUMNS := 8  # the picks across the desk's bottom, eight to a row, always in the same places

var music: Music  # the night's music (Game.music)
var crew_running := false  # the crew have the desk: a click does nothing
var heading: RichTextLabel
var buttons: GridContainer
var hover_seen: Callable  # (what): a hover card opened ("bgm": NightStats.desk_hovered)
var stop_button: HoverButton
var _since := 0.0


## player: the night's music, which the picks go over.
func setup(player: Music) -> void:
	music = player
	name = "PdBgm"
	add_theme_constant_override("separation", 6)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	heading = RichTextLabel.new()
	heading.name = "PdBgmHeading"
	heading.bbcode_enabled = true
	heading.fit_content = true
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.add_theme_font_size_override("normal_font_size", 16)
	heading.add_theme_font_size_override("bold_font_size", 16)
	add_child(heading)
	buttons = GridContainer.new()
	buttons.name = "PdBgmTunes"
	buttons.columns = COLUMNS
	buttons.add_theme_constant_override("h_separation", 5)
	buttons.add_theme_constant_override("v_separation", 5)
	buttons.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(buttons)
	stop_button = _button("PdBgmStop", "■ night")  # (first, always there: greyed out while the night's music is on)
	stop_button.pressed.connect(func(): stop())
	buttons.add_child(stop_button)
	for tune in order():
		var button := _button("Bgm_" + str(tune), "")
		button.pressed.connect(func(): pick(str(tune)))
		buttons.add_child(button)
	refresh()


func _process(delta: float) -> void:
	_since += delta
	if _since >= REFRESH_SECONDS:
		_since = 0.0
		refresh()


## The desk's tunes in the order they're shown: by mood (Tunes.moods(), sorted), then each
## mood's tunes by name.
static func order() -> Array:
	var all := []
	for mood in Tunes.moods():
		var these := Tunes.by_mood(str(mood))
		these.sort()
		all.append_array(these)
	return all


## One of the grid's buttons: as wide as the others, one line, a hover card.
func _button(called: String, words: String) -> HoverButton:
	var button := HoverButton.new()
	button.name = called
	button.text = words
	button.focus_mode = Control.FOCUS_NONE
	button.clip_text = true
	button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_font_size_override("font_size", 14)
	button.shown.connect(func(): if hover_seen.is_valid(): hover_seen.call("bgm"))
	return button


## A tune's button: its mood, and its title too when its mood has more than one.
static func label_for(tune: String) -> String:
	var mood := str(Tunes.TUNES[tune]["mood"])
	return mood if Tunes.by_mood(mood).size() == 1 else "%s: %s" % [mood, Tunes.TUNES[tune]["title"]]


## The heading, and each button as it is now: ▶ on the one playing, greyed out while it's
## still being made (or the crew have the desk), its hover saying what it is.
func refresh() -> void:
	if heading == null or music == null:
		return
	var playing := music.over_tune
	var now_text := "[color=#%s]▶ %s[/color]" % [Ktv.PINK.to_html(false), _esc(Tunes.TUNES[playing]["title"])] if Tunes.TUNES.has(playing) else "[color=#%s]the night's music[/color]" % Ktv.MUTED.to_html(false)
	heading.text = Glossary.explain_hangul("[b]%s[/b]  %s" % [Text.hint(MEANS, "BGM 선곡"), now_text])
	var making := 0
	for button in buttons.get_children():
		if button == stop_button:
			continue
		var tune := str(button.name).trim_prefix("Bgm_")
		var made := Music.is_ready(tune)
		if not made:
			making += 1
		(button as Button).text = ("▶ " if tune == playing else "") + label_for(tune)
		(button as Button).disabled = not made or crew_running
		var note := ""
		if tune == playing:
			note = "Playing now (%s)." % (music.over_why if music.over_why != "" else "over the night")
		elif not made:
			note = "Still being made: ready in a moment."
		else:
			note = "Click to play it under what's happening now (%ds): the night's music comes back after." % roundi(Tunes.seconds_of(tune))
		if crew_running:
			note += "\n" + CREW_HAS_IT
		(button as HoverButton).set_card({"title": str(Tunes.TUNES[tune]["title"]), "subtitle": str(Tunes.TUNES[tune]["about"]), "stripe": "pink",
			"rows": [["Mood", str(Tunes.TUNES[tune]["mood"])], ["Length", "%ds" % roundi(Tunes.seconds_of(tune))]], "note": note})
	stop_button.disabled = playing == "" or crew_running
	stop_button.set_card({"title": "■ Back to the night's music", "stripe": "pink",
		"subtitle": ("Stop %s now: the night's music fades back in." % Tunes.TUNES[playing]["title"]) if Tunes.TUNES.has(playing) else "The night's own music is on: pick a tune to put one under the moment.",
		"note": CREW_HAS_IT if crew_running else ""})
	set_meta("making", making)  # (tunes still being made: for the tests)


## The PD (or the crew: by "crew") puts a tune under the moment. False if it can't go: the
## crew have the desk (a player's click), it isn't made yet, or it's already playing. Logged and
## counted (Music.counts["picks"]: by who, tune and mood).
func pick(tune: String, by: String = "pd") -> bool:
	var who := "the crew" if by == "crew" else "the PD"
	if crew_running and by != "crew":
		DebugLog.say("Music", "BGM 선곡: %s not picked (the crew have the desk)" % tune)
		return false
	if not Tunes.TUNES.has(tune):
		DebugLog.say("Music", "BGM 선곡: no such tune %s" % tune)
		return false
	if not Music.is_ready(tune):
		DebugLog.say("Music", "BGM 선곡: %s not picked (still being made)" % tune)
		_count("not_ready")
		return false
	var cutting := music.over_tune
	if not music.over(tune, str(WHY.get(by, WHY["pd"])), Music.PICK_BOOST):
		return false
	var picks: Dictionary = music.counts.get("picks", {})
	for key in [["by", by], ["tunes", tune], ["moods", str(Tunes.TUNES[tune]["mood"])]]:
		var tally: Dictionary = picks.get(key[0], {})
		tally[key[1]] = int(tally.get(key[1], 0)) + 1
		picks[key[0]] = tally
	music.counts["picks"] = picks
	DebugLog.say("Music", "BGM 선곡: %s picked %s (%s)%s" % [who, tune, Tunes.TUNES[tune]["mood"], (", over %s" % cutting) if cutting != "" else ""])
	refresh()
	picked.emit(tune, by)
	return true


## The night's music back now (the stop button): logged and counted.
func stop(by: String = "pd") -> void:
	if music == null or music.over_tune == "" or (crew_running and by != "crew"):
		return
	var tune := music.over_tune
	music.back("%s stopped it" % ("the crew" if by == "crew" else "the PD"))
	_count("stopped")
	DebugLog.say("Music", "BGM 선곡: %s stopped %s early" % ["the crew" if by == "crew" else "the PD", tune])
	refresh()


func _count(what: String) -> void:
	var picks: Dictionary = music.counts.get("picks", {})
	picks[what] = int(picks.get(what, 0)) + 1
	music.counts["picks"] = picks


static func _esc(value: Variant) -> String:
	return str(value).replace("[", "[lb]")
