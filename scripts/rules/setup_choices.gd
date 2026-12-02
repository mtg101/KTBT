extends RefCounted
## The production meeting's choices (ui/show_setup.gd), beyond where the show starts: what each
## can be, the game's own picks, and putting them onto the bar. Kept as one dictionary, the
## setup: {"rung", "relation" (the niece or nephew behind the camera: "" the game's pick),
## "episodes" (a season's length), "content" (rules/content_setting.gd), "owner" ({"gender",
## "age", "type"}: "" for each is "Surprise me"), "look" ({"sign", "shape", "tarp", "touch"}: ""
## the AI's own)}. A new bar's meeting chooses them all; the meeting at a new season only the
## season's length and the content setting (the rest belong to the bar, and are shown locked).
## The owner's picks change who's invented, so a change after they've been made recasts them
## (the tent goes up again: visit.gd _recast_owner); the bar's look is laid over the AI's choice.
## (Part of the game's rules: pure functions and the tables they use. See ARCHITECTURE.md.)

const Ladder = preload("res://scripts/rules/ladder.gd")
const BarLook = preload("res://scripts/rules/bar_look.gd")
const ContentSetting = preload("res://scripts/rules/content_setting.gd")

## A season's length, in nights (episodes): 4 for a quick season, 8 the show's own.
const SEASON_LENGTHS := [4, 8, 12, 16]
const DEFAULT_LENGTH := Ladder.EPISODES

## Behind the camera: "" leaves it to the game (by the bar, as it always was).
const RELATIONS := {"": "The game's pick", "niece": "The niece", "nephew": "The nephew"}

## The owner's kind. Gender (and so their title: Prompts.OWNER_ADDRESS), an age band
## (Looks.OWNER_AGES), and a type the AI's told to make them (its archetype): "" is Surprise me.
const OWNER_GENDERS := {"": "Surprise me", "woman": "A woman (Ajumma)", "man": "A man (Ajusshi)"}
const OWNER_AGE_BANDS := ["40s", "50s", "60s", "70s"]
const OWNER_TYPES := {
	"warm": {"name": "Warm", "prompt": "warm and parental: feeds everyone, worries about whether they've eaten, remembers everyone's troubles"},
	"gruff": {"name": "Gruff", "prompt": "gruff on the outside, soft underneath: scolds customers, then quietly looks after them"},
	"quiet": {"name": "Quiet", "prompt": "quiet and watchful, with a past they don't talk about: says little, but the one line they say lands"},
	"chatty": {"name": "Chatty", "prompt": "a talker who knows everyone's business on the street, and shares it"},
	"office": {"name": "Ex-office worker", "prompt": "left a company job (and its hoesik) to run the tent, and has never once missed it"},
	"ex_something": {"name": "Ex-something", "prompt": "the ex-something (a chef, a gangster, an idol trainee, an athlete) who left it all behind"},
}

## The bar's look: one of each of BarLook's, or "" for the AI's own choice.
const LOOK_PARTS := ["sign", "shape", "tarp", "touch"]


## The game's own picks: the meeting opens with these.
static func defaults(rung: String = Ladder.FIRST) -> Dictionary:
	return {"rung": rung, "relation": "", "episodes": DEFAULT_LENGTH, "content": ContentSetting.DEFAULT,
		"owner": {"gender": "", "age": "", "type": ""}, "look": {"sign": "", "shape": "", "tarp": "", "touch": ""}}


## A setup with anything missing or unknown put right (a save's, or one from before a choice).
static func tidy(setup: Dictionary) -> Dictionary:
	var out := defaults(str(setup.get("rung", Ladder.FIRST)))
	out["relation"] = str(setup.get("relation", "")) if RELATIONS.has(str(setup.get("relation", ""))) else ""
	out["episodes"] = season_length(setup.get("episodes", DEFAULT_LENGTH))
	out["content"] = ContentSetting.of(setup.get("content", ContentSetting.DEFAULT))
	var owner: Dictionary = setup.get("owner", {})
	out["owner"]["gender"] = str(owner.get("gender", "")) if OWNER_GENDERS.has(str(owner.get("gender", ""))) else ""
	out["owner"]["age"] = str(owner.get("age", "")) if OWNER_AGE_BANDS.has(str(owner.get("age", ""))) else ""
	out["owner"]["type"] = str(owner.get("type", "")) if OWNER_TYPES.has(str(owner.get("type", ""))) else ""
	var look: Dictionary = setup.get("look", {})
	for part in LOOK_PARTS:
		var picked := str(look.get(part, ""))
		out["look"][part] = picked if look_options(part).has(picked) else ""
	return out


