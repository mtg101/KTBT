extends RefCounted
## The regulars at the tent: who's coming in tonight, a new bar's founding regulars (the AI invents
## them), a regular coming in (asked what sort of night they're having, the moments that fit tonight
## offered from their memory book), a line that brings a moment back (a callback), what each
## remembers after their visit and what pairs of them remember of each other at closing (the AI's,
## checked), and the night's end (who's drifting away). The tent's scene seats them, says their lines
## and saves; this asks the AI and keeps what they remember, counted and logged. The working-out is
## in bar/regulars_tonight.gd, the rules in scripts/rules/ (regulars, memories, moments, bonds).
## (Part 11 of splitting visit.gd: see DEVLOG.md, 5 December 2026.)

const FaveTropes = preload("res://scripts/rules/fave_tropes.gd")
const Night = preload("res://scripts/bar/night.gd")
const RegularsTonight = preload("res://scripts/bar/regulars_tonight.gd")
const CounterChats = preload("res://scripts/bar/counter_chats.gd")
const Chat = CounterChats.Chat
const Prompts = preload("res://scripts/ai/prompts.gd")
const Bonds = preload("res://scripts/rules/bonds.gd")
const Looks = preload("res://scripts/rules/looks.gd")
const Memories = preload("res://scripts/rules/memories.gd")
const Menu = preload("res://scripts/rules/menu.gd")
const Moments = preload("res://scripts/rules/moments.gd")
const NightRules = preload("res://scripts/rules/night_rules.gd")
const Orders = preload("res://scripts/rules/orders.gd")
const People = preload("res://scripts/rules/people.gd")
const Plants = preload("res://scripts/rules/plants.gd")
const Regulars = preload("res://scripts/rules/regulars.gd")
const Text = preload("res://scripts/rules/text.gd")
const Hooks = preload("res://scripts/test_hooks.gd")
const DebugLog = preload("res://scripts/debug_log.gd")

var night: Night  # tonight (its stats, events, owner, the AI, the weather...)
var scenery_dice: RandomNumberGenerator  # the bar's own dice (who's coming in tonight)

# The scene's live state and doings (Callables, as the PD's desk has them). A guest is the tent's Guest.
var guests: Callable  # () -> Array: whoever's on a stool
var cat: Callable  # () -> Dictionary: the cat
var cliffhanger: Callable  # () -> Dictionary: last time's cliffhanger, if any
var hours: Callable  # () -> Dictionary: tonight's opening hours ({"open", "close"})
var night_chats: Callable  # () -> Dictionary: tonight's chats between customers
var regulars_due: Callable  # () -> Array: the regulars coming in tonight, soonest first ({"time", "id"}: filled in here)
var is_closed: Callable  # () -> bool: the bar's gone (left, quit, a test tidied it)
var is_stopped: Callable  # () -> bool: the scene's stopping
var narrate: Callable  # (text): a line of narration
var event: Callable  # (kind, facts, about): a night event
var bond_tonights_pairs: Callable  # (): tonight's pairs who chatted, their bonds met
var typing: Callable  # (text): what the typing line says ("" to clear it)


func _init(the_night: Night, dice: RandomNumberGenerator) -> void:
	night = the_night
	scenery_dice = dice


