extends GdUnitTestSuite
## Tests for scripts/bar/people_view.gd: drawing people on their own, without a night.

const PeopleView = preload("res://scripts/bar/people_view.gd")
const Looks = preload("res://scripts/rules/looks.gd")


func _view(weather := "") -> PeopleView:
	var view := PeopleView.new(RandomNumberGenerator.new())
	view.weather_kind = weather
	return view


func _stage() -> Control:
	var stage: Control = auto_free(Control.new())
	add_child(stage)  # (in the tree: the drips, the snow building up and the bobbing are tweens)
	return stage


func test_a_person_is_dressed_in_their_look_both_ways_round() -> void:
	var view := _view()
	var person := view.new_person(_stage(), Vector2.ZERO, Color.WHITE)
	for part in ["Head", "Body", "Tag"]:
		assert_object(person.get_node_or_null(part)).is_not_null()
	view.dress(person, Looks.pick_look("woman", Looks.pick_age_range(0.5), ""))
	var front := person.get_node_or_null("Look/Front") as Control
	var back := person.get_node_or_null("Look/Back") as Control
	assert_object(front).is_not_null()
	assert_object(back).is_not_null()
	view.turn(person, false)  # sat at the counter: from behind
	assert_bool(front.visible).is_false()
	assert_bool(back.visible).is_true()
	view.turn(person, true)
	assert_bool(front.visible).is_true()
	assert_int(person.get_child_count() - 1).is_equal(person.get_node("Tag").get_index())  # (the name stays on top)


func test_a_phone_and_an_umbrella() -> void:
	var view := _view("snow")
	var person := view.new_person(_stage(), Vector2.ZERO, Color.WHITE)
	view.add_phone(person)
	assert_object(person.get_node_or_null("Phone")).is_not_null()
	assert_bool(bool(person.get_meta("on_phone", false))).is_true()
	view.add_umbrella(person, {"umbrella": true, "shape": "bubble", "size": 1.0, "tilt": 0.1})
	var umbrella := person.get_node_or_null("Umbrella") as Node2D
	assert_object(umbrella).is_not_null()
	assert_object(umbrella.get_node_or_null("Canopy")).is_not_null()
	assert_object(umbrella.get_node_or_null("SnowCap")).is_not_null()  # snow settles on it
	view.gear_down(person)  # under the tarp: shaken off and folded
	assert_object(person.get_node_or_null("Umbrella")).is_null()
	var rainy := _view("rain")
	var wet := rainy.new_person(_stage(), Vector2.ZERO, Color.WHITE)
	rainy.add_umbrella(wet)
	assert_object(wet.get_node("Umbrella").get_node_or_null("Drip")).is_not_null()  # and rain runs off it


func test_running_for_it_and_stopping() -> void:
	var view := _view("rain")
	var person := view.new_person(_stage(), Vector2(0, 200), Color.WHITE)
	view.run_for_it(person, true)
	assert_bool(view.is_running(person)).is_true()
	assert_object(person.get_node_or_null("OverHead")).is_not_null()  # a bag held over their head
	view.gear_down(person)
	assert_bool(view.is_running(person)).is_false()
	assert_object(person.get_node_or_null("OverHead")).is_null()
	assert_float(person.position.y).is_equal(200.0)  # back on the ground


## The overnight stills (6 Dec): the owner behind the bar and a customer on the stool in front had
## their name tags on top of each other. Kept apart: the lowest stays, the one above lifts clear.
func test_name_tags_are_kept_apart() -> void:
	# The rule, on its own: the lower tag stays; the one sitting on it lifts just above it; one
	# side by side but clear stays; a third, sitting on the lifted one, goes above that too.
	var lifts := PeopleView.tag_lifts([Rect2(100, 200, 80, 20), Rect2(120, 195, 60, 20), Rect2(400, 195, 60, 20), Rect2(110, 180, 60, 20)], 2.0)
	assert_float(float(lifts[0])).is_equal(0.0)
	assert_float(float(lifts[1])).is_equal_approx(195.0 - (200.0 - 2.0 - 20.0), 0.01)
	assert_float(float(lifts[2])).is_equal(0.0)
	assert_float(float(lifts[3])).is_greater(0.0)
	var third_bottom := 180.0 - float(lifts[3]) + 20.0
	assert_float(third_bottom).is_less_equal(195.0 - float(lifts[1]) - 2.0 + 0.01)
	# On the stage: two people side by side, a tag each with a long name: apart, then back home
	# when they're apart again (and counted once).
	var view := _view()
	var stage := _stage()
	var behind := view.new_person(stage, Vector2(300, 100), Color.WHITE)
	var seated := view.new_person(stage, Vector2(310, 108), Color.WHITE)
	(behind.get_node("Tag") as Label).text = "최준호 Choi Jun-ho ♂"
	(seated.get_node("Tag") as Label).text = "김성희 Kim Sung-hee ♀"
	var behind_home: float = (behind.get_node("Tag") as Label).position.y
	view.keep_tags_apart([behind, seated])
	var top := (behind.get_node("Tag") as Label).get_global_rect()
	var under := (seated.get_node("Tag") as Label).get_global_rect()
	assert_float(top.end.y).is_less_equal(under.position.y - PeopleView.TAG_GAP + 0.01)  # (clear of it)
	assert_float((seated.get_node("Tag") as Label).position.y).is_equal(PeopleView.TAG_Y)  # (the lower one stays put)
	assert_int(view.night.stats.tags_lifted).is_equal(1)
	view.keep_tags_apart([behind, seated])  # (still lifted: not counted again)
	assert_int(view.night.stats.tags_lifted).is_equal(1)
	seated.position.x = 900.0
	view.keep_tags_apart([behind, seated])
	assert_float((behind.get_node("Tag") as Label).position.y).is_equal_approx(behind_home, 0.01)  # (home again)
	# Turned round (seated, its home moves): the lift starts again from the new home.
	view.turn(seated, false)
	assert_float(float((seated.get_node("Tag") as Label).get_meta("tag_lift", 0.0))).is_equal(0.0)
