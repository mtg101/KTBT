extends RefCounted
## The menu's ⚙ Options, a piece of their own: the Screen group (Reading pauses, Bubbles, Captions)
## and the Sound group (the tent's sound, the Effects, the Voices and the Music, each with its slider; the Voice
## speed; Quiet in the background), built into whichever menu has them (the bar's, and in time the title's). Each
## change goes straight to the settings (settings.gd: kept, noted, counted and heard) and the sound
## buses, not through the tent's own Ambience, so it works with no tent open; the tent, the music
## and Game pick a change up by listening to the settings.

const Settings = preload("res://scripts/settings.gd")
const Text = preload("res://scripts/rules/text.gd")
const Ktv = preload("res://scripts/ui/ktv_style.gd")
const ContentSetting = preload("res://scripts/rules/content_setting.gd")
const DebugLog = preload("res://scripts/debug_log.gd")
const Babble = preload("res://scripts/sound/babble.gd")
const Voices = preload("res://scripts/rules/voices.gd")

const TIPS := {
	"screen/reading_pauses": "Wait after each line so there's time to read it. Off: lines come as fast as the AI writes them.",
	"screen/bubbles": "Speech bubbles over whoever's talking, with a line to who they're talking to.",
	"screen/captions": "Korean TV-style captions when something noteworthy happens.",
	"sound/on": "The tent's background sound: the street, the weather, the stove and the counter.",
	"sound/volume": "How loud the background sound is.",
	"effects/on": "The show's sounds: the TV captions' and reactions' stings, the PD's cards and the desk's clicks.",
	"effects/volume": "How loud the show's sounds are (the tent and the music dip under them).",
	"voices/on": "Everyone's lines heard as they're said, each in a voice of their own (with Reading pauses on, said in an AI voice; else babbled): the people on camera at full, everyone else turned down.",
	"voices/speed": "How fast the AI voices talk (with Reading pauses on), as a podcast app speeds up: 1.5x, uptempo, suits watching a bar.",
	"voices/volume": "How loud the voices are.",
	"music/on": "Arirang, now and then through the night.",
	"music/volume": "Arirang, now and then through the night (all the way down for none).",
	"sound/background_quiet": "Every sound goes quiet while you're in another window (watching something while the faces are made after closing), and comes back as soon as you click back in.",
}

## The tick boxes and sliders, by what they're for (the bar keeps some: the crew lock Reading
## pauses; the night asks Bubbles and Captions).
var reading: CheckBox
var bubbles: CheckBox
var captions: CheckBox
var sound: CheckBox
var effects: CheckBox
var voices: CheckBox
var music: CheckBox
var background: CheckBox
var sound_volume: HSlider
var effects_volume: HSlider
var voices_volume: HSlider
var music_volume: HSlider
var voice_speed: OptionButton  # the AI voices' speed (Voices.VOICE_SPEEDS)
var content: OptionButton  # the open bar's content setting (The show: only with a bar open)
## Called with the new level when the content setting's changed here (the tent's badge).
var content_changed := Callable()
var _box: VBoxContainer  # the Options section (show_content adds The show to it)


## The two groups under `options` (the menu's Options section), each tick box and slider as the
## settings were left. label_width: the tick boxes' column beside their sliders.
func build(options: VBoxContainer, label_width: float) -> void:
	_box = options
	var screen := _group(options, "Screen")
	reading = _tick(screen, "ReadingToggle", "Reading pauses", "screen/reading_pauses")
	bubbles = _tick(screen, "BubblesToggle", "Bubbles", "screen/bubbles")
	captions = _tick(screen, "CaptionsToggle", "Captions", "screen/captions")
	var sound_group := _group(options, "Sound")
	sound = _tick(_row(sound_group), "SoundToggle", "Sound", "sound/on", label_width)
	sound_volume = _slider(sound.get_parent(), "SoundVolume", "sound/volume")
	effects = _tick(_row(sound_group), "EffectsToggle", "Effects", "effects/on", label_width)
	effects_volume = _slider(effects.get_parent(), "EffectsVolume", "effects/volume")
	voices = _tick(_row(sound_group), "VoicesToggle", "Voices", "voices/on", label_width)
	voices_volume = _slider(voices.get_parent(), "VoicesVolume", "voices/volume")
	voice_speed = _speeds(sound_group)
	music = _tick(_row(sound_group), "MusicToggle", "Music", "music/on", label_width)
	music_volume = _slider(music.get_parent(), "MusicVolume", "music/volume")
	background = _tick(sound_group, "BackgroundQuietToggle", "Quiet in the background", "sound/background_quiet")
	# Godot's default tick boxes are dark: on this background an empty one disappears.
	for toggle in [reading, sound, effects, voices, music, background, bubbles, captions]:
		Ktv.light_ticks(toggle)
	show_content()


## The show group, with the content setting, once there's a bar open with a show (a new bar's
## once it's saved: the tent asks as each night opens). Only once.
func show_content() -> void:
	if content != null or _box == null or not (Game.bar.get("show", {}) is Dictionary) or Game.bar.get("show", {}).is_empty():
		return
	_add_content(_group(_box, "The show"))