## Picks the moments from a regular's book that fit tonight (who's here, the weather, the cards
## played on them; with embeddings, by meaning) and puts them in the prompts (customer["regular"]
## ["moments_tonight"]).
func _offer_moments(regular: Dictionary, guest, customer: Dictionary) -> void:
	if regular.get("moments", []).is_empty():
		return
	var tags := _tonight_tags(guest)
	var tonight: Array = []
	var model := str(night.ai.settings.get("embed_model", ""))
	var missing := Moments.needing_vectors(regular, model)
	if model != "" and not missing.is_empty():  # (kept offline, before embeddings, or with another model: worked out now)
		var vectors: Array = await _moment_vectors(missing)
		for k in vectors.size():
			Moments.set_vector(missing[k], vectors[k], model)
	if regular.get("moments", []).any(func(m): return str(m.get("vector_model", "")) == model and model != ""):
		tonight = await _embed_tonight(Moments.tonight_queries(guests.call().filter(func(g): return g != guest).map(func(g): return str(g.customer["name"])),
			"%s, %s" % [night.weather, night.day], _cards_on(str(customer.get("name", ""))), Orders.item_names(Regulars.usual_of(regular))))
	var left_out: Array = []
	guest.offered = Moments.pick(regular, tags, night.number, tonight, Moments.PICK, left_out)
	if not left_out.is_empty():
		night.stats.count_moment("too_alike", left_out.size())
	if guest.offered.is_empty():
		return
	customer["regular"]["moments_tonight"] = Array(Moments.prompt_lines(guest.offered, night.number))
	night.stats.count_moment("offered", guest.offered.size())
	if not tonight.is_empty():
		night.stats.count_moment("by_meaning", guest.offered.size())
	DebugLog.say("Memory", "%s may bring back (picked by %s): %s" % [regular["name"], "meaning" if not tonight.is_empty() else "words",
		" / ".join(PackedStringArray(guest.offered.map(func(m): return "%s (night %d)" % [Text.shorten(str(m["text"]), 60), int(m["night"])]))) +
		("; left out as the same story: %d" % left_out.size() if not left_out.is_empty() else "")])


## Tonight's things' vectors (their meaning as numbers, for picking moments: rules/moments.gd),
## or [] when there are no embeddings (offline, no embedding model).
func _embed_tonight(lines: Array) -> Array:
	var vectors: Array = await night.ai.embed(lines, "query")
	if vectors.is_empty() and night.ai.embed_off != "" and not night.ai.offline and not night.stats.moment_counts.has("embed_failed"):
		night.stats.count_moment("embed_failed")
	return vectors


## The titles of the PD's cards played on someone tonight.
func _cards_on(who: String) -> Array:
	return night.events.of_kind("plant_played").filter(func(p): return str(p.get("name", "")) == who).map(func(p): return str(Plants.CARDS.get(str(p.get("card", "")), {}).get("title", "")))


## The vectors of moments about to be kept (one each, in order), or [] without embeddings.
func _moment_vectors(moments: Array) -> Array:
	if moments.is_empty():
		return []
	return await night.ai.embed(moments.map(func(m): return str(m["text"])), "document")


## What's going on tonight, as tags (Moments.tonight_tags): the regulars here, everyone's names,
## the weather, the cards played on this guest.
func _tonight_tags(guest) -> Array:
	var ids: Array = guests.call().map(func(g): return str(g.customer.get("regular_id", ""))).filter(func(i): return i != "")
	var things: Array = guests.call().map(func(g): return str(g.customer["name"]))
	things.append(night.weather_kind)
	for played in night.events.of_kind("plant_played"):
		if str(played.get("name", "")) == str(guest.customer.get("name", "")):
			things.append(str(Plants.CARDS.get(str(played.get("card", "")), {}).get("title", "")))
	return Moments.tonight_tags(ids, things)


## The tags a moment kept tonight gets besides its own words: the weather, the cards played on them.
func _moment_tags(guest) -> Array:
	var things: Array = [night.weather_kind]
	for played in night.events.of_kind("plant_played"):
		if str(played.get("name", "")) == str(guest.customer.get("name", "")):
			things.append(str(Plants.CARDS.get(str(played.get("card", "")), {}).get("title", "")))
	return Moments.tonight_tags([], things)


## Which new facts are the same as the ones kept in other words, by meaning (Memories.FACT_SAME_BY_MODEL):
## news: {name: [regular, kind, the new words]} -> the names that are. Only those the words can't
## tell (Memories.same_fact_words) are asked about, all in one call; none offline or for a model
## with no line measured.
func _facts_the_same(news: Dictionary) -> Array:
	var model := str(night.ai.settings.get("embed_model", ""))
	if Memories.fact_meaning(model) < 0.0:
		return []
	var names: Array = []
	var texts: Array = []
	for each in news:
		var regular: Dictionary = news[each][0]
		var old := Memories.fact_text(regular.get("facts", {}).get(str(news[each][1]), ""))
		var fresh := str(news[each][2])
		if old == "" or fresh == "" or old == fresh or Memories.same_fact_words(old, fresh):
			continue
		names.append(each)
		texts.append_array([old, fresh])
	if names.is_empty():
		return []
	var vectors: Array = await night.ai.embed(texts, "document")
	var same: Array = []
	for k in names.size():
		if vectors.size() == texts.size() and Memories.same_fact_by_meaning(texts[k * 2], texts[k * 2 + 1], Moments.cosine(vectors[k * 2], vectors[k * 2 + 1]), model):
			same.append(names[k])
	return same


