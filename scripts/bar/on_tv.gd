extends RefCounted
## The show on screen: the TV caption an event gets (paced, over whoever it's about, with the faces
## slapped on), the AI's check of the latest lines for a big moment and the PD's edit airing it (its
## spin, the B-cam, the night's first zoom, a shock stunning the listeners), and last time's
## cliffhanger watched for all night. The tent's scene says what happened and moves people about;
## this decides what goes out on TV, asks the AI and puts it up (bar/captions_on_screen.gd shows
## and paces them), counted and logged. The rules are in scripts/rules/captions.gd.
## (Part 12 of splitting visit.gd: see DEVLOG.md, 5 December 2026.)

const Night = preload("res://scripts/bar/night.gd")
const CaptionsOnScreen = preload("res://scripts/bar/captions_on_screen.gd")
const PdDesk = preload("res://scripts/bar/pd_desk.gd")
const PortraitHover = preload("res://scripts/ui/portrait_hover.gd")
const PeopleArt = preload("res://scripts/ui/people_art.gd")
const Prompts = preload("res://scripts/ai/prompts.gd")
const Captions = preload("res://scripts/rules/captions.gd")
const Keepsakes = preload("res://scripts/rules/keepsakes.gd")
const Names = preload("res://scripts/rules/names.gd")
const Story = preload("res://scripts/rules/story.gd")
const Talk = preload("res://scripts/rules/talk.gd")
const Hooks = preload("res://scripts/test_hooks.gd")
const DebugLog = preload("res://scripts/debug_log.gd")

var night: Night  # tonight (its stats, events, owner, the AI, the cliffhanger...)
## A reaction check put off because the owner was needed ({lines, names, items, topic, at}: the
## latest one only), asked as soon as they're free (the tent's _ask_pending_reaction).
var reaction_pending := {}
var zoomed_tonight := false  # the night's first big moment's had the zoom (over the whole window)

# The scene's parts, handed over once they're made.
var captions: CaptionsOnScreen
var pd: PdDesk

# The scene's live state and doings (Callables, as the PD's desk has them). A guest is the tent's Guest.
var guests: Callable  # () -> Array: whoever's on a stool
var cat: Callable  # () -> Dictionary: the cat
var cat_node: Callable  # () -> Control: the cat on stage (its portrait hover), or null
var owner_node: Callable  # () -> Control: the owner on stage
var clock: Callable  # () -> float: the night's clock (game minutes)
var autopilot: Callable  # () -> Autopilot: the crew's PD in a batch, or null
var is_stopped: Callable  # () -> bool: the scene's stopping
var captions_on: Callable  # () -> bool: the TV captions are on (Options)
var urgent: Callable  # () -> bool: someone's waiting for the owner
var shot_of: Callable  # (who) -> String: how the camera has them ("on", "wide", "b_cam"...)
var guest_named: Callable  # (name) -> Guest, or null
var moment_on_stage: Callable  # (who, mood, node): the owner over, and their pose
var camera_now: Callable  # () -> String: who the camera's on, in words
var narrate: Callable  # (text): a line of narration
var event: Callable  # (kind, facts, about): a night event
var autopilot_did: Callable  # (what): the crew's doing, noted


func _init(the_night: Night) -> void:
	night = the_night


## A new night: the zoom still to come.
func new_night() -> void:
	zoomed_tonight = false

## The captions' listener: the caption an event gets (Captions.for_event), if any.
func caption_for_event(kind: String, facts: Dictionary, about: Variant, spot: Vector2) -> void:
	var asked := facts
	if kind == "sat_down":
		asked = facts.duplicate()
		asked["rush_open"] = not night.rush_shown
	var caption := Captions.for_event(kind, asked)
	if caption.is_empty():
		return
	if str(caption["kind"]) == "rush":
		night.rush_shown = true  # (once a night)
	show_caption(str(caption["kind"]), about, caption["fill"], spot)


