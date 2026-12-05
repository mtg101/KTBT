extends VBoxContainer
## The PD's soundboard (효과음, hyogwaeum: sound effects) on the desk, in the Monitor column under
## the BGM picks (bar/bgm_desk.gd): a button for each of K-TV's effects in SoundCues.SOUNDBOARD
## (the crow's 까악 for an awkward silence, 딩동댕's ding, 띠용's spring, 띠로리's sad trombone), fired over
## the moment as an Effects cue (Ambience.cue: the tent and music dip under it). Nothing pauses.
## Now and then (NOTICE_CHANCE) the counter hears it: the next line in the tent is given the
## moment (Night.crew_sound_moment, used once by bar/conversation.gd, gone after NOTICE_SECONDS),
## and the same for a BGM pick (notice_tune). Every press logged ("Sound") and counted in the
## night's sound counts ("soundboard": NightStats.soundboard_text).
## Q, W, E and R play the four in order (KEYS: by_key, from visit.gd's keys; 29 Nov, beside 1/2/3
## for the edit), shown on the buttons and their hovers, counted as "keys".

const Text = preload("res://scripts/rules/text.gd")
const Glossary = preload("res://scripts/rules/glossary.gd")
const Tunes = preload("res://scripts/sound/tunes.gd")
const Night = preload("res://scripts/bar/night.gd")
const DebugLog = preload("res://scripts/debug_log.gd")
const HoverButton = preload("res://scripts/ui/hover_button.gd")
const Ktv = preload("res://scripts/ui/ktv_style.gd")

## The block's heading's hover.
const MEANS := "효과음 (hyogwaeum): sound effects. Fire one of K-TV's effects over what's happening now: the tent and the music dip under it. Now and then someone at the counter hears it, and plays along."
const CREW_HAS_IT := "The crew are at the desk (Let the crew run it): stop them from the menu to play it yourself."
## All four in English, so anyone can read them (3 Dec: two were in Hangul, two in English); the
## Hangul K-TV writes them in heads each one's hover (ABOUT).
const LABELS := {"tv_caw": "Crow caw", "ding": "Ding!", "boing": "Boing", "tv_trombone": "Sad trombone"}
const ABOUT := {
	"tv_caw": "까악 까악 (kkaak kkaak): a crow cawing, K-TV's sound for an awkward silence.",
	"ding": "딩동댕 (dingdongdaeng): the quiz show's right-answer chime, for a good point or a light coming on.",
	"boing": "띠용 (ttiyong): a spring twanged, for a surprise or a joke landing.",
	"tv_trombone": "띠로리 (ttirori): the sad trombone (wah wah wahhh), for a flop or a let-down.",
}
## What the counter hears, in the moment the AI's given (English only: it's a direction).
const HEARD := {
	"tv_caw": "a crow cawing, the TV's sound for an awkward silence",
	"ding": "a bright ding, as if someone just got something right",
	"boing": "a cartoon spring's boing",
	"tv_trombone": "a sad trombone's wah-wah-wahhh",
}
const SOUND_MOMENT := "The show's crew have just played a sound effect over the moment, loud enough to hear at the counter: %s. They notice, and might call it out or play along."
const TUNE_MOMENT := "The show's crew have just put music on over the moment, loud enough to hear at the counter: %s (%s). They notice, and might call it out or play along."
const NOTICE_CHANCE := 0.35  # how often the counter hears a press (or a BGM pick)
const NOTICE_SECONDS := 20.0  # real seconds it's still "just played" for the next line
const WHY := "the PD's soundboard"
const KEYS := [KEY_Q, KEY_W, KEY_E, KEY_R]  # the soundboard's sounds, in order, by key

var ambience: Ambience  # where the effects play (the scene's)
var night: Night  # tonight: the counter's moment goes in it (null: nobody notices)
var crew_running := false  # the crew have the desk: a click does nothing
var notice_chance := NOTICE_CHANCE  # (the tests set it)
var dice := RandomNumberGenerator.new()
var heading: RichTextLabel
var buttons: GridContainer  # two by two, beside the pins
var hover_seen: Callable  # (what): a hover card opened ("sfx": NightStats.desk_hovered)


func setup(player: Ambience, tonight: Night = null) -> void:
	ambience = player
	night = tonight
	dice.randomize()
	name = "PdSoundboard"
	add_theme_constant_override("separation", 6)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	heading = RichTextLabel.new()
	heading.name = "PdSoundboardHeading"
	heading.bbcode_enabled = true
	heading.fit_content = true
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.add_theme_font_size_override("normal_font_size", 16)
	heading.add_theme_font_size_override("bold_font_size", 16)
	heading.text = Glossary.explain_hangul("[b]%s[/b]  [color=#%s]sound effects[/color]" % [Text.hint(MEANS, "효과음"), Ktv.MUTED.to_html(false)])  # (the English too, in the desk's muted ink)
	add_child(heading)
	buttons = GridContainer.new()
	buttons.name = "PdSoundboardButtons"
	buttons.columns = 2
	buttons.add_theme_constant_override("h_separation", 6)
	buttons.add_theme_constant_override("v_separation", 6)
	buttons.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(buttons)
	for sound in SoundCues.SOUNDBOARD:
		var button := HoverButton.new()
		button.name = "Sfx_" + str(sound)
		button.focus_mode = Control.FOCUS_NONE
		button.clip_text = true
		button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.add_theme_font_size_override("font_size", 15)
		button.shown.connect(func(): if hover_seen.is_valid(): hover_seen.call("sfx"))
		button.text = "%s · %s" % [key_name(SoundCues.SOUNDBOARD.find(sound)), LABELS.get(sound, sound)]
		button.pressed.connect(func(): fire(str(sound)))
		buttons.add_child(button)
	refresh()