## Something the AI said was coming up for someone that the words didn't take as a thread
## (Memories.is_a_thread): counted and noted, to see what the words miss.
func _thread_turned_down(who: String, coming: String) -> void:
	night.stats.threads["turned_down"] = int(night.stats.threads.get("turned_down", 0)) + 1
	DebugLog.say("Threads", "%s's \"%s\" not kept as something coming up (by its words)" % [who, coming])


## A fact reworded tonight (Memories.learn_fact's "reworded"): counted.
func _count_reworded(fact: Dictionary) -> void:
	if int(fact.get("reworded", 0)) == night.number:
		night.stats.facts_reworded += 1


## " (the same fact, reworded)" for a fact reworded tonight, or "".
func _reworded_note(fact: Dictionary) -> String:
	return " (the same fact, reworded)" if int(fact.get("reworded", 0)) == night.number else ""


## Moments kept: counted and noted.
func _moments_kept(whose: String, kept: Array) -> void:
	if kept.is_empty():
		return
	var again := kept.filter(func(m): return int(m.get("again", 0)) == night.number)
	night.stats.count_moment("kept", kept.size() - again.size())
	if not again.is_empty():
		night.stats.count_moment("again", again.size())
	DebugLog.say("Memory", "%s keep%s: %s" % [whose, "" if whose.contains(" and ") else "s", " / ".join(PackedStringArray(kept.map(func(m): return "%s (%s, %d)%s" % [str(m["text"]), str(m["kind"]), int(m["weight"]),
		" (the same as one kept: refreshed)" if again.has(m) else ""])))])


## The words a callback can't hang on (Moments.is_callback): the names of everyone here and the
## owner (each part: "Sang-ho" is "sang" and "ho"), and the menu's.
func _callback_ignore() -> Array:
	var words: Array = []
	for who in guests.call().map(func(g): return str(g.customer["name"])) + [str(night.owner.get("name", "")), str(night.owner.get("title", ""))]:
		words.append_array(Array(Text.words(who)))
	for item in Menu.items():
		words.append_array(Array(Text.words(str(item.get("name", "")))))
	return words