## A TV caption (Captions.CAPTIONS) for something noteworthy: popped up over whoever it's about
## (or the middle of the tent), with its sound sting, and for an emergency the red border
## flashing. Paced so they stay a treat (Captions.caption_allowed); each one shown goes in the
## transcript and the stats. fill: the words' blanks (gender, term, cat).
## spot: where to put it instead (stage coordinates), e.g. the stool someone's walking to.
## about is untyped: whoever it's about may have walked off (and their node been freed) by
## the time it's called, and then it goes in the middle.
func show_caption(kind: String, about: Variant = null, fill: Dictionary = {}, spot: Vector2 = Vector2(-1, -1)) -> void:
	if not Hooks.captions or not captions_on.call() or not Captions.CAPTIONS.has(kind):
		return
	fill = fill.duplicate()
	if not fill.has("owner") and not night.owner.is_empty():
		fill["owner"] = night.owner["name"]
	if not fill.has("seated"):
		fill["seated"] = guests.call().size()
	if not fill.has("cat") and not cat.call().is_empty():
		fill["cat"] = cat.call()["name"]
	if night.weather_kind in ["drizzle", "rain"]:
		fill["weather"] = "rain"
	captions.show_caption(kind, fill, about, spot, tv_faces(kind, fill, about))


## The faces slapped onto a caption (Captions.faces_for: whose, in what mood): the owner's, the one or
## two people it names, or whoever it's over; [] for a kind with none, or nobody here with a
## face (counted as "none").
func tv_faces(kind: String, fill: Dictionary, about: Variant) -> Array:
	var wanted := Captions.faces_for(kind, fill)
	if wanted.is_empty():
		return []
	var names: Array = wanted["names"]
	if bool(wanted["owner"]):
		names = [str(night.owner.get("name", ""))]
	elif names.is_empty() and not bool(wanted["cat"]):
		names = [_name_of_node(about)]
	var faces: Array = []
	if bool(wanted["cat"]):
		var cat_face := _cat_face(str(wanted["mood"]))
		if not cat_face.is_empty():
			faces.append(cat_face)
	for person_name in names:
		var face := tv_face(str(person_name), str(wanted["mood"]))
		if not face.is_empty():
			faces.append(face)
	if faces.is_empty():
		night.stats.stings["none"] = int(night.stats.stings.get("none", 0)) + 1
		DebugLog.say("Sting", "no face for the %s caption (%s)" % [kind, ", ".join(PackedStringArray(names))])
	return faces


## Someone's face for a caption, in a mood ("calm": their plain portrait): {"texture", "name", "mood",
## "how": "mood", "calm", or "stood_in" (the plain one, without a face for that mood)}, or {}
## without a portrait (or nobody by that name here: a full name or a given name will do).
func tv_face(person_name: String, mood: String) -> Dictionary:
	if person_name == "":
		return {}
	var person: Dictionary = {}
	var node: Control = null
	if person_name == str(night.owner.get("name", "")):
		person = night.owner
		node = owner_node.call()
	else:
		var guest = guest_named.call(person_name)
		if guest == null:
			for g in guests.call():
				if Names.given_name(str(g.customer["name"])) == person_name:
					guest = g
		if guest == null:
			return _face_kept(person_name, mood)  # (gone home: their face kept from tonight)
		person = guest.customer
		node = guest.node
	var hover := (node.get_node_or_null("Hover") as PortraitHover) if is_instance_valid(node) else null
	if hover == null or hover.portrait == null or hover.picked_key == "":
		return {}
	var how := "calm"
	var texture: Texture2D = hover.portrait
	if mood != "calm":
		var moody := PeopleArt.portrait(person.get("look", {}), hover.picked_key, mood)
		how = "mood" if moody != null else "stood_in"
		if moody != null:
			texture = moody
	return {"texture": texture, "name": str(person.get("name", "")), "mood": mood, "how": how, "node": node}  # (node: for the clipart on stage)


## The cat's face for a caption (CAT_FACES): its one portrait, whatever the mood ("how": "cat"), no node
## (the edit's clipart is for people); {} without a cat, or a portrait for its coat.
func _cat_face(mood: String) -> Dictionary:
	if cat.call().is_empty() or cat_node.call() == null:
		return {}
	var hover := cat_node.call() as PortraitHover
	if hover == null or hover.portrait == null:
		return {}
	return {"texture": hover.portrait, "name": str(cat.call()["name"]), "mood": mood, "how": "cat", "node": null}


## The cat's face in tonight's stats (it came as the bar opened, before them): "cat_face" or "cat_none".
func count_cat_face() -> void:
	if cat.call().is_empty() or cat_node.call() == null:
		return
	var hover := cat_node.call() as PortraitHover
	var key := "cat_face" if hover != null and hover.portrait != null else "cat_none"
	night.stats.portraits[key] = 1
	DebugLog.say("Portraits", "the cat's face counted in tonight's stats (%s)" % key)


## The cat's hover opened with its face: counted.
func cat_face_seen() -> void:
	night.stats.portraits["cat_seen"] = int(night.stats.portraits.get("cat_seen", 0)) + 1


