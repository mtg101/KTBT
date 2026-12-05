extends GdUnitTestSuite
## Tests for scripts/bar/on_tv.gd: the show on screen, on a made-up night (no tent): last time's
## cliffhanger answered (once, as an event, narrated), a shock stunning everyone else who heard it,
## and the faces a caption gets with nobody here. The captions, the reaction check and the edit are
## played through a tent in test_visit.gd and test_night.gd.

const OnTv = preload("res://scripts/bar/on_tv.gd")
const Night = preload("res://scripts/bar/night.gd")
const NightEvents = preload("res://scripts/bar/night_events.gd")

var _narrated: Array = []
var _events: Array = []


class FakeGuest:
	var customer: Dictionary
	var stunned := ""

	func _init(guest_name: String) -> void:
		customer = {"name": guest_name}


func _part(here: Array = []) -> OnTv:
	_narrated = []
	_events = []
	var night := Night.new()
	night.events = NightEvents.new()
	night.owner = {"name": "Choi Young-ja"}
	var part := OnTv.new(night)
	part.narrate = func(text): _narrated.append(text)
	part.event = func(kind, facts = {}, _about = null): _events.append([kind, facts])
	part.guests = func(): return here
	part.cat = func(): return {}
	part.cat_node = func(): return null
	part.owner_node = func(): return null
	part.guest_named = func(who):
		for guest in here:
			if guest.customer["name"] == who:
				return guest
		return null
	return part


## Last time's cliffhanger: not by someone else; answered once, as the biggest event a night can
## have, narrated.
func test_a_cliffhanger_answered() -> void:
	var part := _part()
	part.night.cliffhanger = {"kind": "comes_back", "who": ["Kim Jin-seok"], "teaser": "Will Jin-seok come back?", "answered": false}
	part.watch_cliffhanger("sat_down", {"name": "Lee Ha-na"}, null, Vector2.ZERO)
	assert_bool(part.night.cliffhanger["answered"]).is_false()
	part.watch_cliffhanger("sat_down", {"name": "Kim Jin-seok"}, null, Vector2.ZERO)
	part.watch_cliffhanger("sat_down", {"name": "Kim Jin-seok"}, null, Vector2.ZERO)
	assert_bool(part.night.cliffhanger["answered"]).is_true()
	assert_bool(part.night.stats.story["cliffhanger_answered"]).is_true()
	assert_int(_events.filter(func(e): return e[0] == "cliffhanger_answered").size()).is_equal(1)
	assert_str(str(_narrated[0])).contains("Will Jin-seok come back?")


## A shock: everyone else who heard it is stunned for their next line (the owner through the
## night), never the one who said it.
func test_a_shock_stuns_the_listeners() -> void:
	var said_it := FakeGuest.new("Kim Jin-seok")
	var heard := FakeGuest.new("Lee Ha-na")
	var part := _part([said_it, heard])
	part.stun_listeners("Kim Jin-seok", ["Kim Jin-seok", "Lee Ha-na", "Choi Young-ja"])
	assert_str(heard.stunned).is_not_empty()
	assert_str(said_it.stunned).is_empty()
	assert_str(part.night.owner_stunned).is_not_empty()


## Faces with nobody here and none kept: none for a person (or nobody named), counted as none.
func test_no_faces_with_nobody_here() -> void:
	var part := _part()
	assert_dict(part.tv_face("Nobody Here", "calm")).is_empty()
	assert_dict(part.tv_face("", "calm")).is_empty()
	part.new_night()
	assert_bool(part.zoomed_tonight).is_false()