## Whether a line (by the guest, or the owner to them) brings back one of the moments: counted, noted
## and kept as a night event (the ratings' "callback"); the moment rests for a few nights. A shared
## telling word, and with embeddings its meaning close enough too (Moments.by_meaning): then the
## line's vector is waited for here, never by the talk (the callers don't await this).
func check_callback(guest, text: String, by_owner: bool, moments: Array, on_camera: bool) -> void:
	if moments.is_empty():
		return
	var candidates := Moments.callback_candidates(text, moments, _callback_ignore(), night.number)  # (each moment once a night)
	if candidates.is_empty():
		return
	var model := str(night.ai.settings.get("embed_model", ""))
	var line_vector := PackedFloat32Array()
	if Moments.callback_meaning(model) >= 0.0 and candidates.any(func(m): return str(m.get("vector_model", "")) == model):
		var vectors: Array = await night.ai.embed([text], "query")
		if is_closed.call():
			return
		if not vectors.is_empty():
			line_vector = vectors[0]
	var found := Moments.by_meaning(line_vector, candidates, model)
	var moment: Dictionary = found["moment"]
	if moment.is_empty():
		night.stats.count_moment("not_by_meaning")
		night.stats.callback_scores.append({"score": snappedf(float(found["score"]), 0.01), "kept": false,
			"moment": Text.shorten(str(candidates[0]["text"]), 60), "line": Text.shorten(text, 60)})
		DebugLog.say("Memory", "not a callback, by meaning (%.2f, under %.2f): %s's \"%s\" and \"%s\"" % [float(found["score"]), Moments.callback_meaning(model),
			str(night.owner["name"]) if by_owner else str(guest.customer["name"]), Text.shorten(str(candidates[0]["text"]), 60), Text.shorten(text, 60)])
		return
	if int(moment.get("recalled", -1)) == night.number:  # (another line brought it back while this one was checked)
		return
	Moments.brought_back(moment, night.number)
	var regular := RegularsTonight.find(Game.bar, str(guest.customer.get("regular_id", "")))  # (the same moment in their own book, rested too)
	for mine in regular.get("moments", []):
		if str(mine["text"]) == str(moment["text"]) and int(mine["night"]) == int(moment["night"]):
			Moments.brought_back(mine, night.number)
	guest.called_back = true
	night.stats.count_moment("called_back")
	if on_camera:
		night.stats.count_moment("on_camera")
	if by_owner:
		night.stats.count_moment("by_owner")
	var who := str(night.owner["name"]) if by_owner else str(guest.customer["name"])
	if bool(found["by_meaning"]):
		night.stats.count_moment("callback_by_meaning")
		night.stats.callback_scores.append({"score": snappedf(float(found["score"]), 0.01), "kept": true,
			"moment": Text.shorten(str(moment["text"]), 60), "line": Text.shorten(text, 60)})
	DebugLog.say("Memory", "a callback%s%s: %s brought back night %d's \"%s\" with \"%s\"" % [" on camera" if on_camera else "",
		(" (by meaning %.2f)" % float(found["score"])) if bool(found["by_meaning"]) else "", who, int(moment["night"]), Text.shorten(str(moment["text"]), 80), Text.shorten(text, 80)])
	event.call("callback", {"name": str(guest.customer["name"]), "by_owner": by_owner, "on_camera": on_camera, "night_from": int(moment["night"])}, guest.node)


func _day_index() -> int:
	return maxi(0, NightRules.DAYS.find(night.day))


## A new bar's two founding regulars: the game decides who they'll be (gender, look, role,
## how long and how often, their usual), and the AI invents them. Saved with the bar.
func make_founding_regulars() -> void:
	var roles: Array = Regulars.ROLES.keys()
	roles.shuffle()
	var taken: Array = [str(night.owner["name"])]
	var made: Array = []
	for i in 2:
		var gender := People.game_gender(randf())
		var look := Looks.pick_look(gender if gender != "non-binary" else ["woman", "man"].pick_random(), Looks.pick_age_range(randf()), "")
		var habit: Array = Regulars.HABITS.pick_random()
		var years := randi_range(2, 12)
		var since := "for %d years" % years
		var usual: Array = [_menu_pick("drink"), _menu_pick("main")]
		typing.call("The casting team are finding the regulars...")
		var reply: Dictionary = await night.ai.ask_json(
			Prompts.founding_regular_messages(night.owner, str(Game.bar["name"]), gender, look, str(roles[i]), since, str(habit[0]), usual, taken),
			_validate_founding.bind(taken, gender, str(look["age_range"])), {"temperature": 0.9},
			{"purpose": "founding_regular", "taken": taken.duplicate(), "gender": gender, "look": look})
		typing.call("")
		if is_stopped.call():
			return
		if reply.is_empty():
			continue  # one fewer: the bar still opens
		var days: Array = range(7)
		days.shuffle()
		var regular := {
			"id": "%s-founding" % str(reply["name"]).to_lower().replace(" ", "-"),
			"founding": true, "role": roles[i], "since": since, "habit": habit[0],
			"history": reply["history"], "owner_knows": reply["owner_knows"], "knows_of_owner": reply["knows_of_owner"],
			"visits": roundi(years * 52 * float(habit[2])), "first_night": 0, "last_night": 0,
			"pull": Regulars.FOUNDING_PULL, "favourite_days": days.slice(0, int(habit[1])),
			"usual_hour": randi_range(19 * 60, 23 * 60), "orders": [], "usual": usual,
			"look": look, "introduced": false,
		}
		for key in ["name", "hangul", "gender", "age", "job", "speech_style", "appearance", "mbti", "tti"]:
			regular[key] = reply.get(key, "")
		FaveTropes.fill_in(regular, randf(), int(Time.get_date_dict_from_system()["year"]))
		made.append(regular)
		taken.append(str(reply["name"]))
	# Founding regulars and the owner go back years (old friends, on first-name terms); the two of
	# them have known each other for years too (first names, not yet close).
	for regular in made:
		var bond := Bonds.between(Game.bar, Bonds.OWNER, str(regular["id"]), "founding")
		bond["meetings"] = int(regular["visits"])
		Bonds.learn_name(bond, Bonds.OWNER)
		Bonds.learn_name(bond, str(regular["id"]))
	for i in made.size():
		for j in range(i + 1, made.size()):
			var bond := Bonds.between(Game.bar, str(made[i]["id"]), str(made[j]["id"]), "regulars for years")
			bond["meetings"] = 20
			Bonds.learn_name(bond, str(made[i]["id"]))
			Bonds.learn_name(bond, str(made[j]["id"]))
	Game.bar["regulars"] = made
	Game.save()  # (they're introduced when they first come in: see _back_text)


