extends GdUnitTestSuite
## Tests for scripts/ui/hovers.gd and HoverCard's attach and from_words: every hover in the game
## is a card (8 Dec), never Godot's plain block of text.

const Hovers = preload("res://scripts/ui/hovers.gd")
const HoverCard = preload("res://scripts/ui/hover_card.gd")
const HoverButton = preload("res://scripts/ui/hover_button.gd")
const ContentSetting = preload("res://scripts/rules/content_setting.gd")
const Text = preload("res://scripts/rules/text.gd")


func _title_of(drawn: Node) -> String:
	var title := drawn.find_child("HoverCardTitle", true, false) as Label
	return "" if title == null else title.text


func _note_of(drawn: Node) -> String:
	var note := drawn.find_child("HoverCardNote", true, false) as Label
	return "" if note == null else note.text


func test_godots_own_plain_tooltip_never_shows() -> void:
	assert_float(float(ProjectSettings.get_setting("gui/timers/tooltip_delay_sec"))).is_greater_equal(3600.0)
	assert_object(Game.get_node_or_null("Hovers")).is_not_null()  # (the game's own, drawing cards instead)


func test_a_plain_hover_becomes_a_card_headed_by_the_controls_words() -> void:
	var button: Button = auto_free(Button.new())
	button.text = "Resume (Esc)"
	button.tooltip_text = Text.tip("Back to the game. (In a bar, the night carries on while the menu's up.)")
	var drawn: Control = auto_free(Hovers.card_for(button, button.tooltip_text, Hovers.heading_of(button)))
	assert_str(drawn.name).is_equal("HoverCard")
	assert_str(_title_of(drawn)).is_equal("Resume (Esc)")
	assert_str(_note_of(drawn)).contains("Back to the game")


func test_with_no_words_of_its_own_the_first_sentence_heads_it() -> void:
	var card := HoverCard.from_words("", "The cat. It goes where it likes.")
	assert_str(card["title"]).is_equal("The cat")
	assert_str(card["note"]).is_equal("It goes where it likes.")
	assert_str(HoverCard.from_words("", "Just one line")["title"]).is_equal("Just one line")
	assert_str(HoverCard.from_words("", "Just one line")["note"]).is_empty()
	# A control's words too long to be a heading (a bubble's line) aren't one.
	var long_words := "Hi Ajusshi, I'll have the Halmeoni Godeung and Sundae, please!"
	assert_str(HoverCard.from_words(long_words, "Lee Ji-hyun: a regular")["title"]).is_equal("Lee Ji-hyun")
	# Hangul: the word heads it, its meaning under it.
	var hangul := HoverCard.from_words("마감", "magam: closed for the night")
	assert_str(hangul["title"]).is_equal("마감")
	assert_str(hangul["note"]).is_equal("magam: closed for the night")