## The face of someone who's left, from the portraits kept tonight (night.faces_kept: a full name or
## a given name will do), in a mood as tv_face's, without a node; {} for nobody kept.
func _face_kept(person_name: String, mood: String) -> Dictionary:
	var whose := Keepsakes.whose(person_name, night.faces_kept)
	if whose == "":
		return {}
	var kept: Dictionary = night.faces_kept[whose]
	var texture := PeopleArt.portrait(kept["look"], str(kept["key"]), "" if mood == "calm" else mood)
	var how := "calm" if mood == "calm" else ("mood" if texture != null else "stood_in")
	if texture == null:
		texture = PeopleArt.portrait(kept["look"], str(kept["key"]))
	if texture == null:
		return {}
	return {"texture": texture, "name": whose, "mood": mood, "how": how, "node": null}


## Whose node it is: the owner's or a customer's name ("" for anyone else, or nobody).
func _name_of_node(node: Variant) -> String:
	if not (node is Control) or not is_instance_valid(node):
		return ""
	if node == owner_node.call():
		return str(night.owner.get("name", ""))
	for guest in guests.call():
		if guest.node == node:
			return str(guest.customer["name"])
	return ""


## A TV reaction: asks the AI whether anything in the latest lines was a big moment (usually
## not), and if so pops up its caption over whoever it's about, with the Hangul, look and
## sound from its mood (Captions.REACTIONS). If someone's waiting for the owner, it's put off
## until she's free, not skipped (the AI's one voice is hers: a busy night used to lose almost
## every check). An answer that fails the checks is dropped, not retried. names: who's talking;
## items: what they've ordered (a caption can't mention anything else).
func react(lines: Array, names: Array, items: Array, topic: String = "") -> void:
	if not Hooks.reactions or not Hooks.captions or not captions_on.call() or lines.is_empty():
		return
	if urgent.call():
		if not reaction_pending.is_empty():
			night.stats.reactions_skipped += 1  # (a newer one replaces it: only the latest waits)
		reaction_pending = {"lines": lines.duplicate(true), "names": names.duplicate(), "items": items.duplicate(), "topic": topic, "at": clock.call()}
		night.stats.reactions_put_off += 1
		return
	if not captions.reaction_ready():
		return
	night.stats.reactions_asked += 1
	var reply: Dictionary = await night.ai.ask_json(Prompts.reaction_messages(lines.slice(-Captions.REACTION_LINES), names, Talk.reaction_note(topic)),
		_validate_reaction.bind(names, items), {"temperature": 0.7}, {"purpose": "reaction", "names": names, "tries": 1})
	if is_stopped.call():
		return
	if reply.is_empty():
		night.stats.reactions_dropped += 1
		return
	reply["topic"] = topic  # (for the stats: light talk, and the moments it made)
	var how_big := str(clampi(int(reply.get("size", 0)), 1, 5))
	night.stats.reaction_sizes[how_big] = int(night.stats.reaction_sizes.get(how_big, 0)) + 1
	var mood := str(reply["mood"])
	if mood == "none":
		night.stats.reactions_none += 1
		return
	captions.reaction_shown()  # (routine captions wait while it's up, and their usual gap after)
	# The PD's edit: a moment to pick its spin (the AI's own, the flip, or a roast); none
	# picked, the AI's goes out. Never pauses anything: the night runs on meanwhile.
	var spins: Array = [{"mood": mood, "caption": str(reply["caption"])}]
	if str(reply.get("flip_caption", "")) != "" and Captions.FLIPS.has(mood):
		spins.append({"mood": str(Captions.FLIPS[mood]), "caption": str(reply["flip_caption"])})
	if str(reply.get("roast_caption", "")) != "":
		spins.append({"mood": "roast", "caption": str(reply["roast_caption"])})
	var roll := randf()  # (the caption's Hangul: the game's dice, as ever)
	if spins.size() > 1 and pd != null and pd.panel != null:
		pd.offer_edit(spins, reply, lines, names, roll)
		if autopilot.call() != null:
			var k: int = autopilot.call().spin_for(spins.size())
			if k >= 0:
				autopilot_did.call("picks the edit's spin: %s, «%s»" % [spins[k]["mood"], spins[k]["caption"]])
				pd.air_edit.call_deferred(k)
	else:
		air_moment(0, [spins[0]], reply, lines, names, roll)