func _validate_regular_tonight(data: Variant) -> String:
	return People.validate_regular_tonight(data)


func _validate_founding(data: Variant, taken: Array, gender: String, age_range: String) -> String:
	return People.validate_founding_regular(data, taken, gender, age_range)


func _menu_pick(kind: String) -> String:
	var choices: Array = Menu.items().filter(func(item): return (item.get("kind", "") == "drink") if kind == "drink" else (item.get("portion", "") == "main"))
	return str(choices.pick_random()["id"])


## Who's coming in tonight (see RegularsTonight.plan).
func plan_regulars_tonight() -> void:
	regulars_due.call().clear()
	regulars_due.call().append_array(RegularsTonight.plan(Game.bar, night.number, _day_index(), cliffhanger.call(), scenery_dice, hours.call()))
	for due in regulars_due.call():
		if due.has("with"):
			night.stats.closeness["together"] = int(night.stats.closeness.get("together", 0)) + 1
			DebugLog.say("Regulars", "%s's coming in around the same time as their friend %s" % [RegularsTonight.find(Game.bar, str(due["id"])).get("name", due["id"]), RegularsTonight.find(Game.bar, str(due["with"])).get("name", due["with"])])


## A regular comes in: not reinvented, just asked what sort of night they're having.
func regular_tonight(regular: Dictionary, guest) -> Dictionary:
	var customer := {}
	FaveTropes.fill_in(regular, randf(), int(Time.get_date_dict_from_system()["year"]))  # (a regular from before MBTIs gets one, kept from now on)
	for key in ["name", "hangul", "gender", "age", "job", "speech_style", "appearance", "mbti", "tti"]:
		customer[key] = regular.get(key, "")
	if regular.get("face", {}) is Dictionary and not (regular.get("face", {}) as Dictionary).is_empty():
		customer["face"] = (regular["face"] as Dictionary).duplicate()  # (a face of their own: _own_face)
	customer["look"] = Regulars.dressed_for(regular.get("look", {}), night.weather_kind)
	customer["regular"] = RegularsTonight.facts(Game.bar, regular, night.number)
	customer["regular_id"] = regular["id"]
	await _offer_moments(regular, guest, customer)
	DebugLog.say("Carried in", "%s: %s" % [regular["name"], RegularsTonight.carried_in(Game.bar, regular)])
	var thread := Memories.open_thread(regular)
	if not thread.is_empty():  # (something they mentioned last time: the owner asks how it went)
		guest.thread_moment = Memories.thread_note(thread, night.number)
		thread["asked"] = int(thread["asked"]) + 1
		night.stats.threads["asked"] = int(night.stats.threads.get("asked", 0)) + 1
		DebugLog.say("Threads", "%s mentioned %s on night %d: the owner might ask" % [regular["name"], thread["text"], int(thread["night"])])
	typing.call("%s is back..." % regular["name"])
	var tonight: Dictionary = await night.ai.ask_json(
		Prompts.regular_tonight_messages(night.day, guest.arrived, night.weather, customer),
		_validate_regular_tonight, {"temperature": 0.9}, {"purpose": "regular_tonight", "urgent": true, "name": regular["name"]})
	typing.call("")
	if is_closed.call():  # (the bar closed while it was waiting)
		return {}
	if tonight.is_empty():
		tonight = {"mood": "glad to be back", "reason": "It's been a while, and this is where they unwind."}
	customer["mood"] = tonight["mood"]
	customer["reason"] = tonight["reason"]
	return customer