func test_tips_wrapping_is_undone_and_its_own_breaks_kept() -> void:
	var long_line := "Saves and quits. If a bar's open, it asks first: close up and write up tonight, then quit, or quit now."
	assert_str(Text.unwrap(Text.tip(long_line))).is_equal(long_line)
	assert_str(Text.unwrap(Text.tip("Two lines.
The second."))).is_equal("Two lines.
The second.")


func test_a_card_put_on_any_control_is_the_one_drawn() -> void:
	var tick: CheckBox = auto_free(CheckBox.new())
	tick.text = "Family"
	HoverCard.attach(tick, ContentSetting.card("family"))
	assert_str(tick.tooltip_text).is_equal(Text.tip(Text.card_text(ContentSetting.card("family"))))
	var drawn: Control = auto_free(Hovers.card_for(tick, tick.tooltip_text, Hovers.heading_of(tick)))
	assert_str(_title_of(drawn)).is_equal(str(ContentSetting.card("family")["title"]))
	assert_object(drawn.find_child("HoverCardRows", true, false)).is_not_null()


func test_a_controls_own_card_is_kept() -> void:
	var button: HoverButton = auto_free(HoverButton.new())
	button.text = "A phone rings"
	button.set_card({"title": "A phone rings", "subtitle": "a plant card", "rows": [["When", "now"]], "stripe": "pink"})
	var drawn: Control = auto_free(Hovers.card_for(button, button.tooltip_text, Hovers.heading_of(button)))
	assert_str(_title_of(drawn)).is_equal("A phone rings")
	assert_object(drawn.find_child("HoverCardSubtitle", true, false)).is_not_null()
	# One with no card of its own (its _make_custom_tooltip gives nothing): a card from its words.
	var plain: HoverButton = auto_free(HoverButton.new())
	plain.text = "Pin"
	plain.tooltip_text = "Pin this line."
	assert_str(_title_of(auto_free(Hovers.card_for(plain, plain.tooltip_text, "Pin")))).is_equal("Pin")


func test_a_card_whose_words_change_stays_the_same_hover() -> void:
	# (8 Dec: the top bar's S1 · EP card flashed on and off: its clock changed its words each game
	# minute, and a hover was kept by its words.)
	var label: Label = auto_free(Label.new())
	var first := Hovers.key_of({"owner": label, "text": "11:42pm"})
	assert_str(Hovers.key_of({"owner": label, "text": "11:43pm"})).is_equal(first)
	assert_str(Hovers.key_of({"owner": auto_free(Label.new()), "text": "11:42pm"})).is_not_equal(first)
	var list: PopupMenu = auto_free(PopupMenu.new())
	assert_str(Hovers.key_of({"owner": list, "item": 0, "text": "a"})).is_not_equal(Hovers.key_of({"owner": list, "item": 1, "text": "a"}))
	assert_str(Hovers.key_of({})).is_empty()


func test_the_age_rating_is_a_card() -> void:
	for id in ContentSetting.ORDER:
		var card := ContentSetting.card(id)
		assert_str(card["title"]).starts_with(ContentSetting.badge(id))
		assert_str(card["title"]).contains(str(ContentSetting.LEVELS[id]["name"]))
		assert_str(card["note"]).is_not_empty()
		assert_int((card["rows"] as Array).size()).is_equal(2)


func test_hovering_a_button_shows_its_card() -> void:
	# (Headless, Godot doesn't track the mouse: the hover's found from the control, then shown.)
	var stage := Control.new()
	stage.set_anchors_preset(Control.PRESET_FULL_RECT)
	var button := Button.new()
	button.text = "New bar"
	button.tooltip_text = Text.tip("Start a new bar: the owner, the tent and the show.")
	stage.add_child(button)
	var inside := Control.new()  # (a picture on the button: the mouse goes through it to the button)
	inside.mouse_filter = Control.MOUSE_FILTER_PASS
	button.add_child(inside)
	var runner := scene_runner(stage)
	await runner.simulate_frames(1)
	var found := Hovers.hover_of(inside, get_tree().root)
	assert_object(found.get("control")).is_same(button)
	assert_str(found["heading"]).is_equal("New bar")
	var hovers: Hovers = auto_free(Hovers.new())
	hovers.show_card(found)
	var panel := get_tree().root.find_child("HoverPanel", true, false) as PopupPanel
	assert_object(panel).override_failure_message("no hover card came up").is_not_null()
	assert_str(_title_of(panel)).is_equal("New bar")
	assert_str(_note_of(panel)).contains("the owner, the tent and the show")
	hovers.hide_card()
	assert_object(get_tree().root.find_child("HoverPanel", true, false)).is_null()
	# Something that stops the mouse and has no hover: nothing.
	var blocker := Control.new()
	blocker.mouse_filter = Control.MOUSE_FILTER_STOP
	button.add_child(blocker)
	assert_bool(Hovers.hover_of(blocker, get_tree().root).is_empty()).is_true()