## A big moment goes out: its event (the mood the AI judged, for the diary, and what aired), the
## caption over whoever it's about, and a shock's double-take.
func air_moment(k: int, spins: Array, reply: Dictionary, lines: Array, names: Array, roll: float) -> void:
	if is_stopped.call():
		return
	var mood := str(spins[k]["mood"])
	var caption := str(spins[k]["caption"])
	var who := str(reply["who"])
	var theirs: Array = lines.filter(func(e): return str(e.get("speaker", "")) == who)
	var words := Captions.reaction_words(mood, caption, roll)
	var shot: String = shot_of.call(who)  # (the camera on them, on nobody, or on someone else: the B-cam)
	# (its size, and the Hangul it aired with: for 3am's end card, Keepsakes.biggest_moment)
	event.call("big_moment", {"who": who, "mood": mood, "ai_mood": str(spins[0]["mood"]), "edited": k > 0, "caption": caption, "topic": str(reply.get("topic", "")),
		"said": str(theirs[-1]["text"]) if not theirs.is_empty() else "", "size": clampi(int(reply.get("size", 0)), 0, 5), "hangul": str(words.get("hangul", "")), "shot": shot,
		"with": names.filter(func(each): return str(each) != who)})  # (with: whoever was listening, for the replay's reaction box; its caption's popped here, below: the AI's words)
	var about: Variant = owner_node.call()  # (untyped: someone's node may be gone by now)
	if who != str(night.owner["name"]):
		var guest = guest_named.call(who)
		about = guest.node if guest != null else null
	if mood == "shock":
		stun_listeners(who, names)
	if about is Control and is_instance_valid(about):
		moment_on_stage.call(who, mood, about)
	var data: Dictionary = Captions.REACTIONS[mood]
	if shot == "b_cam":  # (smaller, tagged, no face box or zoom: the camera was on someone else)
		narrate.call("Caught on the B-cam: %s, «%s»." % [Names.given_name(who), caption])
		DebugLog.say("Camera", "%s's big moment caught on the B-cam (the camera on %s)" % [who, camera_now.call()])
		captions.pop(words, str(data["icon"]), str(data["colour"]), str(data["sound"]), false, about, Vector2(-1, -1), Captions.REACTION_SECONDS, [], false, "", true)
		return
	var face := tv_face(who, mood)
	var zoom := not face.is_empty() and not zoomed_tonight  # (the night's first big moment: over the whole window)
	if face.is_empty():
		night.stats.stings["none"] = int(night.stats.stings.get("none", 0)) + 1
		DebugLog.say("Sting", "no face for %s's big moment" % who)
	zoomed_tonight = zoomed_tonight or zoom
	captions.pop(words, str(data["icon"]), str(data["colour"]), str(data["sound"]), false, about, Vector2(-1, -1), Captions.REACTION_SECONDS,
		[] if face.is_empty() else [face], zoom)


## Last time's cliffhanger, watched for all night: the event that answers it (Story.cliffhanger_answered)
## is the biggest moment a night can have, on TV with the red light and the siren.
func watch_cliffhanger(kind: String, facts: Dictionary, about: Variant, _spot: Vector2) -> void:
	if night.cliffhanger.is_empty() or bool(night.cliffhanger["answered"]) or not Story.cliffhanger_answered(night.cliffhanger, kind, facts):
		return
	night.cliffhanger["answered"] = true
	night.stats.story["cliffhanger_answered"] = true
	var who: Array = night.cliffhanger["who"]
	narrate.call("Last time's cliffhanger, answered: \"%s\"" % night.cliffhanger["teaser"])
	for person in who:
		var guest = guest_named.call(str(person))
		if guest != null:
			guest.transcript.append({"action": "Everyone's been wondering about this since last time (\"%s\"), and here it is." % night.cliffhanger["teaser"]})
	event.call("cliffhanger_answered", {"kind": night.cliffhanger["kind"], "cliffhanger": night.cliffhanger["kind"], "name": str(who[0]) if not who.is_empty() else ""}, about)


## A shock (a TV reaction said so): everyone else who heard it is stunned, for their next line.
func stun_listeners(who: String, names: Array) -> void:
	var stunned := Talk.stunned_moment(who)
	for person in names:
		if str(person) == who:
			continue
		if not night.owner.is_empty() and str(person) == str(night.owner["name"]):
			night.owner_stunned = stunned
		else:
			var guest = guest_named.call(str(person))
			if guest != null:
				guest.stunned = stunned


func _validate_reaction(data: Variant, names: Array, items: Array) -> String:
	return Captions.validate_reaction(data, names, items)
