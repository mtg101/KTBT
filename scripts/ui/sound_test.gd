extends PanelContainer
## The Sound test (Menu → Testing → Sound test…): every sound in the game by group (sound/sound_list.gd),
## each with a play button, what it's for on its hover, so you can listen to them all in a
## minute. Heard straight through the speakers at its level in the night, whatever the
## Sound, Effects and Music sliders say (so it's always heard). The start of the PD's
## soundboard at the mixing desk (PLAN.md). Each sound played is logged and counted
## (`played`, for tonight's stats); nothing is made or played when Ambience.make_sound is off
## (the tests), but it's still logged and counted.

const DebugLog = preload("res://scripts/debug_log.gd")
const Ktv = preload("res://scripts/ui/ktv_style.gd")
const PixelFrame = preload("res://scripts/ui/pixel_frame.gd")
const SoundList = preload("res://scripts/sound/sound_list.gd")
const Text = preload("res://scripts/rules/text.gd")

signal played(sound: String)

const WIDTH := 760
const HEIGHT := 640
## Longest a loop plays for before it stops by itself (real seconds).
const LOOP_PLAY := 6.0

var _player: AudioStreamPlayer
var _stop_at := INF
var _playing := ""
var _now: Label


func _init() -> void:
	name = "SoundTest"
	custom_minimum_size = Vector2(WIDTH, HEIGHT)
	add_theme_stylebox_override("panel", PixelFrame.style(PixelFrame.PANEL))
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mouse_filter = Control.MOUSE_FILTER_STOP
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	add_child(column)
	var top := HBoxContainer.new()
	column.add_child(top)
	var heading := Label.new()
	heading.text = "Sound test"
	heading.add_theme_font_size_override("font_size", 20)
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(heading)
	var stop := Button.new()
	stop.name = "StopSound"
	stop.text = "■ Stop"
	stop.tooltip_text = Text.tip("Stop the sound playing.")
	stop.pressed.connect(stop_sound)
	top.add_child(stop)
	var close := Button.new()
	close.name = "CloseSoundTest"
	close.text = "Close"
	close.tooltip_text = Text.tip("Back to the menu.")
	close.pressed.connect(func():
		stop_sound()
		visible = false)
	top.add_child(close)
	_now = Label.new()
	_now.name = "NowPlaying"
	_now.text = "Every sound in the game, made in code. ▶ plays one; hover for what it's for."
	_now.add_theme_color_override("font_color", Ktv.PANEL.lightened(0.6))
	column.add_child(_now)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	var list := VBoxContainer.new()
	list.name = "SoundRows"
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 4)
	scroll.add_child(list)
	for group in SoundList.GROUPS:
		var title := Label.new()
		title.text = "%s (%d)" % [group[0], (group[3] as Array).size()]
		title.add_theme_font_size_override("font_size", 16)
		title.add_theme_color_override("font_color", Ktv.PANEL.lightened(0.6))
		title.tooltip_text = Text.tip(str(group[1]))
		title.mouse_filter = Control.MOUSE_FILTER_PASS
		list.add_child(title)
		for sound in group[3]:
			list.add_child(_row(str(sound)))
	_player = AudioStreamPlayer.new()
	_player.bus = "Master"
	add_child(_player)


func _row(sound: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var play := Button.new()
	play.name = "Play_" + sound
	play.text = "▶"
	play.custom_minimum_size = Vector2(40, 0)
	play.tooltip_text = Text.tip(SoundList.about(sound))
	play.pressed.connect(play_sound.bind(sound))
	row.add_child(play)
	var label := Label.new()
	label.text = sound
	label.custom_minimum_size = Vector2(150, 0)
	label.tooltip_text = play.tooltip_text
	label.mouse_filter = Control.MOUSE_FILTER_PASS
	row.add_child(label)
	var what := Label.new()
	what.text = str(SoundList.ABOUT.get(sound, ""))
	what.clip_text = true
	what.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	what.tooltip_text = play.tooltip_text
	what.mouse_filter = Control.MOUSE_FILTER_PASS
	what.add_theme_color_override("font_color", Color(0.85, 0.85, 0.85))
	row.add_child(what)
	return row


## Play one (stopping whatever was playing): logged and counted either way.
func play_sound(sound: String) -> void:
	_playing = sound
	var group := SoundList.group_of(sound)
	var heard := Ambience.make_sound and AudioServer.get_bus_count() > 0
	var length := 0.0
	if Ambience.make_sound:
		var stream := SoundList.make(sound)
		length = stream.get_length()
		_player.stop()
		_player.stream = stream
		_player.volume_db = SoundList.level(sound)
		_player.play()
		_stop_at = Time.get_ticks_msec() / 1000.0 + (LOOP_PLAY if SoundList.is_loop(sound) else length + 0.2)
	_now.text = "▶ %s: %s" % [sound, SoundList.ABOUT.get(sound, "")]
	DebugLog.say("Sound", "Sound test: played %s (%s%s)%s" % [sound, group[0] if not group.is_empty() else "?",
		", %.1fs" % length if length > 0.0 else "", "" if heard else " · not heard (no sound device)"])
	played.emit(sound)


func stop_sound() -> void:
	if _player != null:
		_player.stop()
	_stop_at = INF
	if _playing != "":
		_now.text = "Stopped."
		_playing = ""


func _process(_delta: float) -> void:
	if Time.get_ticks_msec() / 1000.0 >= _stop_at:
		stop_sound()
