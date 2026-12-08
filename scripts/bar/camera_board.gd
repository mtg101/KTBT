extends VBoxContainer
## The PD's camera board (카메라, kamera: the camera) on the desk, beside the soundboard and made
## like it (8 Dec, the user: the replay moved down from the top bar, "sfx and vfx panels should
## look similar": docs/mockups/desk-camera.html): a button for each of the camera's tricks the PD
## can call (Replays.DESK_TROPES: the replay, a freeze, the triple, the reaction box, the pupil
## earthquake), played on whoever the camera's on by bar/replays.gd (desk_press), the night held
## while it's on TV. After any of them, all wait a minute (Replays.DESK_WAIT), the heading
## counting it down. A trick that can't go now is greyed, its hover saying why (the pupil
## earthquake needs the owner's face; the reaction, someone they've been talking with).
## A, S, D, F and G call them in order (KEYS: by_key, from visit.gd's keys, as the soundboard's
## Q W E R above them), counted as "keys". Its timer also lets the crew's PD call one now and then.

const Text = preload("res://scripts/rules/text.gd")
const Glossary = preload("res://scripts/rules/glossary.gd")
const Replays = preload("res://scripts/rules/replays.gd")
const ReplaysPart = preload("res://scripts/bar/replays.gd")
const DebugLog = preload("res://scripts/debug_log.gd")
const HoverButton = preload("res://scripts/ui/hover_button.gd")
const Ktv = preload("res://scripts/ui/ktv_style.gd")

## The block's heading's hover.
const MEANS := "카메라 (kamera): the camera. Korean TV's camera tricks, on whoever the camera's on: the last few seconds played again on TV, with the night held while it plays. After any of them, a minute before the next."
const CREW_HAS_IT := "The crew are at the desk (Let the crew run it): stop them from the menu to call one yourself."
const KEYS := [KEY_A, KEY_S, KEY_D, KEY_F, KEY_G]  # the tricks, in order (Replays.DESK_TROPES), by key
## What each does, on its hover (the trope's own Hangul and meaning are Replays.TROPES').
const DOES := {
	"replay": "The last 4 seconds again, slowed and closer.",
	"freeze": "The last 2 seconds, slowed to the moment and frozen there, 정지 (jeongji: stopped) stamped on it.",
	"triple": "The last second three times, closer each time, a caption louder each time.",
	"reaction": "The last 3 seconds again, with the face of whoever they've been talking with in a box in the corner.",
	"pupil": "A crash zoom to the owner's eyes, shaking: only the owner's face is to the camera (the customers have their backs to it).",
}

var replays: ReplaysPart  # what plays them (the scene's)
var crew_running := false  # the crew have the desk: a click does nothing
var heading: RichTextLabel
var buttons: GridContainer  # three to a row, beside the soundboard's two by two
var hover_seen: Callable  # (what): a hover card opened ("vfx": NightStats.desk_hovered)
var keys_used := 0  # tonight's calls by key (in the replays' counts as "keys" too)


func setup(part: ReplaysPart) -> void:
	replays = part
	name = "PdCameraBoard"
	add_theme_constant_override("separation", 6)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	heading = RichTextLabel.new()
	heading.name = "PdCameraBoardHeading"
	heading.bbcode_enabled = true
	heading.fit_content = true
	heading.autowrap_mode = TextServer.AUTOWRAP_OFF
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.add_theme_font_size_override("normal_font_size", 16)
	heading.add_theme_font_size_override("bold_font_size", 16)
	add_child(heading)
	buttons = GridContainer.new()
	buttons.name = "PdCameraBoardButtons"
	buttons.columns = 3
	buttons.add_theme_constant_override("h_separation", 6)
	buttons.add_theme_constant_override("v_separation", 6)
	buttons.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(buttons)
	for trope in Replays.DESK_TROPES:
		var button := HoverButton.new()
		button.name = "Vfx_" + str(trope)
		button.focus_mode = Control.FOCUS_NONE
		button.clip_text = true
		button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.add_theme_font_size_override("font_size", 15)
		button.shown.connect(func(): if hover_seen.is_valid(): hover_seen.call("vfx"))
		button.text = "%s · %s" % [key_name(Replays.DESK_TROPES.find(trope)), Replays.DESK_LABELS[trope]]
		button.pressed.connect(func(): call_trope(str(trope)))
		buttons.add_child(button)
	var timer := Timer.new()  # (each second: the wait counting down, and the crew's calls)
	timer.name = "PdCameraBoardTimer"
	timer.wait_time = 1.0
	timer.autostart = true
	timer.timeout.connect(_tick)
	add_child(timer)
	refresh()