## A season's length: one of SEASON_LENGTHS (anything else: the show's own 8).
static func season_length(value: Variant) -> int:
	var nights := int(value)
	return nights if SEASON_LENGTHS.has(nights) else DEFAULT_LENGTH


## A part of the bar's look's choices, by id (BarLook's tables).
static func look_options(part: String) -> Array:
	match part:
		"sign":
			return BarLook.SIGN_STYLES.keys()
		"shape":
			return BarLook.TENT_SHAPES.keys()
		"tarp":
			return BarLook.BAR_TARPS.keys()
		"touch":
			return BarLook.BAR_TOUCHES.keys()
	return []


## A look part's choice in words: "Wood", "Red stripes", "String lights", "Peaked".
static func look_words(id: String) -> String:
	return id.replace("_", " ").capitalize() if id != "" else "Surprise me"


## The owner the game makes, with the PD's picks: {"gender", "age_range"}. rolled_gender and
## rolled_age: the game's own rolls, as it always made them (Surprise me keeps them).
static func owner_kind(picks: Dictionary, rolled_gender: String, rolled_age: String) -> Dictionary:
	var gender := str(picks.get("gender", ""))
	var age := str(picks.get("age", ""))
	return {"gender": gender if gender != "" else rolled_gender, "age_range": age if age != "" else rolled_age}


## The owner's type for their prompt, or "" (Surprise me: the AI's own).
static func owner_type_prompt(picks: Dictionary) -> String:
	return str(OWNER_TYPES.get(str(picks.get("type", "")), {}).get("prompt", ""))


## Whether an owner already made is what's picked (each pick met, or Surprise me): a change means
## they're recast. owner: as kept ({"gender", "look": {"age_range"}, "kind": their type}).
static func owner_fits(owner: Dictionary, picks: Dictionary) -> bool:
	if owner.is_empty():
		return false
	var gender := str(picks.get("gender", ""))
	var age := str(picks.get("age", ""))
	var kind := str(picks.get("type", ""))
	return (gender == "" or gender == str(owner.get("gender", ""))) \
		and (age == "" or age == str(owner.get("look", {}).get("age_range", ""))) \
		and (kind == "" or kind == str(owner.get("kind", "")))


## The bar's look with the PD's picks laid over the AI's choice ({"hangul", "tarp", "sign",
## "shape", "touches"}); a touch picked is the bar's one touch.
static func with_look(look: Dictionary, picks: Dictionary) -> Dictionary:
	var out := look.duplicate(true)
	for part in ["sign", "shape", "tarp"]:
		if str(picks.get(part, "")) != "":
			out[part] = str(picks[part])
	if str(picks.get("touch", "")) != "":
		out["touches"] = [str(picks["touch"])]
	return out


## Whether any of the look's picked (so it's laid over the AI's).
static func look_picked(picks: Dictionary) -> bool:
	for part in LOOK_PARTS:
		if str(picks.get(part, "")) != "":
			return true
	return false


## The owner's picks in words, for the call sheet and the notes: "a woman in her 60s, gruff", or
## "Surprise me".
static func owner_words(picks: Dictionary) -> String:
	var gender := str(picks.get("gender", ""))
	var age := str(picks.get("age", ""))
	var kind := str(picks.get("type", ""))
	if gender == "" and age == "" and kind == "":
		return "Surprise me"
	var who := ("a " + gender) if gender != "" else "someone"
	if age != "":
		who += " in %s %s" % [{"woman": "her", "man": "his"}.get(gender, "their"), age]
	if kind != "":
		who += ", " + str(OWNER_TYPES[kind]["name"]).to_lower()
	return who


## What changed from the game's picks, in a line for the notes and the transcript: "a 4-night
## season; Late night (19); the nephew filming; the owner: a man, gruff; the bar: neon sign".
## "" if nothing did.
static func changes_text(setup: Dictionary) -> String:
	var tidied := tidy(setup)
	var said := PackedStringArray()
	if int(tidied["episodes"]) != DEFAULT_LENGTH:
		said.append("a %d-night season" % int(tidied["episodes"]))
	if str(tidied["content"]) != ContentSetting.DEFAULT:
		said.append(ContentSetting.name_of(str(tidied["content"])))
	if str(tidied["relation"]) != "":
		said.append("the %s filming" % tidied["relation"])
	if owner_words(tidied["owner"]) != "Surprise me":
		said.append("the owner: " + owner_words(tidied["owner"]))
	if look_picked(tidied["look"]):
		var parts := PackedStringArray()
		for part in LOOK_PARTS:
			if str(tidied["look"][part]) != "":
				var words := look_words(str(tidied["look"][part])).to_lower()
				parts.append(words if part == "touch" else "%s %s" % [words, "sign" if part == "sign" else "cover"])
		said.append("the bar: " + ", ".join(parts))
	return "; ".join(said)