## After someone pays: a regular's visit is added to their record; anyone else might become
## a regular, from how the visit went. Saved with the bar.
func after_visit(guest) -> void:
	var owner_lines: int = guest.transcript.filter(func(e): return e.has("text")).size()
	var verdict := Regulars.game_verdict(owner_lines, guest.chatted, guest.quick_greeting, guest.company)
	var rushed := Regulars.rushed(guest.quick_greeting, owner_lines)
	# What each of them will remember, and how the night went for them: the AI's verdict, from
	# the dialogue (the game's own is the fallback).
	var memory := {}
	if Hooks.memories:
		memory = await _remember(guest, verdict)
		if is_closed.call():
			return
		if not memory.is_empty():
			verdict = str(memory["night"])
	night.stats.verdicts[verdict] = int(night.stats.verdicts.get(verdict, 0)) + 1
	var said := " ".join(PackedStringArray(guest.transcript.filter(func(e): return e.has("text")).map(func(e): return str(e["text"])))).to_lower()
	var regular := RegularsTonight.find(Game.bar, str(guest.customer.get("regular_id", "")))
	if not regular.is_empty():
		regular["visits"] = int(regular.get("visits", 0)) + 1
		regular["last_night"] = night.number
		var orders: Array = regular.get("orders", [])
		orders.append(guest.first_order.duplicate())
		regular["orders"] = orders.slice(-5)
		regular["pull"] = Regulars.pull_after_visit(float(regular["pull"]), verdict, rushed)
		night.stats.regulars_in += 1
	else:
		if str(guest.customer.get("star", "")) != "":
			return  # (a booked star's a cameo: never a regular, rules/guests.gd)
		var roll := Hooks.regular_roll_override if Hooks.regular_roll_override >= 0.0 else randf()
		if not Regulars.becomes_regular(verdict, rushed, roll):
			return
		regular = Regulars.new_regular(guest.customer, guest.customer.get("look", {}), guest.first_order, night.number, _day_index(), guest.arrived_minutes, randf())
		RegularsTonight.all(Game.bar).append(regular)
		var they: String = {"woman": "she'll", "man": "he'll"}.get(str(guest.customer.get("gender", "")), "they'll")
		narrate.call("%s looks like %s be back." % [guest.customer["name"], they])
		event.call("became_regular", {"gender": str(guest.customer.get("gender", "")), "name": str(guest.customer["name"])}, guest.node)
	var bond := Bonds.between(Game.bar, Bonds.OWNER, str(regular["id"]))
	Bonds.meet(bond, night.number)
	if str(memory.get("towards_owner", "")) == "warmer":
		bond["warmth"] = int(bond.get("warmth", 0)) + 1  # (for friendlier terms)
	if not memory.is_empty():
		var vectors: Array = await _moment_vectors(memory.get("moments", []))
		var news := {}
		for key in Memories.STICKING:
			news[key] = [regular, key, str(memory.get(key, ""))]
		var same := await _facts_the_same(news)
		if is_closed.call():
			return
		var changed := RegularsTonight.remember(Game.bar, regular, night.number, memory, _heard(guest), _moment_tags(guest), vectors, str(night.ai.settings.get("embed_model", "")), same)
		_moments_kept(str(guest.customer["name"]), changed["moments"])
		for key in changed["facts"]:
			var fact: Dictionary = regular["facts"][key]
			night.stats.record_fact(key, fact["known_by"])
			_count_reworded(fact)
			DebugLog.say("Facts", "%s's %s, \"%s\"%s (known by %s)" % [guest.customer["name"], key, fact["text"], _reworded_note(fact), ", ".join(PackedStringArray(fact["known_by"].map(func(w): return "the owner" if w == Bonds.OWNER else str(RegularsTonight.find(Game.bar, str(w)).get("name", w))))) if not fact["known_by"].is_empty() else "only them"])
		if changed["thread_closed"]:
			night.stats.threads["closed"] = int(night.stats.threads.get("closed", 0)) + 1
			DebugLog.say("Threads", "%s said how it went: %s" % [guest.customer["name"], memory["followed_up"]])
		if changed["thread_opened"]:
			night.stats.threads["opened"] = int(night.stats.threads.get("opened", 0)) + 1
			DebugLog.say("Threads", "%s has something coming up: %s" % [guest.customer["name"], memory["coming_up"]])
		elif str(memory.get("coming_up", "")) != "":
			_thread_turned_down(str(guest.customer["name"]), str(memory["coming_up"]))
	night.stats.threads["dropped"] = int(night.stats.threads.get("dropped", 0)) + Memories.drop_stale(regular, night.number)
	# Names, once they've been said (the full name, or the given name).
	if _name_said(str(guest.customer["name"]), said):
		Bonds.learn_name(bond, Bonds.OWNER)
	if _name_said(str(night.owner["name"]), said):
		Bonds.learn_name(bond, str(regular["id"]))
	Game.save()
	count_regulars()


