extends GdUnitTestSuite
## Tests for scripts/ui/hover_card.gd: the bigger hovers as a card (a heading in its stripe,
## labelled rows, a bar, the minute line big, a note), and the plain words under it.

const HoverCard = preload("res://scripts/ui/hover_card.gd")
const Text = preload("res://scripts/rules/text.gd")


func test_a_card_has_every_part_it_was_given() -> void:
	var data := {"title": "Thursday 14 November, 11:42pm", "subtitle": "Season 2, episode 4 of 10", "stripe": "orange", "rows": [["Closing", "3h 18m to 3am"], ["Weather", "light drizzle"]],
		"bar": {"label": "This season", "fraction": 1.7, "text": "past it"}, "graph": {"samples": [], "peak": {}}, "note": "Click for the whole story."}
	var card := auto_free(HoverCard.build(data)) as Control
	assert_str((card.find_child("HoverCardTitle", true, false) as Label).text).is_equal("Thursday 14 November, 11:42pm")
	assert_str((card.find_child("HoverCardSubtitle", true, false) as Label).text).is_equal("Season 2, episode 4 of 10")
	assert_int((card.find_child("HoverCardRows", true, false) as GridContainer).get_child_count()).is_equal(4)  # (a label and its value, each row)
	assert_float((card.find_child("HoverCardBar", true, false) as ProgressBar).value).is_equal(1.0)  # (past the end: a full bar, never over)
	assert_object(card.find_child("HoverCardGraph", true, false)).is_not_null()
	assert_str((card.find_child("HoverCardNote", true, false) as Label).text).is_equal("Click for the whole story.")
	var bare := auto_free(HoverCard.build({"title": "Just a title"})) as Control  # (nothing it wasn't given)
	for part in ["HoverCardSubtitle", "HoverCardRows", "HoverCardBar", "HoverCardGraph", "HoverCardNote"]:
		assert_object(bare.find_child(part, true, false)).is_null()


func test_its_hover_is_the_card_with_the_words_under_it() -> void:
	var label := auto_free(HoverCard.new()) as HoverCard
	assert_object(label._make_custom_tooltip("")).is_null()  # (no card: the plain tooltip)
	var opened := [0]
	label.shown.connect(func(): opened[0] += 1)
	var data := {"title": "T", "rows": [["A", "1"]]}
	label.set_card(data)
	assert_str(label.tooltip_text).is_equal(Text.tip(Text.card_text(data)))  # (what the tests and the crew read)
	var card := auto_free(label._make_custom_tooltip(label.tooltip_text)) as Control
	assert_object(card.find_child("HoverCardTitle", true, false)).is_not_null()
	assert_int(opened[0]).is_equal(1)


func test_the_card_is_on_solid_ground() -> void:
	# The tooltip's popup panel (a Window) gets the card's own solid ground, not the see-through tooltip's.
	var holder := Window.new()
	add_child(holder)
	var card := HoverCard.build({"title": "T", "stripe": "mint"})
	holder.add_child(card)
	var ground := holder.get_theme_stylebox("panel") as StyleBoxFlat
	assert_object(ground).is_not_null()
	assert_float(ground.bg_color.a).is_equal(1.0)
	assert_float(HoverCard.ground_style(Color.WHITE).bg_color.a).is_equal(1.0)
	holder.queue_free()