## The open bar's content setting (rules/content_setting.gd), any time: kept with its show,
## saved, noted, and in force from the next line.
func _add_content(group: VBoxContainer) -> void:
	content = OptionButton.new()
	content.name = "ContentSetting"
	content.focus_mode = Control.FOCUS_NONE
	for k in ContentSetting.ORDER.size():
		content.add_item("Content: %s" % ContentSetting.name_of(ContentSetting.ORDER[k]), k)
		content.set_item_tooltip(k, ContentSetting.hover(ContentSetting.ORDER[k]))
	content.selected = ContentSetting.ORDER.find(ContentSetting.of_show(Game.bar["show"]))
	content.tooltip_text = Text.tip("How far the show goes: Korean TV's age rating, in the corner of the tent. Changes from the next line.")
	content.item_selected.connect(func(k: int): set_content(str(ContentSetting.ORDER[k])))
	group.add_child(content)


## Changes the open bar's content setting (as picking it in the list does).
func set_content(level: String) -> void:
	var the_show: Dictionary = Game.bar.get("show", {})
	if ContentSetting.of_show(the_show) == level:
		return
	the_show["content"] = level
	ContentSetting.level = level
	Game.save()
	DebugLog.say("Setup", "the content setting's now %s (from Options)" % ContentSetting.name_of(level))
	if content_changed.is_valid():
		content_changed.call(level)


## A setting changed from the Options: kept, noted (unless a slider's still being dragged), heard,
## and the sound buses set straight away (apply).
static func change(key: String, value: Variant, noted := true) -> void:
	Settings.change(key, value, noted)
	apply(key)


## The sound buses as the settings say, for a sound setting (the rest are picked up by listening).
static func apply(key: String) -> void:
	match key.get_slice("/", 0):
		"sound":
			if key != "sound/background_quiet":  # (Game's: it hears the change itself)
				Ambience.apply_sound(Settings.flag("sound/on"), Settings.level("sound/volume"))
		"effects":
			Ambience.apply_effects(Settings.flag("effects/on"), Settings.level("effects/volume"))
		"voices":
			Babble.apply_voices(Settings.flag("voices/on"), Settings.level("voices/volume"))
		"music":
			Music.apply_bus(Settings.flag("music/on"), Settings.level("music/volume"))


## The Voice speed, as it was left: a list like the content setting's ("Voice speed: 1.5x").
static func _speeds(group: VBoxContainer) -> OptionButton:
	var speeds := OptionButton.new()
	speeds.name = "VoiceSpeed"
	speeds.focus_mode = Control.FOCUS_NONE
	var now := Voices.speed_offered(Settings.read("voices/speed"))
	for k in Voices.VOICE_SPEEDS.size():
		var speed := float(Voices.VOICE_SPEEDS[k])
		speeds.add_item("Voice speed: %s" % Settings.value_text(speed, "voices/speed"), k)
		if is_equal_approx(speed, now):
			speeds.selected = k
	speeds.tooltip_text = Text.tip(TIPS["voices/speed"])
	speeds.item_selected.connect(func(k: int): change("voices/speed", float(Voices.VOICE_SPEEDS[k])))
	group.add_child(speeds)
	return speeds


## A group of options under the Options heading (Screen, Sound), in a lighter, smaller heading.
static func _group(options: VBoxContainer, title: String) -> VBoxContainer:
	var heading := Label.new()
	heading.text = title
	heading.add_theme_font_size_override("font_size", 16)
	heading.add_theme_color_override("font_color", Ktv.PANEL.lightened(0.6))
	options.add_child(heading)
	var group := VBoxContainer.new()
	group.name = title + "Options"
	group.add_theme_constant_override("separation", 6)
	options.add_child(group)
	return group


static func _row(group: VBoxContainer) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	group.add_child(row)
	return row


## A tick box for a setting, as it was left.
static func _tick(parent: Control, node_name: String, words: String, key: String, width := 0.0) -> CheckBox:
	var toggle := CheckBox.new()
	toggle.name = node_name
	toggle.text = words
	toggle.button_pressed = Settings.flag(key)
	toggle.tooltip_text = Text.tip(TIPS[key])
	toggle.custom_minimum_size = Vector2(width, 0)
	toggle.toggled.connect(func(on: bool): change(key, on))
	parent.add_child(toggle)
	return toggle


## A slider for a setting (0 to 1), as it was left: each move kept and heard, noted and counted
## once it's let go, not at every step of a drag (a move by the wheel or the keys at once).
static func _slider(parent: Node, node_name: String, key: String) -> HSlider:
	var slider := HSlider.new()
	slider.name = node_name
	slider.min_value = 0.0
	slider.max_value = 1.0
	slider.step = 0.05
	slider.value = Settings.level(key)
	slider.custom_minimum_size = Vector2(120, 0)
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.tooltip_text = Text.tip(TIPS[key])
	var dragging := [false]
	slider.drag_started.connect(func(): dragging[0] = true)
	slider.drag_ended.connect(func(_changed: bool):
		dragging[0] = false
		Settings.note(key, slider.value))
	slider.value_changed.connect(func(level: float): change(key, level, not dragging[0]))
	parent.add_child(slider)
	return slider