## The after-visit AI call: what the owner and the customer will each remember, the things
## about them that stick (only from what they actually said), and the verdict. {} if the AI
## couldn't.
func _remember(guest, game_verdict: String) -> Dictionary:
	var who := str(guest.customer["name"])
	var theirs := PackedStringArray()
	for entry in guest.transcript + guest.chat_lines:
		if entry.has("text") and str(entry.get("speaker", "")) == who:
			theirs.append(str(entry["text"]))
	var said := " ".join(theirs).to_lower()
	var everything := " ".join(PackedStringArray((guest.transcript + guest.chat_lines).filter(func(e): return e.has("text")).map(func(e): return str(e["text"])))).to_lower()
	var memory: Dictionary = await night.ai.ask_json(
		Prompts.memory_messages(night.owner, guest.customer, guest.transcript, guest.chat_lines, str(guest.customer.get("regular", {}).get("thread", ""))),
		validate_memory.bind(said, _not_facts(), everything), {"temperature": 0.4}, {"purpose": "memory", "verdict": game_verdict, "lines": Array(theirs)})
	if is_closed.call():  # (the bar closed while it was waiting)
		return {}
	if memory.is_empty():
		night.stats.memories_failed += 1
	return memory


## Where the things a customer said tonight were heard, and by whom (for who knows which facts:
## Memories.who_heard): their talk with the owner (the owner), and each of their chat lines
## (whoever else was in that chat: regulars by id, the owner if they'd joined in).
func _heard(guest) -> Array:
	var who := str(guest.customer["name"])
	var heard: Array = [{"text": " ".join(PackedStringArray(guest.transcript.filter(func(e): return e.has("text") and str(e.get("speaker", "")) == who).map(func(e): return str(e["text"])))).to_lower(), "by": [Bonds.OWNER]}]
	for entry in guest.chat_lines:
		if str(entry.get("speaker", "")) == who:
			heard.append({"text": str(entry["text"]).to_lower(), "by": entry.get("heard_by", [])})
	return heard


