extends GdUnitTestSuite
## Tests for scripts/bar/voices_here.gd: the voices, on a made-up night (no tent): who a bubble's
## node is, a line's key, each voice made once (counted) and kept for the owner and a regular but
## not a passer-by, and no AI voices without Reading pauses. Lines said and babbled with the camera
## are played through a tent in test_visit.gd.

const VoicesHere = preload("res://scripts/bar/voices_here.gd")
const Night = preload("res://scripts/bar/night.gd")
const Babble = preload("res://scripts/sound/babble.gd")


## A stand-in for the tent's Guest: their node and their facts.
class FakeGuest:
	var node: Control
	var customer: Dictionary

	func _init(the_node: Control, facts: Dictionary) -> void:
		node = the_node
		customer = facts


var _bar_before := {}
var _owner_node: Control
var _guests: Array = []


func before_test() -> void:
	_bar_before = Game.bar
	Game.bar = {"id": "voices-here-test", "owner": {"name": "Choi Young-ja", "gender": "woman", "age": 58},
		"regulars": [{"id": "kim-ji-ho-1", "name": "Kim Ji-ho", "gender": "woman", "age": 31}]}
	_owner_node = auto_free(Control.new())
	_guests = [FakeGuest.new(auto_free(Control.new()), {"name": "Kim Ji-ho", "gender": "woman", "age": 31, "regular_id": "kim-ji-ho-1"}),
		FakeGuest.new(auto_free(Control.new()), {"name": "Park Min-su", "gender": "man", "age": 44})]


func after_test() -> void:
	Game.bar = _bar_before


func _part() -> VoicesHere:
	var night := Night.new()
	night.owner = (Game.bar["owner"] as Dictionary).duplicate()
	var part := VoicesHere.new(night)
	part.babble = auto_free(Babble.new())
	part.owner_node = func(): return _owner_node
	part.guests = func(): return _guests
	part.reading_on = func(): return false
	part.in_tree = func(): return true
	part.drinks_had = func(_guest): return 0
	return part


## Who a bubble's node is: the owner, a regular (by their id), anyone else (by name); else no one.
func test_who_a_node_is() -> void:
	var part := _part()
	var owner_is := part.speaker_for(_owner_node)
	assert_str(str(owner_is["key"])).is_equal("owner")
	assert_str(str(owner_is["name"])).is_equal("Choi Young-ja")
	assert_object(owner_is["guest"]).is_null()
	assert_str(str(part.speaker_for(_guests[0].node)["key"])).is_equal("kim-ji-ho-1")
	var passer_by := part.speaker_for(_guests[1].node)
	assert_str(str(passer_by["key"])).is_equal("Park Min-su")
	assert_object(passer_by["guest"]).is_same(_guests[1])
	assert_dict(part.speaker_for(auto_free(Control.new()))).is_empty()


## A line's key: whose and the line, the same each time it's asked.
func test_a_lines_key() -> void:
	var part := _part()
	var who := part.speaker_for(_owner_node)
	assert_str(part.line_key(who, "어서 와요")).is_equal("owner:%d" % "어서 와요".hash())
	assert_str(part.line_key(who, "어서 와요")).is_equal(part.line_key(who, "어서 와요"))
	assert_str(part.line_key(who, "Sit down")).is_not_equal(part.line_key(who, "어서 와요"))


## Each voice made the first time they speak, once (counted); the owner's and a regular's kept
## with them for good, a passer-by's not.
func test_voices_made_once_and_kept() -> void:
	var part := _part()
	var owner_is := part.speaker_for(_owner_node)
	var first := part.voice_for(owner_is)
	assert_dict(part.voice_for(owner_is)).is_equal(first)
	part.voice_for(part.speaker_for(_guests[0].node))
	part.voice_for(part.speaker_for(_guests[1].node))
	assert_int(int(part.babble.counts["voices"])).is_equal(3)
	assert_array(part.voices.keys()).contains_exactly_in_any_order(["owner", "kim-ji-ho-1", "Park Min-su"])
	assert_bool((Game.bar["owner"] as Dictionary).has("voice")).is_true()
	assert_bool((Game.bar["regulars"][0] as Dictionary).has("voice")).is_true()
	assert_bool(_guests[1].customer.has("voice")).is_false()


## No AI voices without Reading pauses (the lines babble), and nothing without the sound made.
func test_no_ai_voices_without_reading_pauses() -> void:
	var part := _part()
	assert_bool(part._voicing()).is_false()
	part.reading_on = func(): return true
	assert_bool(part._voicing()).is_false()  # (no spoken voices made: babbled)
	part.babble = null
	part.babble_line(_owner_node, null, "어서 와요")
	assert_dict(part.voices).is_empty()