## Something put at the right of the heading's row (the desk's ▶ 리플레이: bar/replays.gd).
func add_beside_heading(control: Control) -> void:
	var row := HBoxContainer.new()
	row.name = "PdSoundboardHeadingRow"
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(row)
	move_child(row, heading.get_index())
	remove_child(heading)
	row.add_child(heading)
	row.add_child(control)


## The buttons as they are now: greyed out while the crew have the desk, each hover saying what it is.
func refresh() -> void:
	if buttons == null:
		return
	for button in buttons.get_children():
		var sound := str(button.name).trim_prefix("Sfx_")
		(button as Button).disabled = crew_running
		(button as HoverButton).set_card({"title": str(ABOUT.get(sound, sound)).get_slice(": ", 0), "subtitle": str(ABOUT.get(sound, sound)).trim_prefix(str(ABOUT.get(sound, sound)).get_slice(": ", 0) + ": "), "stripe": "yellow",
			"note": "Click, or press %s, to play it over what's happening now." % key_name(SoundCues.SOUNDBOARD.find(sound)) + ("\n" + CREW_HAS_IT if crew_running else "")})


## The key that plays the k'th sound ("Q"; "" past the keys).
static func key_name(k: int) -> String:
	return OS.get_keycode_string(KEYS[k]) if k >= 0 and k < KEYS.size() else ""


## A key pressed at the desk: its sound if it's one of KEYS (true if it was one, played or not,
## so the key's used up).
func by_key(keycode: int) -> bool:
	var k := KEYS.find(keycode)
	if k == -1 or k >= SoundCues.SOUNDBOARD.size():
		return false
	fire(str(SoundCues.SOUNDBOARD[k]), "pd", "key")
	return true


## The PD (or the crew: by "crew") fires an effect over the moment. False if it can't go: the
## crew have the desk (a player's click), it isn't on the soundboard, or the mix dropped it (a
## bigger sound playing, or it only just played). Logged and counted; now and then heard.
func fire(sound: String, by: String = "pd", how: String = "click") -> bool:
	var who := ("the crew" if by == "crew" else "the PD") + (" (key %s)" % key_name(SoundCues.SOUNDBOARD.find(sound)) if how == "key" else "")
	if crew_running and by != "crew":
		DebugLog.say("Sound", "Soundboard: %s not played (the crew have the desk%s)" % [sound, ", key " + key_name(SoundCues.SOUNDBOARD.find(sound)) if how == "key" else ""])
		return false
	if not SoundCues.SOUNDBOARD.has(sound):
		DebugLog.say("Sound", "Soundboard: no such sound %s" % sound)
		return false
	ambience.cue(sound, 1.0, 0.0, WHY if by != "crew" else "the crew's soundboard")
	if ambience.last_dropped:
		_count("dropped")
		DebugLog.say("Sound", "Soundboard: %s fired %s, but the mix dropped it" % [who, sound])
		return false
	var board := counts()
	for key in [["by", by], ["sounds", sound]]:
		var tally: Dictionary = board.get(key[0], {})
		tally[key[1]] = int(tally.get(key[1], 0)) + 1
		board[key[0]] = tally
	if how == "key":
		_count("keys")
	DebugLog.say("Sound", "Soundboard: %s fired %s" % [who, sound])
	_notice(SOUND_MOMENT % HEARD.get(sound, sound), sound)
	return true


## A BGM pick (bar/bgm_desk.gd's picked): now and then the counter hears that too.
func notice_tune(tune: String, _by: String = "pd") -> void:
	if Tunes.TUNES.has(tune):
		_notice(TUNE_MOMENT % [Tunes.TUNES[tune]["title"], Tunes.TUNES[tune]["mood"]], tune)


## Tonight's soundboard counts (in the night's sound counts, so they're in tonight's stats).
func counts() -> Dictionary:
	if not ambience.counts.has("soundboard"):
		ambience.counts["soundboard"] = {}
	return ambience.counts["soundboard"]


## Whether the counter hears it (a roll under notice_chance): the next line's moment if so.
func _notice(moment: String, what: String) -> void:
	if night == null or dice.randf() >= notice_chance:
		return
	night.crew_sound_moment = moment
	night.crew_sound_until = Time.get_ticks_msec() + int(NOTICE_SECONDS * 1000.0)
	_count("heard")
	DebugLog.say("Sound", "Soundboard: the counter heard %s (the next line's given it)" % what)


func _count(what: String) -> void:
	var board := counts()
	board[what] = int(board.get(what, 0)) + 1