func _tick() -> void:
	if replays != null:
		replays.tick()
	refresh()


## The heading and the buttons as they are now: greyed while it waits (the heading counting down),
## while one's on TV, while the crew have the desk, or (one by one) while it can't go on whoever
## the camera's on; each hover saying what it is and why not.
func refresh() -> void:
	if buttons == null or replays == null:
		return
	var wait := replays.wait_left()
	var muted := Ktv.MUTED.to_html(false)
	heading.text = Glossary.explain_hangul("[b]%s[/b]  [color=#%s]camera%s[/color]" % [Text.hint(MEANS, "카메라"), muted,
		(" · ready in %d:%02d" % [floori(wait / 60.0), wait % 60]) if wait > 0 else ""])
	for button in buttons.get_children():
		var trope := str(button.name).trim_prefix("Vfx_")
		var refusal := replays.desk_refusal(trope, "crew" if crew_running else "pd")
		(button as Button).disabled = refusal != "" or crew_running
		(button as HoverButton).set_card(card(trope, refusal, wait))


## A trick's hover card: its Hangul and what it means, what it does, and why it can't go now.
func card(trope: String, refusal: String, wait: int) -> Dictionary:
	var means := str(Replays.TROPES[trope]["means"])
	var k := Replays.DESK_TROPES.find(trope)
	var why_not := ""
	match refusal:
		"waiting":
			why_not = "Ready again in %d seconds (a minute after the last)." % wait
		"playing":
			why_not = "One's on TV now."
		"no_face":
			why_not = "Put the camera on the owner first: theirs is the only face it sees."
		"no_listener":
			why_not = "Nobody's been talking with them lately: there's no one for the box."
	if crew_running:
		why_not = CREW_HAS_IT
	return {"title": "%s · %s" % [means.get_slice(" (", 0), Replays.DESK_LABELS[trope]], "subtitle": means.trim_prefix(means.get_slice(": ", 0) + ": "), "stripe": "pink",
		"rows": [["Does", str(DOES.get(trope, ""))], ["On", "Whoever the camera's on (or whoever spoke last)."]],
		"note": why_not if why_not != "" else "Click, or press %s, to put it on TV. Then a minute before the next." % key_name(k)}


## The key that calls the k'th trick ("A"; "" past the keys).
static func key_name(k: int) -> String:
	return OS.get_keycode_string(KEYS[k]) if k >= 0 and k < KEYS.size() else ""


## A key pressed at the desk: its trick if it's one of KEYS (true if it was one, played or not, so
## the key's used up).
func by_key(keycode: int) -> bool:
	var k := KEYS.find(keycode)
	if k == -1 or k >= Replays.DESK_TROPES.size():
		return false
	call_trope(str(Replays.DESK_TROPES[k]), "key")
	return true


## The PD calls a trick (how: "click" or "key"). False if it didn't go (the crew have the desk, or
## replays.desk_press refused it: logged and counted there).
func call_trope(trope: String, how: String = "click") -> bool:
	if crew_running:
		DebugLog.say("Replay", "the desk's %s not called: the crew have the desk" % trope)
		return false
	if how == "key":
		keys_used += 1
		replays.night.stats.replays["keys"] = int(replays.night.stats.replays.get("keys", 0)) + 1
	var went := replays.desk_press("pd", trope)
	refresh()
	return went