## At closing (so it never takes the owner's voice mid-night): each pair of regulars who chatted
## tonight (newcomers who became regulars included) remember each other, from what was said: a
## memory each in their bond, a fact each (known by whoever heard it), anything coming up.
func regulars_remember_each_other() -> void:
	bond_tonights_pairs.call()
	if not Hooks.memories:
		return
	for pair in RegularsTonight.chat_pairs(Game.bar, night_chats.call().values()):
		var a: Dictionary = pair["a"]
		var b: Dictionary = pair["b"]
		typing.call("%s and %s remember the night..." % [a["name"], b["name"]])
		var memory: Dictionary = await night.ai.ask_json(Prompts.pair_memory_messages(a, b, pair["lines"]),
			_validate_pair_memory.bind(RegularsTonight.said_by(pair, a), RegularsTonight.said_by(pair, b), _not_facts()), {"temperature": 0.4},
			{"purpose": "pair_memory", "first": str(a["name"]), "second": str(b["name"])})
		typing.call("")
		if is_stopped.call() or str(Game.bar.get("id", "")) == "":
			return
		if memory.is_empty():
			night.stats.pair_memories["failed"] = int(night.stats.pair_memories.get("failed", 0)) + 1
			continue
		night.stats.pair_memories["saved"] = int(night.stats.pair_memories.get("saved", 0)) + 1
		var vectors: Array = await _moment_vectors(memory.get("moments", []))
		var same := await _facts_the_same({"first": [a, str(memory.get("first_fact_kind", "")), str(memory.get("first_fact", ""))],
			"second": [b, str(memory.get("second_fact_kind", "")), str(memory.get("second_fact", ""))]})
		if is_stopped.call() or str(Game.bar.get("id", "")) == "":
			return
		var changed := RegularsTonight.remember_pair(Game.bar, pair, night.number, memory, [night.weather_kind], vectors, str(night.ai.settings.get("embed_model", "")), same)
		_moments_kept("%s and %s" % [a["name"], b["name"]], changed["moments"])
		DebugLog.say("Regulars remember each other", "%s: \"%s\" · %s: \"%s\"" % [a["name"], memory["first_remembers"], b["name"], memory["second_remembers"]])
		for learned in changed["facts"]:
			var fact: Dictionary = learned[0]["facts"][learned[1]]
			night.stats.record_fact(learned[1], fact["known_by"])
			_count_reworded(fact)
			DebugLog.say("Facts", "%s's %s, \"%s\"%s (known by %s, from a chat)" % [learned[0]["name"], learned[1], fact["text"], _reworded_note(fact), ", ".join(PackedStringArray(fact["known_by"].map(func(w): return "the owner" if w == Bonds.OWNER else str(RegularsTonight.find(Game.bar, str(w)).get("name", w)))))])
		for opened in changed["threads"]:
			night.stats.threads["between"] = int(night.stats.threads.get("between", 0)) + 1
			DebugLog.say("Threads", "%s has something coming up (said in a chat): %s" % [opened[0]["name"], opened[1]])
		for side in [["first", a], ["second", b]]:
			var coming := str(memory.get(side[0] + "_coming_up", ""))
			if coming != "" and not Memories.is_a_thread(coming):
				_thread_turned_down(str(side[1]["name"]), coming)
	Game.save()


func _validate_pair_memory(data: Variant, first_said: String, second_said: String, not_facts: Array) -> String:
	var problem := Memories.validate_pair_memory(data, first_said, second_said, not_facts)
	if problem == "":
		data["moments"] = Moments.checked(data.get("moments", []), first_said + " " + second_said, not_facts)
	return problem


## (everything: all that was said in their visit, the owner's lines too, lower case: what their
## moments must come from, Moments.checked.)
func validate_memory(data: Variant, said: String, not_facts: Array = [], everything: String = "") -> String:
	var problem := Memories.validate_memory(data, said, not_facts)
	if problem == "":
		data["moments"] = Moments.checked(data.get("moments", []), everything if everything != "" else said, not_facts)
	return problem


## Words that make a "fact" not one about their life: the show (a PD's call isn't a worry of
## theirs), and the tent's cat (not their pet). See Memories.NOT_FACTS for the rest.
func _not_facts() -> Array:
	var words: Array = ["pd", "the show", "camera", "producer", "episode"]
	if not cat.call().is_empty():
		words.append(str(cat.call().get("name", "")).to_lower())
	return words


func _name_said(full: String, said: String) -> bool:
	return RegularsTonight.name_said(full, said)


## The night's over: regulars who didn't come drift a little further away; anyone who's
## drifted too far isn't a regular any more (see RegularsTonight.fade).
func fade_regulars() -> void:
	for gone in RegularsTonight.fade(Game.bar, night.number):
		night.stats.faded_regulars += 1
		narrate.call("%s hasn't been in for a long while." % gone)
	count_regulars()


## The regulars, for the stats panel and log.
func count_regulars() -> void:
	var counted := RegularsTonight.pulls(Game.bar)
	night.stats.regular_pulls = counted["pulls"]
	night.stats.founding_regulars = int(counted["founding"])
	night.stats.bonds = Bonds.count_by_level(Game.bar)
