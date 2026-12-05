extends RefCounted
## The piggyback home (rules/drinking.gd piggyback): as the first of a group goes, whether one of
## them's carried home on another's back. The first of the two to walk out waits by their stool;
## when the other comes, the carrier crouches, the carried one goes up on their back (dozing:
## ui/dozing_look.gd), and off they go together. If the other never comes, the one waiting goes
## on alone after a while. Counted, on TV (업어줄게!), in the night's story.

const Night = preload("res://scripts/bar/night.gd")
const Drinking = preload("res://scripts/rules/drinking.gd")
const DozingLook = preload("res://scripts/ui/dozing_look.gd")
const DebugLog = preload("res://scripts/debug_log.gd")

const BACK := Vector2(14, -42)  # the carried one on the carrier's back: behind and up (stage pixels)
const GIVE_UP := 60.0  # real seconds the first waits for the other, at most
const OVER := 0.8  # seconds (before the game's speed) for the second to get to the first
const AWAY := 2.4  # ...and for the two of them to get off the stage (slow: carrying someone)

var night: Night
var narrate: Callable  # (text): said in the tent's transcript
var event: Callable  # (kind, facts, node): tonight's event (captions, the story)
var scaled: Callable  # (seconds) -> seconds, at the game's speed
var content: Callable  # () -> String: the show's content setting


func _init(the_night: Night) -> void:
	night = the_night


## As someone of a group pays up (before their walk out): decided once, as the first of them goes.
## drinks: each of them still here, name -> drinks tonight.
func plan(group: Dictionary, drinks: Dictionary) -> void:
	if group.is_empty() or group.has("piggyback"):
		return
	group["piggyback"] = Drinking.piggyback(drinks, str(content.call()))
	if not group["piggyback"].is_empty():
		DebugLog.say("Drinking", "%s will be piggybacked home by %s (drinks: %s)" % [group["piggyback"]["carried"], group["piggyback"]["carrier"], drinks])


## Their walk out, if they're one of tonight's two: false if not (they walk out as usual). node:
## theirs; away: where they're heading, off the stage.
func walk_out(group: Dictionary, who: String, node: Control, away: float) -> bool:
	var ride: Dictionary = group.get("piggyback", {})
	if ride.is_empty() or bool(ride.get("done", false)) or not [str(ride["carried"]), str(ride["carrier"])].has(who):
		return false
	var waiting: Variant = ride.get("waiting")
	if waiting == null or not is_instance_valid(waiting):
		ride["waiting"] = node  # (the first: waits by their stool, the carried one nodding)
		ride["away"] = away
		if who == str(ride["carried"]):
			DozingLook.doze(node)
		var give_up := node.create_tween()
		give_up.tween_interval(GIVE_UP)
		give_up.tween_callback(_go_alone.bind(ride, node))
		ride["give_up"] = give_up
		return true
	ride["done"] = true
	var waiting_node: Control = waiting
	if ride.get("give_up") is Tween and (ride["give_up"] as Tween).is_valid():
		(ride["give_up"] as Tween).kill()
	var carrier: Control = node if who == str(ride["carrier"]) else waiting_node
	var carried: Control = waiting_node if carrier == node else node
	var off := float(ride.get("away", away))
	narrate.call(Drinking.CARRIES % [ride["carried"], ride["carrier"], ride["carried"], ride["carrier"]])
	night.stats.piggybacks += 1
	event.call("piggyback", {"name": str(ride["carried"]), "carrier": str(ride["carrier"])}, carrier)
	if not DozingLook.is_dozing(carried):
		DozingLook.doze(carried)
	var parent := carrier.get_parent()
	if parent != null and carried.get_parent() == parent:
		parent.move_child(carried, carrier.get_index())  # (behind the carrier)
	var meet := carried.position.x if carrier == node else carrier.position.x
	var walk := carrier.create_tween()
	walk.tween_property(carrier, "position:x", meet, scaled.call(OVER))
	walk.tween_callback(func(): carried.position = carrier.position + Vector2(BACK.x * (1.0 if off < carrier.position.x else -1.0), BACK.y))
	walk.tween_property(carrier, "position:x", off, scaled.call(AWAY)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	walk.parallel().tween_property(carried, "position:x", off + BACK.x * (1.0 if off < carrier.position.x else -1.0), scaled.call(AWAY)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	walk.tween_callback(carrier.queue_free)
	walk.tween_callback(carried.queue_free)
	return true


## The other never came: off they go on their own.
func _go_alone(ride: Dictionary, node: Control) -> void:
	if bool(ride.get("done", false)) or not is_instance_valid(node):
		return
	ride["done"] = true
	DebugLog.say("Drinking", "the piggyback didn't happen: %s went on alone" % ride.get("carried", ""))
	if DozingLook.is_dozing(node):
		DozingLook.wake(node)
	var walk := node.create_tween()
	walk.tween_property(node, "position:x", float(ride.get("away", 0.0)), scaled.call(1.6))
	walk.tween_callback(node.queue_free)
