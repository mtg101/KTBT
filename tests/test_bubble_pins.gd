extends "res://tests/support/bar_test.gd"
## Tests for pinning a line from its speech bubble (chasing pins, 5 Dec: docs/mockups/pin-from-bubble.html):
## the bubble's 📌 and ring when hovered, the click, a pinned one tinted, a hovered one held
## till the mouse leaves (scripts/ui/bubble.gd); and in the tent, a talk line's bubble pinning
## it as the transcript's 📌 does, counted (visit.gd's _pin_from_bubble, night_stats). And a
## dimmed bubble stepping aside for a newer one (Bubble.clear_x).

const SCENE := "res://scenes/visit.tscn"
const TEST_SAVES := "user://test_saves_bubble_pins/"
const TEST_STATS := "user://test_stats_bubble_pins/"
const TEST_TRANSCRIPTS := "user://test_transcripts_bubble_pins/"


func _setup() -> void:
	Hooks.random_seed = 8642
	Hooks.run_clock = false  # (the clock held: a slow machine ran the whole night out before anything happened, GitHub 5 Dec)



func _bubble(pin_id: int, clicked: Array, pinned: Array) -> Bubble:
	var host := Control.new()
	add_child(host)
	auto_free(host)
	var speaker := Control.new()
	speaker.position = Vector2(400, 300)
	host.add_child(speaker)
	var bubble := Bubble.new()
	bubble.speaker = speaker
	bubble.pin_id = pin_id
	bubble.on_pin = func(k: int): clicked.append(k)
	bubble.is_pinned = func(k: int) -> bool: return pinned.has(k)
	host.add_child(bubble)
	bubble.setup("→ the owner", Color.WHITE)
	bubble.show_page("I still carry it.")
	return bubble


func test_hovered_its_pin_shows_and_a_click_pins_it() -> void:
	var clicked: Array = []
	var bubble := _bubble(7, clicked, [])
	var panel := bubble._panel as PanelContainer
	var badge := bubble.find_child("Pin", true, false) as Control
	assert_int(panel.mouse_filter).is_equal(Control.MOUSE_FILTER_STOP)
	assert_bool(badge.visible).is_false()
	bubble._show_pin(true, false)
	assert_bool(badge.visible).is_true()
	assert_bool(bubble._ring.visible).is_true()
	assert_str(panel.tooltip_text).contains("Pin this line for the episode")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	bubble._on_panel_input(click)
	assert_array(clicked).is_equal([7])
	# Pinned: the 📌 stays once the mouse is off it, the paper tinted, the hover says how to let it go.
	bubble._show_pin(false, true)
	assert_bool(badge.visible).is_true()
	assert_bool(bubble._ring.visible).is_false()
	assert_bool(bubble._style.bg_color != Bubble.PAPER).is_true()
	assert_str(panel.tooltip_text).contains("click to let it go")


func test_a_line_you_cant_pin_takes_no_clicks() -> void:
	var bubble := _bubble(-1, [], [])
	assert_int((bubble._panel as PanelContainer).mouse_filter).is_equal(Control.MOUSE_FILTER_IGNORE)  # (the stage behind still takes clicks)
	bubble._process(0.0)
	assert_bool((bubble.find_child("Pin", true, false) as Control).visible).is_false()


func test_a_hovered_bubble_holds_till_the_mouse_leaves() -> void:
	var bubble := _bubble(3, [], [])
	bubble.dim()
	bubble._show_pin(true, false)
	bubble.go(false)
	assert_bool(bubble.going).is_true()
	assert_bool(bubble.is_queued_for_deletion()).is_false()  # (held: the mouse is on it)
	bubble._show_pin(false, false)
	assert_bool(bubble.is_queued_for_deletion()).is_true()
	# Not hovered: it goes straight away.
	var other := _bubble(4, [], [])
	other.go(false)
	assert_bool(other.is_queued_for_deletion()).is_true()


func test_a_talk_line_pinned_from_its_bubble_in_the_tent() -> void:
	Hooks.bubbles = true
	var runner := scene_runner(SCENE)
	var scene = runner.scene()
	assert_bool(await _wait_until(func(): return not scene.busy and not scene._owner.is_empty())).is_true()
	scene._arrive(scene._clock)
	var found := [null]
	var pinnable := func() -> bool:
		for bubble in scene._bubbles_shown:
			if is_instance_valid(bubble) and bubble.pin_id >= 0:
				found[0] = bubble
				return true
		return false
	assert_bool(await _wait_until(pinnable)).override_failure_message("no bubble with a line to pin").is_true()
	var bubble = found[0]
	scene._pin_from_bubble(bubble.pin_id)
	assert_bool(scene._pd.pins.any(func(p): return int(p["id"]) == bubble.pin_id)).is_true()
	assert_int(scene._stats.pins_from_bubbles).is_equal(1)
	assert_str(_transcript(runner)).contains("Pinned for the episode")
	assert_str(scene._stats.bubble_pins_text()).is_equal(" · 1 click from a bubble")
	await get_tree().process_frame
	if is_instance_valid(bubble):
		assert_bool(bubble.pinned).is_true()  # (its 📌 lit, from the desk's pins)
	# Welcomes and goodbyes: no line to pin.
	assert_bool(scene._pinnable(-1)).is_false()
	for guest in scene._guests:
		guest.stay_left = 0.0
	assert_bool(await _wait_until(func(): return not scene.busy)).is_true()


## 6 Dec's stills: neighbours' bubbles sat on each other. A dimmed one steps aside for a newer
## one (Bubble.clear_x), and the newest stays over its speaker.
func test_a_dimmed_bubble_steps_aside_for_a_newer_one() -> void:
	var older := _bubble(-1, [], [])
	var newer := _bubble(-1, [], [])  # (each over a speaker at the same place: one on the other)
	older.dim()
	older.give_way_to = [newer]
	await get_tree().process_frame
	await get_tree().process_frame
	var mine := Rect2(older._panel.position, older._panel.size)
	var theirs := Rect2(newer._panel.position, newer._panel.size)
	assert_bool(mine.intersects(theirs)).is_false()
	assert_float(theirs.position.x).is_equal(440.0 - newer.width / 2)  # (the newest, over its speaker's head)
	older.give_way_to = []  # (the newer one gone: back over its own speaker)
	await get_tree().process_frame
	assert_float(older._panel.position.x).is_equal(440.0 - older.width / 2)
