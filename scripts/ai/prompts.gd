extends RefCounted
## Prompt text sent to the local LLM.
## This is creative writing rather than code: CC BY-SA 4.0 (see LICENSE-ASSETS.md).

const ShowSeasons = preload("res://scripts/rules/show_seasons.gd")
const BarLook = preload("res://scripts/rules/bar_look.gd")
const Captions = preload("res://scripts/rules/captions.gd")
const Groups = preload("res://scripts/rules/groups.gd")
const CatRules = preload("res://scripts/rules/cat_rules.gd")
const Looks = preload("res://scripts/rules/looks.gd")
const Memories = preload("res://scripts/rules/memories.gd")
const Moments = preload("res://scripts/rules/moments.gd")
const Menu = preload("res://scripts/rules/menu.gd")
const Orders = preload("res://scripts/rules/orders.gd")
const People = preload("res://scripts/rules/people.gd")
const Story = preload("res://scripts/rules/story.gd")
const Talk = preload("res://scripts/rules/talk.gd")
const Seasons = preload("res://scripts/rules/seasons.gd")
const Catalogue = preload("res://scripts/rules/catalogue.gd")
const DishArt = preload("res://scripts/rules/dish_art.gd")
const Signatures = preload("res://scripts/rules/signatures.gd")
const FIRST_SNOW := Seasons.FIRST_SNOW
const Text = preload("res://scripts/rules/text.gd")
const FaveTropes = preload("res://scripts/rules/fave_tropes.gd")
const ContentSetting = preload("res://scripts/rules/content_setting.gd")
const Regulars = preload("res://scripts/rules/regulars.gd")
const Socials = preload("res://scripts/rules/socials.gd")
const Viewers = preload("res://scripts/rules/viewers.gd")
const NextTime = preload("res://scripts/rules/next_time.gd")
const Glossary = preload("res://scripts/rules/glossary.gd")
const Names = preload("res://scripts/rules/names.gd")
const Leads = preload("res://scripts/rules/leads.gd")
const CaptionBank = preload("res://scripts/rules/caption_bank.gd")

const STYLE_GUIDE := """You are the writers' room for KTBT (Korean Tent Bar Tropes), a cosy simulation set in a pojangmacha: a street tent bar under a Seoul overpass. Plastic stools, green bottles on every table, steam rising off the pots, bare bulbs swinging in the wind.

Everyone you invent belongs in a K-drama. Lean into the familiar tropes, but make each character feel like a real person rather than a cliche.

Owner types that fit (riff on these, don't copy them):
- the gruff-but-soft ajumma who scolds customers for not eating properly
- the quiet ajusshi with a mysterious past who gives one line of perfect advice
- the ex-something (gangster, chef, idol trainee) who left it all behind

Customer types that fit (riff on these, don't copy them):
- salarymen escaping a hoesik (company dinner)
- a newly dumped office worker drinking alone
- exhausted nurses after a night shift
- a chaebol heir in disguise
- students celebrating the end of exams
- a taxi driver on his break
- old friends reuniting after years apart
- someone working up the courage to confess their feelings

Who turns up should suit the hour: the after-work crowd early in the evening, night-shift workers and lonely stragglers in the small hours.

Food is love here: Koreans love watching someone enjoy their food, and praising a good appetite, guessing a dish must be good from the look of it, or asking whether someone's eaten properly are all ways of caring.

Sarcasm, the sageuk way: someone acting grand or bossy gets a royal title back, the joke in picking it: "Ye, jeonha" (Yes, Your Majesty) for a friend acting like a king; "jeoha" (only the crown prince) for a pompous older man playing the chaebol, knocked down a rank; "mama" for a woman; "daebi mama" (the Queen Dowager) or "daewang daebi mama" (the Grand Queen Dowager) for a rude older woman trying to act young. Between friends it's said to their face; at a rude stranger it's only muttered behind their back. It's about how they act, never how they look.

Tone: warm, melodramatic, a little melancholy, with humour mixed in. Late-night honesty, unspoken feelings, "just one more bottle".

Never use a real person, brand, product, TV show, film, song or game by name: no celebrities, TV chefs, idols or actors, no brands of drink, coffee or snacks, no shops or chains. Describe them instead: "a TV chef", "mix coffee from the vending machine", "that cooking show", "the convenience store"."""

## The writers' room guide, with the show's content setting's note (none at Standard).
static func style_guide() -> String:
	var note := ContentSetting.prompt_note()
	return STYLE_GUIDE if note == "" else STYLE_GUIDE + "\n\n" + note


const DIALOGUE_RULES := """You write one line of dialogue at a time for a scene at the tent. Stay in character. Show feelings through what people say and small actions, not by explaining them. Keep it natural: people at a tent bar talk in short, plain sentences.

They're speaking Korean, which we show in English: everyone speaks fluent, natural English in their own voice (blunt, rambling, slangy, whatever suits them), never broken English.

Write in English. People can drop in the odd Korean word or exclamation that Western fans of K-dramas would know, the way people really do: aigoo at a bother or a sore back, mwo?! or mworago?! when they can't believe their ears, heol when they're stunned, jinjja? for really?, daebak at something amazing, hwaiting to cheer someone on, jjan for a toast. Now and then, not in every line. Never whole sentences in Korean or romanised Korean, and never translations in brackets. No Korean grammar in English letters either: not "jigeum" (now), "hamnida", "juseyo" (please), "eotteon" (which) or words ending "-seyo" or "-nida": say it in English."""


## How customers address the owner. The game fixes the owner's title by gender (it's a
## game fact, not something the AI chooses). Customers may use the title or one of the
## alternatives, all of which work for any customer speaking to an older stranger.
## Terms like oppa, hyung, nuna and eonni depend on who's speaking, so they're ruled out.
const OWNER_ADDRESS := {
	"woman": {"title": "Ajumma", "also": "Imo, Sajangnim or Eomeoni"},
	"man": {"title": "Ajusshi", "also": "Samchon or Sajangnim"},
}


## Messages asking the AI to invent the tent's owner.
## The game decides whether the owner is a woman or a man (and so their title);
## the AI invents the rest.
## look: how the game has decided the owner looks (Looks.pick_look), including their age range.
## kind: the kind of owner the PD cast in the production meeting (SetupChoices.OWNER_TYPES), or "".
static func owner_messages(gender: String, look: Dictionary = {}, kind: String = "") -> Array:
	var title: String = OWNER_ADDRESS[gender]["title"]
	var ages := "a whole number, 40 or older"
	var seen := ""
	if kind != "":
		seen += "\n\nThe show's PD has cast them as this kind of owner, so their archetype, personality and way of talking must fit it: %s." % kind
	if not look.is_empty():
		var band: Array = Looks.AGE_RANGES[look["age_range"]]
		ages = "a whole number from %d to %d" % [maxi(40, int(band[0])), int(band[1])]
		seen += "\n\nHow they look (the game has decided this, so keep to it): %s. Let it shape who they are." % look_text_for(look)
	var request := """Invent the owner of this pojangmacha. The owner is a %s, and customers call them "%s". They've run the tent for years, and every regular knows them. Everything about them (archetype, appearance) must fit a %s.%s

Reply with ONLY a JSON object with exactly these keys:
- "name": their Korean name in English letters, family name first
- "hangul": the same name in Korean letters (Hangul), e.g. "박미숙" for Park Mi-sook
- "age": %s
- "archetype": the K-drama type they are, in a few words
- "appearance": what they look like behind the counter, in one sentence%s
- "personality": two or three traits
- "speech_style": how they talk, in a few words
- "secret": something about their past they rarely talk about, in one sentence
- "family": their family now, in a few words (married, widowed, divorced or single; children, parents), e.g. "widowed young; a grown daughter in Daejeon"
- "before": what they did before the tent, in a few words, e.g. "a fish stall at Jagalchi market"
""" % [gender, title, gender, seen, ages,
		": keep to how they look, in your own words, and add how they seem (their expression, or how they carry themselves)" if not look.is_empty() else ""]
	return [
		{"role": "system", "content": style_guide()},
		{"role": "user", "content": request},
	]


## Messages asking the AI to name the owner's tent. The name is Korean, written in English
## letters, like a real pojangmacha's.
static func bar_name_messages(owner: Dictionary) -> Array:
	var request := """%s

Name this pojangmacha. Real tents have short, warm Korean names, written here in English letters (romanised), often ending in "Pocha" or "Pojangmacha". They might be named after the owner (for example with "-ne", meaning "so-and-so's family's"), a feeling, the weather, the night sky, or the street it's on. The name must be Korean, not English words.

Reply with ONLY a JSON object with exactly these keys:
- "name": the tent's name in romanised Korean
- "meaning": what the name means in English, in a few words""" % describe_owner(owner)
	return [
		{"role": "system", "content": style_guide()},
		{"role": "user", "content": request},
	]


## The owner's niece or nephew, who films the show on their phone (the game decides which: relation
## "niece" or "nephew"): the AI names them, and their stream's handle. Checked by
## Channels.validate_relative.
static func relative_messages(owner: Dictionary, bar_name: String, relation: String) -> Array:
	var request := """%s

Their tent is called %s. The owner's %s, a young %s in their twenties, has started filming the tent's nights on a good phone with a live video app, and posting them as a show. They're the show's PD (producer-director): bright, a little cheeky, fond of their %s.

Name them, and their stream's handle: what they'd call their account on a short-video app (lowercase English letters, numbers, dots or underscores, no spaces; made up, never a real platform or brand).

Reply with ONLY a JSON object with exactly these keys:
- "name": their Korean name, in English letters, family name first (like "Kim Ji-woo")
- "hangul": their name in Hangul
- "handle": the handle, without the @""" % [describe_owner(owner), bar_name, relation, "woman" if relation == "niece" else "man", "aunt" if str(owner.get("gender", "woman")) == "woman" else "uncle"]
	return [
		{"role": "system", "content": style_guide()},
		{"role": "user", "content": request},
	]


## A channel the show's been booked on (the game decides the rung: "video", the show's own online
## video channel; "network", a TV network): the AI names it, in Hangul and English, with what it
## means. taken: the show's earlier channels, never again. Checked by Channels.validate_channel.
static func channel_messages(rung: String, bar_name: String, taken: Array) -> Array:
	var what := "The show about the tent has grown into its own online video channel, run by the owner's niece or nephew: name the channel." if rung == "video" \
		else "The show about the tent has been picked up by a Korean TV network: one of the big over-the-air channels. Name the network: a made-up one."
	var request := """%s

The tent is called %s. %s Korean channels have short names, often a Korean word or two with TV or 방송 (broadcasting), like 달빛TV (Moonlight TV).%s

Never a real channel, network, platform or app (no KBS, MBC, SBS, EBS, tvN, JTBC, or anything like them): make one up.

Reply with ONLY a JSON object with exactly these keys:
- "hangul": the name in Hangul (with TV if you like)
- "english": the name in English
- "meaning": what the Korean means, in a few English words""" % [STYLE_GUIDE.get_slice("\n", 0), bar_name, what,
		(" It's been on %s before: not those." % ", ".join(PackedStringArray(taken))) if not taken.is_empty() else ""]
	return [
		{"role": "system", "content": style_guide()},
		{"role": "user", "content": request},
	]


## A new bar's menu: the owner chooses what their tent serves, from the catalogue of real pocha
## food, within the house rules (see Catalogue.validate_menu). The game adds soju, beer and
## rice itself.
static func menu_messages(owner: Dictionary, bar_name: String, meaning: String) -> Array:
	var request := """%s

Their tent is called %s (%s). What's on its menu? Every pocha serves soju, beer and a bowl of rice, so those are already on it. From the dishes below, choose the rest, the way this owner would: what they can cook, what they grew up on, what their regulars would come back for, and what they'd charge.

THE HOUSE RULES:
- Keep at least %d of the pocha classics (marked A CLASSIC: tteokbokki, a fish cake, sundae, a pancake, gyeran-mari, a late-night noodle); every tent has most of them. Makgeolli's usual too.
- Then %d to %d dishes of their own, beyond the classics, that say who this owner is, including at least one hearty main (a stew, something from the grill, or seafood).
- No more than %d dishes and drinks in all, as well as the soju, beer and rice.
- A price for anything you like, within its range (a fancier tent charges more; a struggling one less).

THE DISHES:
%s

Reply with ONLY a JSON object with exactly these keys:
- "dishes": the ids of the dishes they serve (the classics they keep and their own)
- "prices": the price in won of any dish you're pricing, by id (e.g. {"tteokbokki": 12000}); leave out the rest
- "why": one line on why this is their menu, in the owner's spirit""" % [describe_owner(owner), bar_name, meaning, Catalogue.CLASSICS_AT_LEAST,
		Catalogue.OWN_PICKS.x, Catalogue.OWN_PICKS.y, Catalogue.MENU_SIZE.y - Catalogue.SIGNATURES - Catalogue.ALWAYS.size(), Catalogue.prompt_list()]
	return [
		{"role": "system", "content": style_guide()},
		{"role": "user", "content": request},
	]


## Messages asking the AI for the owner's signature dishes: their own, from their story, named
## in romanised Korean and Hangul, with how they look from the game's lists. menu: the names of
## what's already on the menu (a signature is something else).
static func signature_messages(owner: Dictionary, bar_name: String, meaning: String, menu: Array) -> Array:
	var request := """%s

Their tent is called %s (%s). Its menu already has: %s.

Every owner has one or two dishes of their own that nobody else makes quite the same: a recipe from their mother or grandmother, the dish from where they grew up, the thing they cooked when times were hard, what a regular they lost always ordered. What are this owner's? Real Korean home cooking, made their way; not anything already on the menu.

For each dish, give:
- "name": its name in Korean, written in English letters (e.g. "Halmeoni Kalguksu"), a few words
- "hangul": the same name in Hangul (e.g. "할머니 칼국수"), word for word with the name
- "meaning": what the name means in English, in a few words (e.g. "grandma's knife-cut noodles")
- "desc": what it is, in one short line in English, and whose recipe or why it's theirs
- "category": one of %s
- "vessel": what it comes in, one of %s
- "bits": what's in it, one of %s (or "")
- "garnish": one of %s (or "")
- "colour": the colour of the food, as a hex colour (e.g. "c8452f")

Reply with ONLY a JSON object: {"dishes": [one or two dishes]}""" % [describe_owner(owner), bar_name, meaning, ", ".join(PackedStringArray(menu)),
		", ".join(PackedStringArray(Signatures.CATEGORIES)), ", ".join(PackedStringArray(Signatures.food_vessels())),
		", ".join(PackedStringArray(DishArt.BITS)), ", ".join(PackedStringArray(DishArt.GARNISHES))]
	return [
		{"role": "system", "content": style_guide()},
		{"role": "user", "content": request},
	]


## Messages asking the AI what goes on the menu in place of a dish hardly anyone orders: one
## of a few the game offers (choices: catalogue ids).
static func menu_change_messages(owner: Dictionary, bar_name: String, out_name: String, choices: Array) -> Array:
	var listed := PackedStringArray()
	for id in choices:
		var item := Catalogue.find(str(id))
		listed.append("- %s: %s (%s), %s" % [id, item["name"], item["desc"], ", ".join(PackedStringArray(item.get("tags", [])))])
	var request := """%s

Their tent is %s. Hardly anyone's ordered the %s lately, so it's coming off the board. Which of these goes on in its place, the way this owner would choose?

%s

Reply with ONLY a JSON object with exactly these keys:
- "dish": the id of the one they choose
- "why": one short line on why, in the owner's spirit""" % [describe_owner(owner), bar_name, out_name, "\n".join(listed)]
	return [
		{"role": "system", "content": style_guide()},
		{"role": "user", "content": request},
	]


## Messages asking the AI how the tent looks, to suit its owner and name: the sign's Hangul,
## and choices from the game's lists (so the game can draw it).
## offered: the colours and shapes the game offers this bar (BarLook.look_offer); empty for all.
static func bar_look_messages(owner: Dictionary, bar_name: String, meaning: String, offered: Dictionary = {}) -> Array:
	var shapes := PackedStringArray()
	for id in offered.get("shape", BarLook.TENT_SHAPES.keys()):
		shapes.append("%s (%s)" % [id, BarLook.TENT_SHAPES[id]])
	var tarps := PackedStringArray(offered.get("tarp", BarLook.BAR_TARPS.keys()))
	var touches := PackedStringArray()
	for id in BarLook.BAR_TOUCHES:
		touches.append("%s (%s)" % [id, BarLook.BAR_TOUCHES[id]])
	var request := """%s

The tent is called %s (%s). Choose how it looks, to suit the owner and the name.

Reply with ONLY a JSON object with exactly these keys:
- "hangul": the tent's name written in Korean letters (Hangul), for the sign, e.g. "별빛 포차" for Byeolbit Pocha
- "shape": the shape of the tent's cover, one of: %s
- "tarp": the tarp's colour, one of: %s
- "sign": the sign's style, one of: %s
- "touches": a list of one or two little touches around the tent, from: %s""" % [
		describe_owner(owner), bar_name, meaning, ", ".join(shapes), ", ".join(tarps),
		", ".join(PackedStringArray(BarLook.SIGN_STYLES.keys())), ", ".join(touches)]
	return [
		{"role": "system", "content": style_guide()},
		{"role": "user", "content": request},
	]


## Messages asking the AI to invent one customer for the given moment.
## The game picks day, time and weather; the AI only invents the person.
## include_opening_line: stage 1 shows an opening line on the profile card. In a visit,
## the customer's first words come with their order instead, so the two always match.
## The first of two steps in inventing a customer: just a name and gender, which is quick.
## taken: names of people at the counter, which the new customer mustn't share; used_tonight:
## names from earlier tonight, best avoided for variety.
## gender: one the game has already decided (non-binary), so only the name is asked for.
static func customer_name_messages(day: String, time_text: String, weather: String, taken: Array = [], used_tonight: Array = [], gender: String = "") -> Array:
	var request := """It's %s, %s, with %s. Someone is about to duck under the tarp.

Who are they? Give only their name and gender. Pick a name that real Koreans have, and not always the most common ones.""" % [day, time_text, weather]
	if gender != "":
		request = """It's %s, %s, with %s. Someone is about to duck under the tarp. They're %s.

What's their name? Pick a name that real Koreans have, and not always the most common ones.""" % [day, time_text, weather, gender_phrase(gender)]
	if not taken.is_empty():
		request += "\n\nThese people are already here, so the new customer must have a different name: %s." % ", ".join(PackedStringArray(taken))
	if not used_tonight.is_empty():
		request += "\nThese names have come up tonight already, so avoid them too: %s." % ", ".join(PackedStringArray(used_tonight))
	if gender != "":
		request += """

Reply with ONLY a JSON object with exactly these keys:
- "name": their Korean name in English letters, family name first, then the given name
- "hangul": the same name in Korean letters (Hangul), e.g. "김지호" for Kim Ji-ho"""
	else:
		request += """

Reply with ONLY a JSON object with exactly these keys:
- "name": their Korean name in English letters, family name first, then the given name
- "hangul": the same name in Korean letters (Hangul), e.g. "김지호" for Kim Ji-ho
- "gender": either woman or man"""
	return [
		{"role": "system", "content": style_guide()},
		{"role": "user", "content": request},
	]


## Inventing a customer. With a name and gender (the second step, once the game has them),
## the AI fills in the rest of that person; without, it invents a whole customer.
## used_jobs and used_looks: tonight's customers so far, so this one's different (small models
## otherwise send in four nurses with dark circles under their eyes).
## look: how the game has decided the customer looks (Looks.pick_look), including their age
## range; the AI invents someone who'd look like that.
static func customer_messages(day: String, time_text: String, weather: String, include_opening_line: bool = true, customer_name: String = "", gender: String = "", used_jobs: Array = [], used_looks: Array = [], look: Dictionary = {}, together: String = "") -> Array:
	if customer_name != "":
		var ages := "a whole number, 19 or older"
		var seen := ""
		var appearance := "what they look like as they arrive, in one sentence"
		if not look.is_empty():
			var band: Array = Looks.AGE_RANGES[look["age_range"]]
			ages = "a whole number from %d to %d" % [maxi(19, int(band[0])), int(band[1])]
			seen = "\n\nHow they look (the game has decided this, so keep to it): %s. Invent someone who'd look like that." % look_text_for(look)
			appearance += ": keep to how they look, in your own words, and add how they seem (their expression, or how they carry themselves), not an object"
		var details := """It's %s, %s, with %s.

A customer has just ducked under the tarp: %s (%s). Fill in who they are, so they'd plausibly turn up right now.%s

Reply with ONLY a JSON object with exactly these keys:
- "age": %s
- "job": their job, or what they do
- "mood": a few words
- "reason": why they're here tonight, in one sentence
- "speech_style": how they talk, in a few words
- "appearance": %s""" % [day, time_text, weather, customer_name, gender_phrase(gender), seen + ("\n\n" + together if together != "" else ""), ages, appearance]
		if not used_jobs.is_empty():
			details += "\n\nMake them different from tonight's other customers. Jobs they've had: %s. Pick a different job." % ", ".join(PackedStringArray(used_jobs))
		if not used_looks.is_empty() and look.is_empty():  # with a game-decided look, not needed (and the AI copied them)
			details += "\nHow they looked (don't describe this one the same way, e.g. no more dark circles or messy buns if those have come up): %s" % " / ".join(PackedStringArray(used_looks))
		return [
			{"role": "system", "content": style_guide()},
			{"role": "user", "content": details},
		]
	var request := """It's %s, %s, with %s.

Invent ONE customer who would plausibly duck under the tarp right now.

Reply with ONLY a JSON object with exactly these keys:
- "name": their Korean name in English letters, family name first
- "age": a whole number, 19 or older
- "job": their job, or what they do
- "mood": a few words
- "reason": why they're here tonight, in one sentence
- "speech_style": how they talk, in a few words
- "appearance": what they look like as they arrive, in one sentence""" % [day, time_text, weather]
	if include_opening_line:
		request += """
- "opening_line": the first thing they say to the owner as they sit down"""
	return [
		{"role": "system", "content": style_guide()},
		{"role": "user", "content": request},
	]


## Messages asking the AI what the customer orders, from the game's menu.
## hungry and rough_night are decided by the game: a hungry customer may order two main
## dishes, and one having a rough night may order two drinks.
## situation: now and then, how they order tonight (Talk.order_moment), or "".
## for_two: Groups.for_two_note, when they're ordering for themselves and the one they came in with.
static func order_messages(owner: Dictionary, customer: Dictionary, moment: Dictionary, menu_text: String, transcript: Array, hungry: bool = false, rough_night: bool = false, situation: String = "", for_two: String = "") -> Array:
	var appetite := "%s is starving tonight, so they may order up to two main dishes." % customer["name"] if hungry else "%s isn't especially hungry: at most one main dish." % customer["name"]
	var thirst := "It's a rough night for them, so they may order two drinks." if rough_night else "They'll order just one drink."
	var how_many := "Order between 2 and 4 items."
	if for_two != "":
		appetite = for_two
		thirst = ""
		how_many = ""
	var request := """%s

%s

%s

%s

What's been said so far:
%s

TONIGHT'S MENU (use these exact ids):
%s

What does %s order? Think about who they are and why they're here tonight.%s %s Repeat an id to order more than one of something.

HOW PEOPLE ORDER HERE: everyone orders at least one drink and at least one food, because nobody drinks on an empty stomach. Most people order ONE main dish (marked "main" on the menu), maybe with a side (marked "side"), and ONE drink (one bottle goes a long way). Ordering two of the same main dish, or two drinks, is unusual. %s %s

They've just sat down and haven't said anything yet. Their line is the very first thing they say: greet the owner in their own way (using what they call the owner) and ask for their order, in their own voice. The line must match "items" exactly: ask for everything in "items", don't mention any food or drink that isn't in it, and don't say things like "one of everything". At a pocha people order the dishes by their Korean names (tteokbokki, dakgalbi, makgeolli), not the English descriptions on the menu; the rest of the line is plain English. A bowl of rice is a side to go with a dish, not a meal on its own.

Reply with ONLY a JSON object with exactly these keys:
- "items": an array of menu ids
- "line": what they say as they sit down and order: one or two short sentences""" % [
		describe_moment(moment), describe_owner(owner), describe_customer(customer),
		describe_relationship(owner, customer), transcript_text(transcript), menu_text, customer["name"], (" " + situation) if situation != "" else "", how_many, appetite, thirst]
	return [
		{"role": "system", "content": style_guide()},
		{"role": "user", "content": request},
	]


## Messages asking the AI for a later order, partway through the conversation: one more bottle,
## a side, or rice to finish the sauce. The game decides when this happens.
static func extra_order_messages(owner: Dictionary, customer: Dictionary, moment: Dictionary, menu_text: String, transcript: Array, table: String) -> Array:
	var request := """%s

%s

%s

%s

On the table: %s

The conversation so far:
%s

TONIGHT'S MENU (use these exact ids):
%s

%s

Partway through the conversation, %s orders something more, the way people do at a pojangmacha: one more bottle, a side, or rice to finish the sauce (fried rice is made in the leftover sauce of a main dish, so only if there's a main on the table). Order ONE or TWO items: at most one drink, and no main dishes. This is NOT their first order: their line must make clear they're adding to what they already have ("one more bottle", "can I get some rice too?", "another one of these"). It follows on from the conversation, in their own voice. Everything they ask for must be in "items": if they say "another tteokbokki", tteokbokki goes in "items". They can mention something already on the table without ordering more by calling it "this" or "the" ("this sauce needs rice").

Reply with ONLY a JSON object with exactly these keys:
- "items": an array of menu ids
- "line": what they say as they order: one or two short sentences""" % [
		describe_moment(moment), describe_owner(owner), describe_customer(customer),
		describe_relationship(owner, customer), table, transcript_text(transcript), menu_text,
		what_just_happened(transcript), customer["name"]]
	return [
		{"role": "system", "content": style_guide() + "\n\n" + DIALOGUE_RULES},
		{"role": "user", "content": request},
	]


## "a woman", "a man", or "non-binary, they/them": how prompts describe someone's gender.
## A look in words (Looks.look_text), here so prompts and their tests can share it.
static func look_text_for(look: Dictionary) -> String:
	return Looks.look_text(look)


static func gender_phrase(gender: String) -> String:
	if gender == "non-binary":
		return "non-binary, they/them"
	return "a %s" % gender


## The bar's cat and where it is right now, for dialogue prompts.
static func describe_cat(cat: Dictionary, now: String) -> String:
	var sex := ""
	if cat.has("sex"):
		sex = " (a %s: call the cat \"%s\")" % ["female" if cat["sex"] == "she" else "male", cat["sex"]]
	var nickname := ""
	if CatRules.is_nickname(str(cat.get("name", ""))):
		nickname = " (a stray that moved in: \"%s\", %s, is the nickname the owner and the regulars gave it)" % [cat["name"], CatRules.CAT_NICKNAMES[str(cat["name"])]["means"].get_slice(":", 0)]
	return "THE CAT: %s, the tent's %s cat%s%s, %s. Right now: %s Only mention the cat as it really is right now: nobody strokes it, or talks of it on a lap, unless it's on their lap." % [
		cat["name"], cat["coat"], nickname, sex, CatRules.CAT_PERSONALITIES.get(cat["personality"], cat["personality"]), now]


## Messages asking the AI to name the bar's cat. The game has decided its coat and personality.
## taken: names other bars' cats have, which this one mustn't share.
## Messages asking the AI to write a name in Hangul (for bars saved before names had it).
static func hangul_messages(person_name: String) -> Array:
	var request := """Write this Korean name in Korean letters (Hangul): %s

Reply with ONLY a JSON object with exactly one key:
- "hangul": the name in Hangul, e.g. "김지호" for Kim Ji-ho, or "나비" for Nabi""" % person_name
	return [
		{"role": "system", "content": style_guide()},
		{"role": "user", "content": request},
	]


static func cat_name_messages(owner: Dictionary, bar_name: String, coat: String, personality: String, sex: String = "she", taken: Array = []) -> Array:
	var choices := PackedStringArray()
	for nickname in CatRules.nicknames_for(coat):
		if not taken.has(nickname):
			choices.append("- %s (%s)" % [nickname, CatRules.CAT_NICKNAMES[nickname]["means"]])
	var request := """A stray cat wandered into %s, %s's tent bar, one night and stayed: a %s %s cat, %s. It isn't anyone's, so the owner and the regulars gave it a nickname, the kind Koreans give street cats.

Which of these nicknames did they give it?
%s

Reply with ONLY a JSON object with exactly one key:
- "name": the nickname, spelled exactly as above""" % [bar_name, owner["name"], coat, "female" if sex == "she" else "male", CatRules.CAT_PERSONALITIES.get(personality, personality), "\n".join(choices)]
	return [
		{"role": "system", "content": style_guide()},
		{"role": "user", "content": request},
	]


## How strangers at the counter talk to each other: the game checks this too (Talk.close_term).
const STRANGERS_RULES := "Everyone's already sitting on a stool at the counter (nobody asks if a seat's free). Unless it says above that two of them know each other, they're strangers who've only just met tonight. They don't know each other's names unless someone has said theirs in the conversation below. They talk politely, as strangers do in Korea: no oppa, hyung, nuna or eonni (those are for people who are close) unless the note on how they address each other allows it. To get someone's attention they might say \"jeogiyo\" (excuse me)."


## Messages asking the AI for the next line of a chat between customers at the counter
## (sometimes with the owner joining in). people: the customers in the chat; tables: what's
## on each one's table, in the same order. speaker and addressee are names (the owner's
## name when they speak or are spoken to).
static func counter_chat_messages(owner: Dictionary, owner_in: bool, people: Array, tables: Array, moment: Dictionary, transcript: Array, speaker: String, addressee: String, direction: String, cat: String = "") -> Array:
	var who := PackedStringArray()
	for i in people.size():
		who.append("- %s %s Their table: %s." % [describe_person(people[i]), standing(people[i], owner), tables[i]])
	# Founding regulars have been coming for years: they know each other.
	var old_hands: Array = people.filter(func(p): return bool(p.get("regular", {}).get("founding", false)))
	if old_hands.size() >= 2:
		who.append("- %s know each other: long-time fellow regulars, on first-name terms." % " and ".join(PackedStringArray(old_hands.map(func(p): return str(p["name"])))))
	var owner_gender := str(owner.get("gender", "woman"))
	var owner_part := "The owner, %s (customers call %s \"%s\"), is busy elsewhere and isn't part of this conversation." % [
		owner["name"], "her" if owner_gender == "woman" else "him", owner.get("title", "Ajumma")]
	if owner_in:
		owner_part = describe_owner(owner) + "\nThe owner has joined in."
	var request := """%s

AT THE COUNTER, talking to each other:
%s

%s

%s%s

The conversation between them so far:
%s

%s

Write the next line, spoken by %s to %s. %s
One to three sentences. Speak only as %s: don't write anyone else's reply or any narration.

Reply with ONLY a JSON object with one key:
- "line": what %s says""" % [
		describe_moment(moment), "\n".join(who), owner_part, STRANGERS_RULES, ("\n\n" + cat) if cat != "" else "",
		transcript_text(transcript), what_just_happened(transcript), speaker, addressee, direction, speaker, speaker]
	return [
		{"role": "system", "content": style_guide() + "\n\n" + DIALOGUE_RULES},
		{"role": "user", "content": request},
	]


## Messages asking the AI for the next line of the conversation.
## direction is an optional hint from the game about where the scene is (e.g. "they're about to leave").
## cat: where the bar's cat is right now (describe_cat), or "".
static func dialogue_messages(owner: Dictionary, customer: Dictionary, moment: Dictionary, served: String, transcript: Array, owner_speaks: bool, direction: String, cat: String = "") -> Array:
	var speaker := str(owner["name"]) if owner_speaks else str(customer["name"])
	var role := "the owner" if owner_speaks else "the customer"
	var request := """%s

%s

%s

%s

On the table: %s%s

The conversation so far:
%s

%s

Write the next line, spoken by %s (%s). %s
One to three sentences. Speak only as %s: don't write the other person's reply or any narration. On the table right now: %s (anything there has arrived: it isn't still on its way).

Reply with ONLY a JSON object with one key:
- "line": what %s says""" % [
		describe_moment(moment), describe_owner(owner), describe_customer(customer),
		describe_relationship(owner, customer), served, ("\n\n" + cat) if cat != "" else "",
		transcript_text(transcript), what_just_happened(transcript), speaker, role, direction, speaker, served, speaker]
	return [
		{"role": "system", "content": style_guide() + "\n\n" + DIALOGUE_RULES},
		{"role": "user", "content": request},
	]


static func describe_moment(moment: Dictionary) -> String:
	# (The only weather tonight: memories and last night's recap can carry the night before's,
	# and the owner said "Fog's coming in" on a drizzly night.)
	var day := str(moment["day"])
	if str(moment.get("date", "")) != "":
		day = "%s %s" % [day, moment["date"]]  # ("Wednesday 14 November, late autumn")
	var snow := ""
	if str(moment["weather"]) == FIRST_SNOW:
		# (The situation, not the words: the dramas' first snow, for anyone who wants it.)
		snow = " It's the first snow of the winter: in Korea a small occasion of its own. People make a wish, text whoever they're thinking of, and in the dramas whoever you see it with is the one."
	var so_far := str(moment.get("so_far", ""))  # (the cards played tonight, still on everyone's minds: TonightSoFar.text)
	return "TONIGHT: %s, %s, with %s (tonight's only weather, whatever it was before).%s%s" % [day, moment["time"], moment["weather"], snow, ("\n" + so_far) if so_far != "" else ""]


static func describe_owner(owner: Dictionary) -> String:
	var gender := str(owner.get("gender", "woman"))
	var address: Dictionary = OWNER_ADDRESS.get(gender, OWNER_ADDRESS["woman"])
	var text := "THE OWNER: %s, a %s-year-old %s. Customers call them \"%s\" (or sometimes %s; never oppa, hyung, nuna or eonni). %s. %s Personality: %s. Talks: %s. A secret they rarely share, and only ever hint at: %s" % [
		owner["name"], owner["age"], gender, owner["title"], address["also"], owner["archetype"], owner["appearance"],
		owner["personality"], owner["speech_style"], owner["secret"]]
	if str(owner.get("family", "")) != "" or str(owner.get("before", "")) != "":
		text += " Their life, which never changes (it needn't come up, but anything the owner says about it must fit): family: %s; before the tent: %s." % [owner.get("family", ""), owner.get("before", "")]
	return text + " (Customers don't know the owner's past or secret: only what they can see, and what the owner has told them.)"


static func describe_customer(customer: Dictionary) -> String:
	return "THE CUSTOMER: " + describe_person(customer)


## One customer, for any prompt: who they are, their mood, and (once the game has decided
## it) their mood for company.
static func describe_person(customer: Dictionary) -> String:
	var who := str(customer["name"])
	if customer.has("gender"):
		who += " (%s)" % gender_phrase(str(customer["gender"]))
	var text := "%s, %s, %s. Mood: %s. Why they're here tonight: %s Talks: %s." % [
		who, customer["age"], customer["job"], customer["mood"],
		customer["reason"], customer["speech_style"]]
	if customer.has("company"):
		text += " With other customers: %s." % People.COMPANY_TEXT.get(customer["company"], "")
	var type := FaveTropes.prompt_text(customer)  # (their MBTI and year's animal: the user's fave tropes)
	if type != "":
		text += " " + type
	if customer.has("appearance"):
		text += " What anyone can see: %s" % Text.as_sentence(str(customer["appearance"]))
	text += " (Nobody else knows their name, age, job or why they're here unless they've said it in the conversation: only what they can see.)"
	return text


## What the owner and customer know about each other: only what the game has tracked. A
## regular's facts are in customer["regular"] (see Regulars and the visit scene).
static func describe_relationship(owner: Dictionary, customer: Dictionary) -> String:
	var known: Dictionary = customer.get("regular", {})
	if not known.is_empty():
		return describe_regular(owner, customer, known)
	return "WHO KNOWS WHOM: this is %s's first visit. The owner has never met them and doesn't know their name unless they say it in the conversation. They aren't a regular, so nobody asks for \"the usual\" or acts like old friends. %s knows the owner only as \"%s\"." % [
		customer["name"], customer["name"], owner["title"]]


## The transcript holds two kinds of entry: things said ({"speaker", "text"}) and things
## that happen ({"action"}, e.g. the owner serving the order), shown as stage directions.
static func transcript_text(transcript: Array) -> String:
	if transcript.is_empty():
		return "(nothing yet)"
	var lines := PackedStringArray()
	for entry in transcript:
		lines.append(transcript_entry(entry))
	return "\n".join(lines)


static func transcript_entry(entry: Dictionary) -> String:
	if entry.has("action"):
		return "(%s)" % entry["action"]
	return "%s: \"%s\"" % [entry["speaker"], entry["text"]]


## Repeats the most recent moment at the end of a dialogue prompt, where small models pay
## most attention: the last thing said, plus anything that happened after it.
static func what_just_happened(transcript: Array) -> String:
	if transcript.is_empty():
		return "WHAT JUST HAPPENED: nothing yet. This is the first line of the conversation."
	var last_said := -1
	for i in range(transcript.size() - 1, -1, -1):
		if not transcript[i].has("action"):
			last_said = i
			break
	var parts := PackedStringArray()
	if last_said >= 0:
		var entry: Dictionary = transcript[last_said]
		parts.append("%s just said: \"%s\"" % [entry["speaker"], entry["text"]])
	for i in range(last_said + 1, transcript.size()):
		parts.append("Then: %s" % transcript_entry(transcript[i]))
	return "WHAT JUST HAPPENED: %s\nReply directly to that, and stay consistent with it (for example, don't ask whether they'll eat when food is already on the table)." % " ".join(parts)


## A regular, as the game knows them: their visits, how long they've been coming, their
## usual, whose names are known, and what each knows about the other.
static func describe_regular(owner: Dictionary, customer: Dictionary, known: Dictionary) -> String:
	var who := str(customer["name"])
	var visits := int(known.get("visits", 1))
	var text := "WHO KNOWS WHOM: %s is a regular here (%s)" % [who, Regulars.closeness_word(known).to_lower()]
	if str(known.get("since", "")) != "":
		text += ": they've been coming %s, %s." % [known["since"], known.get("habit", "now and then")]
	else:
		text += ": this is their %s visit" % Regulars.ordinal(visits + 1)
		if known.has("nights_ago"):
			text += ", and they were last in %s" % Regulars.nights_ago_text(int(known["nights_ago"]))
		text += "."
	if str(known.get("history", "")) != "":
		text += " " + Text.as_sentence(str(known["history"]))
	if str(known.get("role", "")) != "":
		text += " In the tent, they're %s." % Regulars.ROLES.get(known["role"], known["role"])
	if bool(known.get("owner_knows_name", false)):
		text += " The owner knows their name, %s." % who
	else:
		text += " The owner knows their face but not their name (unless they say it)."
	if bool(known.get("knows_owner_name", false)):
		text += " They know the owner as \"%s\", and by name, %s." % [owner["title"], owner["name"]]
	else:
		text += " They know the owner only as \"%s\"." % owner["title"]
	if str(known.get("owner_knows", "")) != "":
		text += " What the owner knows about them: %s" % Text.as_sentence(str(known["owner_knows"]))
	if str(known.get("knows_of_owner", "")) != "":
		text += " What they know about the owner: %s" % Text.as_sentence(str(known["knows_of_owner"]))
	var remembered: Array = known.get("memories", [])
	if str(known.get("impression", "")) != "":
		text += " The owner's overall impression of them: %s" % Text.as_sentence(str(known["impression"]))
	if not remembered.is_empty():
		text += " What the owner remembers from their last visits (oldest first): %s" % " / ".join(PackedStringArray(remembered.map(func(m): return str(m["owner"]))))
		text += " What they remember about the owner: %s" % " / ".join(PackedStringArray(remembered.map(func(m): return str(m["them"]))))
	var facts: Dictionary = known.get("facts", {})
	var stuck := PackedStringArray()
	for key in Memories.STICKING:
		if str(facts.get(key, "")) != "":
			stuck.append("%s: %s" % [Memories.FACT_LABELS[key], Memories.fact_text(facts[key])])
	if not stuck.is_empty():
		text += " Things the owner knows about them: %s." % "; ".join(stuck)
	var moments: Array = known.get("moments_tonight", [])
	if not moments.is_empty():
		text += " From their past visits, things that might come up tonight, if the talk gets there (at most one, brought back naturally, as old friends do: \"how did the speech go?\"; never forced): %s." % " / ".join(PackedStringArray(moments))
	var usual: Array = known.get("usual", [])
	if not usual.is_empty():
		text += " Their usual is %s: they might just ask for \"the usual\"." % Orders.item_names(usual)
	else:
		text += " They don't have a usual yet, so nobody mentions \"the usual\"."
	text += " They talk like people who've met before, but only about what's above: nothing else has been said between them."
	return text


## Messages asking the AI to invent one of a new bar's two founding regulars: someone who's
## been coming for years. The game has decided their gender, look, role, how long and how
## often, and their usual; the AI invents who they are.
static func founding_regular_messages(owner: Dictionary, bar_name: String, gender: String, look: Dictionary, role: String, since: String, habit: String, usual: Array, taken: Array) -> Array:
	var band: Array = Looks.AGE_RANGES[look["age_range"]]
	var request := """%s

The tent is %s. One of its regulars has been coming %s, %s. They're %s, %s. In the tent, they're %s. Their usual is %s.

Invent them. Their name must be different from these: %s.

Reply with ONLY a JSON object with exactly these keys:
- "name": their Korean name in English letters, family name first, then the given name
- "hangul": the same name in Korean letters (Hangul)
- "age": a whole number from %d to %d
- "job": their job, or what they do
- "speech_style": how they talk, in a few words
- "appearance": what they look like at the counter, in one sentence: keep to how they look, in your own words
- "history": how they first started coming, and what the tent means to them, in one sentence
- "owner_knows": what the owner knows about them after all these years, in one sentence
- "knows_of_owner": what they know about the owner, in one sentence (never the owner's secret itself)""" % [
		describe_owner(owner), bar_name, since, habit, gender_phrase(gender), Looks.look_text(look),
		Regulars.ROLES.get(role, role), Orders.item_names(usual), ", ".join(PackedStringArray(taken)),
		maxi(19, int(band[0])), int(band[1])]
	return [
		{"role": "system", "content": style_guide()},
		{"role": "user", "content": request},
	]


## Messages asking the AI what brings a regular in tonight: just a mood and a reason, since
## the game already knows who they are.
static func regular_tonight_messages(day: String, time_text: String, weather: String, customer: Dictionary) -> Array:
	var request := """It's %s, %s, with %s. A regular has just ducked under the tarp: %s (%s), %s, %s. Talks: %s.

What sort of night are they having, and what brings them in tonight?

Reply with ONLY a JSON object with exactly these keys:
- "mood": a few words
- "reason": why they're here tonight, in one sentence""" % [day, time_text, weather, customer["name"], gender_phrase(str(customer.get("gender", ""))),
		customer.get("age", ""), customer.get("job", ""), customer.get("speech_style", "")]
	return [
		{"role": "system", "content": style_guide()},
		{"role": "user", "content": request},
	]


## Messages asking the AI what the owner and a customer would each take away from tonight's
## visit, the few things about the customer that would stick, and how the night went for
## them. transcript: their conversation with the owner; chat: their lines at the counter
## with other customers ({"speaker", "text"}).
static func memory_messages(owner: Dictionary, customer: Dictionary, transcript: Array, chat: Array, thread: String = "") -> Array:
	var sticking := PackedStringArray()
	for key in Memories.STICKING:
		sticking.append("- \"%s\": %s, if they said it tonight; otherwise \"\"" % [key, Memories.STICKING[key]])
	sticking.append("- \"coming_up\": something coming up for them that they mentioned tonight (a job interview on Monday, a first date, moving house, a hospital check-up), in a few words, if they said it; otherwise \"\"")
	if thread != "":
		sticking.append("- \"followed_up\": %s If they said tonight how it went (or is going), in a few words; otherwise \"\"" % thread.replace(" The owner remembers, and asks how it went (or is going).", ""))
	sticking.append(moments_key("they or the owner might bring back on a later visit"))
	var request := """%s

%s

Tonight's visit has just ended. Their conversation with the owner:
%s

What they said chatting with other customers at the counter:
%s

People remember a night at a bar roughly: the gist, a detail or two, how it felt. Not every word.

Reply with ONLY a JSON object with exactly these keys:
- "owner_remembers": what the owner would remember about them from tonight, in a sentence or two
- "they_remember": what they'd remember about the owner and the night, in a sentence or two
%s
- "night": how the night went for them: one of "loved it" (they opened up, laughed, or felt looked after), "enjoyed it" (an ordinary good night: a proper chat, good food: most visits with a real conversation), "it was fine" (nothing much happened: hardly a word with anyone), "didn't enjoy it" (rare: they were ignored, kept waiting, or upset)
- "towards_owner": how they feel about the owner now, compared with before tonight: one of "warmer", "the same", "cooler"

Only what was actually said or happened tonight: nothing invented.""" % [
		describe_owner(owner), describe_customer(customer), transcript_text(transcript),
		transcript_text(chat) if not chat.is_empty() else "(they didn't chat with anyone)", "\n".join(sticking)]
	return [
		{"role": "system", "content": style_guide()},
		{"role": "user", "content": request},
	]


## The "moments" key of a memory prompt (Moments.checked reads it): things from tonight worth
## bringing back, for the memory book (rules/moments.gd). who_might: who'd bring it back, when.
static func moments_key(who_might: String) -> String:
	var kinds := ", ".join(PackedStringArray(Moments.KINDS.keys().map(func(k): return "\"%s\" (%s)" % [k, Moments.KINDS[k]])))
	return "- \"moments\": up to %d moments from tonight that %s (news about their life, a joke that landed, a sore point, something confided, a kindness), as a list of objects, each {\"text\": what happened, in a sentence, with names and the details that matter, \"kind\": one of %s, \"weight\": 1 (small), 2, or 3 (big: still talked about in a month)}; [] if nothing stood out" % [Moments.PER_VISIT, who_might, kinds]


## Messages asking the AI, at closing, what two regulars who chatted tonight will each remember of
## the other, one thing each said about their own life, and anything coming up they mentioned.
## first, second: the regulars (saved: name, age, job, gender); lines: what was said in their
## chats tonight ({"speaker", "text"}).
static func pair_memory_messages(first: Dictionary, second: Dictionary, lines: Array) -> Array:
	var kinds := ", ".join(PackedStringArray(Memories.STICKING.keys().map(func(k): return "\"%s\" (%s)" % [k, Memories.STICKING[k]])))
	var request := """Two regulars at a pojangmacha chatted at the counter tonight. The first is %s, %s, %s. The second is %s, %s, %s.

What was said in their chats:
%s

People remember a chat at a bar roughly: the gist, a detail or two, how the other one came across. Not every word.

Reply with ONLY a JSON object with exactly these keys:
- "first_remembers": what %s will remember about %s from tonight, in a sentence
- "second_remembers": what %s will remember about %s from tonight, in a sentence
- "first_fact_kind" and "first_fact": one thing %s said about their own life that would stick, and which kind it is: one of %s; or "" and "" if they said nothing like that
- "second_fact_kind" and "second_fact": the same for %s
- "first_coming_up": something coming up for %s that they mentioned (an interview, a date, moving house), in a few words, or ""
- "second_coming_up": the same for %s
%s

Only what was actually said tonight: nothing invented, and nothing about how they seemed.""" % [
		first["name"], first.get("age", ""), first.get("job", ""), second["name"], second.get("age", ""), second.get("job", ""),
		transcript_text(lines), first["name"], second["name"], second["name"], first["name"], first["name"], kinds, second["name"], first["name"], second["name"],
		moments_key("either of them might bring back the next time they meet")]
	return [
		{"role": "system", "content": style_guide()},
		{"role": "user", "content": request.strip_edges()},
	]


## Where someone stands at this tent, for a chat prompt: a first-timer, a regular, or someone
## who's been coming for years (and how well they know the owner).
static func standing(person: Dictionary, owner: Dictionary) -> String:
	var known: Dictionary = person.get("regular", {})
	if known.is_empty():
		return "It's their first time at this tent: they don't know the owner, and they've never been before."
	var owner_name := (", and by name, %s" % owner["name"]) if bool(known.get("knows_owner_name", false)) else ""
	if str(known.get("since", "")) != "":
		return "They're a long-time regular (coming %s), and know the owner well, as \"%s\"%s." % [known["since"], owner["title"], owner_name]
	return "They're a regular here (this is their %s visit), and know the owner as \"%s\"%s." % [Regulars.ordinal(int(known.get("visits", 1)) + 1), owner["title"], owner_name]


## What the recap's beats are to be: the PD's scenes (one each, in order), or the lines they
## pinned, or (neither) the writers' choice; and, without the PD's scenes, the last beat cutting
## to a post or comment that went online (online: Story.online_pick's), if there's one.
static func _recap_scenes_text(scenes: Array, last: Dictionary, online: Dictionary = {}) -> String:
	if not scenes.is_empty():
		var listed := PackedStringArray()
		for k in scenes.size():
			listed.append("%d. %s" % [k + 1, Story.scene_text(scenes[k])])
		return ". But the PD has chosen the scenes: write exactly %d beat%s, one for each of these, in this order (each a short, dramatic sentence about it):\n%s\n" % [
			scenes.size(), "" if scenes.size() == 1 else "s", "\n".join(listed)]
	var cut_online := "" if online.is_empty() else (". Then, as K-TV does, end on what the internet said after the night (\"The internet had opinions…\"): make the last beat cut to this, naming whoever wrote it or what it said: %s" % Story.scene_text(online))
	var kept := Story.cut_pins(last)  # (none if the writers' cut went out at 3am: theirs to choose)
	if not kept.is_empty():
		return ". The show kept %d line%s for the episode (above): make the beats those moments, one each, in order%s" % [kept.size(), "" if kept.size() == 1 else "s", cut_online]
	return cut_online


## Which episode it is, in words: "season 2, episode 3" (episodes are numbered within their
## season, never as a running count), or "a pilot episode" for facts from before seasons.
static func _episode_words(facts: Dictionary) -> String:
	return str(facts.get("episode_label", "a pilot episode"))


## Three titles for last night's episode, from the facts the diary was written from (and the
## lines the PD pinned): the edit suite offers them, and the writers' cut uses the first.
static func title_messages(facts: Dictionary) -> Array:
	var request := """You're the writer of a K-drama about a pojangmacha under a Seoul overpass. Here's what happened in %s:
%s

Give the episode three titles to choose from, the way Korean dramas and variety shows title their episodes: short, a little dramatic or playful, about what happened to these people (first names are fine), each different in feel.
Korean is welcome, as TV mixes the two: a title can be Korean with its English meaning ("짠한 밤" and "A Bittersweet Night"), or English only. The Korean must be made only of these words (a particle such as 의, 와 or 는 on the end is fine), and the first names, in Hangul, of people who were there: %s. If you can't say it with those, leave "hangul" as "".

Only what's above: no other names, nothing invented.

Reply with ONLY a JSON object: {"titles": [{"hangul": "Korean, in Hangul, or \"\"", "english": "the title in English, at most %d characters"}, ...three]}""" % [_episode_words(facts), diary_facts_text(facts), " ".join(PackedStringArray(Story.Hangul.TITLE_WORDS.keys())), Story.TITLE_MOST]
	return [
		{"role": "system", "content": style_guide()},
		{"role": "user", "content": request},
	]


## After a spell of conversation: was anything a big moment, worth a Korean variety show's
## pop-up caption? lines: the latest {"speaker", "text"}; names: who's talking; about: what
## the talk was meant to be (Talk.reaction_note), if anything.
static func reaction_messages(lines: Array, names: Array, about: String = "") -> Array:
	var moods := PackedStringArray()
	for mood in Captions.ai_moods():
		moods.append("\"%s\" (%s)" % [mood, Captions.REACTIONS[mood]["means"]])
	var request := """You're the caption editor on a Korean variety show, watching a conversation at a street tent bar:
%s
%s
How big a moment was the biggest thing in these lines, from 1 to 5? Big means the audience would react: laugh, cringe, say "aww" or gasp, as much as tear up. A laugh counts as much as a tear.
1 or 2: ordinary chat, small talk, orders, a tired sigh. Most lines are this.
3: a bit personal or a bit of fun: a hard day at work, missing someone, a good joke, a tease that lands, a silly boast, a food argument.
4: a real moment: a confession, a secret out, a big laugh, a perfect comeback, a boast that backfires, two people clicking.
5: huge: a breakup, a proposal, a death, someone in tears, someone laughing till they cry, a scene.
Only a %d or more gets a caption: editors save them for the best bits.

Reply with ONLY a JSON object:
- "size": the number, 1 to 5
- "mood": "none" if it's %d or less; otherwise one of: %s
- "who": who it's about, one of: %s
- "caption": at most five words, in English capitals. Variety show editors tease: playful and cheeky even about sad things, never solemn or a summary. Like "SHE QUIT HER JOB?!", "HE'S NOT CRYING, IT'S THE ONIONS", "SOMEONE GET HIM A TISSUE", "SMOOTH, VERY SMOOTH"
- "flip_caption": the same moment captioned the opposite way (if it's sad or a shock, make it funny; if it's funny or warm, make it touching; if it's awkward, make it sweet), at most five words, in English capitals ("" if "mood" is "none")
- "roast_caption": the same moment as a cheeky roast, the editors teasing what they said or did (never their looks, body or anything that would really hurt), at most five words, in English capitals, like "NOBODY ASKED, BUT OK", "THE CONFIDENCE, THOUGH", "YES, YOUR MAJESTY" ("" if "mood" is "none")

Only what was actually said: nothing invented.""" % [transcript_text(lines), ("\n" + about + "\n") if about != "" else "", Captions.REACTION_MIN_SIZE, Captions.REACTION_MIN_SIZE - 1, ", ".join(moods), ", ".join(PackedStringArray(names))]
	return [
		{"role": "system", "content": style_guide()},
		{"role": "user", "content": request},
	]


## 3am: tonight's customers post about their night on 달밤 (Dalbam, the game's own feed app),
## one call for all the posts: the game picked who posts and what about (Socials.pick, ai_facts),
## the AI writes the words, each in its poster's voice; Socials.validate_reply checks them.
static func socials_messages(facts: Dictionary) -> Array:
	var lines := PackedStringArray()
	for post in facts.get("posts", []):
		lines.append("- %s (%s%s). Posting about: %s. The post: %s." % [post["handle"], post["poster"],
			(": " + str(post["voice"]).trim_suffix(".")) if str(post.get("voice", "")) != "" else "", post["happened"], post["shows"]])
	var request := """Tonight at %s's tent bar%s, some of the customers are posting about their night on Dalbam, a social media app. Who's posting, and about what:
%s

Write each one's post, in their own voice: the way that person would post (a tired nurse, a giddy student and a gruff ajusshi don't post alike), short and casual, like a real post at the end of a night out: lower case is fine, a little dry, funny or soft, a single line, at most %d characters. Each post is about what it says above, nothing more.

Rules:
- Write the words in English. No Korean in the words: Korean only in the hashtags below.
- No numbers or digits at all (no times, prices, counts or ratings).
- No names but these: %s. No @mentions, no brands, no other apps or shows.
- Food or drink only if it's named above for that post.
- One to three hashtags each, only from this list: %s. They go in "tags", never in the words.

Reply with ONLY a JSON object: {"posts": [{"handle": "the handle above, as it is", "text": "the post's words", "tags": ["#tag", ...]}, ...one for each handle above]}""" % [
		facts.get("owner", "the owner"), (" (" + str(facts["weather"]) + " tonight)") if str(facts.get("weather", "")) != "" else "", "\n".join(lines),
		Socials.MOST_CHARS, ", ".join(PackedStringArray(_social_names(facts))), " ".join(PackedStringArray(Socials.HASHTAGS))]
	return [
		{"role": "system", "content": style_guide()},
		{"role": "user", "content": request},
	]


## The names a post may use: the owner's and the cat's, and the posters' own given names.
static func _social_names(facts: Dictionary) -> Array:
	var names: Array = []
	for named in [str(facts.get("owner", "")), str(facts.get("cat", ""))]:
		if named != "":
			names.append(named)
	for post in facts.get("posts", []):
		var given := Names.given_name(str(post.get("poster", "")))
		if given != "" and not names.has(given):
			names.append(given)
	return names


## 3am: viewers comment on tonight's episode, where the show's rung has them (rules/viewers.gd):
## each about what the game picked, as a fan writes, in one call for them all. English, the
## Korean on a short list, tonight's figure the only number.
static func viewers_messages(facts: Dictionary) -> Array:
	var lines := PackedStringArray()
	for comment in facts.get("comments", []):
		lines.append("- %s, about: %s." % [comment["viewer"], comment["happened"]])
	var names: Array = []
	for named in [str(facts.get("owner", "")), str(facts.get("cat", ""))]:
		if named != "":
			names.append(named)
	for comment in facts.get("comments", []):
		var who := str(comment.get("who", ""))
		if who != "" and not names.has(who):
			names.append(who)
	var cheer := str(facts.get("cheer", "")).rstrip("!")
	var request := """A reality show set in %s's tent bar is on %s, and tonight's episode got %s (%s). Viewers are writing in the %s. Who's commenting, and about what:
%s

Write each viewer's comment: a fan of the show reacting to tonight's episode, the way people really comment (lower case is fine; excited, teasing, soft or dry), a single line, at most %d characters. Each comment is about what it says above, nothing more.

Rules:
- Write in English. The only Korean allowed: 대박 (amazing), 헐 (whoa), ㅋㅋㅋ (lol), and in the comment about tonight's figure, %s (%s).
- The only number allowed is tonight's figure, written exactly as %s. No other numbers or digits at all.
- No names but these: %s. No @mentions, no brands, no other apps, channels or shows.
- Food or drink only if it's named above.

Reply with ONLY a JSON object: {"comments": [{"viewer": "the viewer above, as it is", "text": "their comment"}, ...one for each viewer above]}""" % [
		facts["owner"] if str(facts.get("owner", "")) != "" else "an owner", facts.get("show_on", "a phone stream"), facts.get("figure", ""), facts.get("band", ""),
		facts.get("place", "comments"), "\n".join(lines), Viewers.MOST_CHARS, cheer, Glossary.hangul_tip(cheer), facts.get("figure", ""),
		", ".join(PackedStringArray(names)) if not names.is_empty() else "none"]
	return [
		{"role": "system", "content": style_guide()},
		{"role": "user", "content": request},
	]


## Tonight's TV captions, written ahead (rules/caption_bank.gd): new English for some of the
## show's on-screen captions, each wording's Korean kept, its blanks kept as they are.
static func caption_messages(asked: Array) -> Array:
	var lines := PackedStringArray()
	var blanks_used: Array = []
	for ask in asked:
		lines.append("- %s: Korean «%s», English now: %s" % [ask["id"], ask["hangul"], ask["english"]])
		for blank in ask["blanks"]:
			if not blanks_used.has(blank):
				blanks_used.append(blank)
	var blank_lines := PackedStringArray()
	for blank in blanks_used:
		blank_lines.append("{%s}: %s" % [blank, CaptionBank.BLANKS.get(blank, blank)])
	var request := """A reality show set in a Seoul tent bar (a pojangmacha) is on tonight, and like Korean variety TV it pops big captions on screen as things happen: a few Korean words and their English, in capitals. These are some of the show's captions (in [A / B], the game picks one):
%s

For each, write %d new versions of the English: the same moment, said a fresh way, punchy and playful like a variety show's captions; all in capitals, at most %d words and %d characters.

Rules:
- Keep any blank in curly brackets exactly as written (it's filled in later), and use only the blanks that caption has.%s
- No Korean, no numbers or digits, no brands, nothing crude; no brackets or slashes.

Reply with ONLY a JSON object: {"captions": [{"id": "the id above, as it is", "english": ["...", "..."]}, ...one for each caption above]}""" % [
		"\n".join(lines), CaptionBank.NEW_EACH, CaptionBank.MOST_WORDS, CaptionBank.MOST_CHARS, ("\n- The blanks: " + "; ".join(blank_lines) + ".") if not blank_lines.is_empty() else ""]
	return [
		{"role": "system", "content": style_guide()},
		{"role": "user", "content": request},
	]


## A viewer's request in the night (rules/leads.gd): the game's picked what they ask the PD to
## show, and the AI writes it as that viewer would. English, the Korean on a short list, no numbers.
static func request_messages(facts: Dictionary) -> Array:
	var request := """A reality show set in a tent bar is on %s, live, and viewers are writing in the %s. One of them, %s, asks the show's PD to show them something. What they want to see: %s.

Write their comment: a fan asking the PD for it, the way people really comment on a live show (lower case is fine; excited, nosy, teasing or soft), one line, at most %d characters. Say who it's about by name: %s. Something like: «%s», but in your own words.

Rules:
- Write in English. The only Korean allowed: 대박 (amazing), 헐 (whoa), ㅋㅋㅋ (lol).
- No numbers or digits.
- No names but these: %s. No @mentions, no brands, no other apps, channels or shows.
- Food or drink only if it's named above.

Reply with ONLY a JSON object: {"text": "their comment"}""" % [
		facts.get("show_on", "a phone stream"), facts.get("place", "comments"), facts.get("viewer", "a viewer"), facts.get("gist", ""),
		Leads.REQUEST_CHARS, facts.get("whom", ""), facts.get("said", ""), ", ".join(PackedStringArray((facts.get("known", []) as Array).map(func(n): return Names.given_name(str(n))))) if not (facts.get("known", []) as Array).is_empty() else "none"]
	return [
		{"role": "system", "content": style_guide()},
		{"role": "user", "content": request},
	]


## 3am: the owner writes tonight's entry in their diary, from the facts the game picked (see
## visit.gd _diary_facts). In their own voice, about what mattered to them, and nothing else.
static func diary_messages(owner: Dictionary, facts: Dictionary) -> Array:
	var closed := str(facts.get("closed_early", ""))
	var closing := str(facts.get("closing", "3am"))  # (tonight's closing time)
	# Closing early: the reason's the owner's own (it's their tent), so the AI gives it.
	var said := str(facts.get("closed_said", ""))
	var early := ""
	if closed != "" and said != "":
		early = "\n\nThey closed up early tonight, at %s, before tonight's closing time of %s, and told the counter why: \"%s\" Say why in the diary too, in a sentence, in their own words (the same reason)." % [closed, closing, said]
	elif closed != "":
		early = "\n\nThey closed up early tonight, at %s, before tonight's closing time of %s. Say why, in a sentence, in their own words: a reason of their own that fits who they are and tonight (tired bones, a call from family, a bad feeling, the weather, a night that had nothing left in it). It's about them, not anyone else." % [closed, closing]
	var request := """%s

(When customers call the owner %s, Imo or Ajumma, they mean the owner: in the diary that's "me", not someone else.)

It's %s and the tarp's down. Tonight at %s's tent (%s of its story), as it really happened:
%s

Write their diary entry for tonight, in their own voice (first person, the way they talk: %s), four or five short sentences (it has to fit on one page of the diary). Pick the two or three things that mattered most to them tonight, and how they felt about them: it's a diary, not a list of everyone who came in. A little dry humour is fine. Start straight in with the night, as people do in a diary: no "Dear diary", and nothing about writing it.%s

Only what's above: no other names, no numbers but the ones above, nothing invented about what anyone did or said.

Reply with ONLY a JSON object: {"entry": "the diary entry"}""" % [describe_owner(owner), owner.get("title", "Ajumma"), closed if closed != "" else closing, owner["name"], _episode_words(facts), diary_facts_text(facts), owner.get("speech_style", ""), early]
	return [
		{"role": "system", "content": style_guide()},
		{"role": "user", "content": request},
	]


## Closing up early: the owner decides to call it a night (the player pressed Close the bar)
## and tells whoever's at the counter why, in a line of their own, with a TV caption for it.
## context: time (clock text), weather (as it is tonight), seated (the names at the counter),
## customers (how many came in so far), closing (tonight's closing time, in words: "3am").
static func closing_messages(owner: Dictionary, context: Dictionary) -> Array:
	var seated: Array = context.get("seated", [])
	var who := "nobody's at the counter, so they say it to the empty stools" if seated.is_empty() else "they tell everyone at the counter (%s)" % ", ".join(PackedStringArray(seated))
	var request := """%s

It's %s, %s, and %d customers have been in so far tonight. The owner's decided to close up early: nobody new tonight, and whoever's here finishes what they've got, then that's the night (kindly: nobody's being thrown out, but no more orders either). Before tonight's closing time of %s, so there's a reason, their own, that fits who they are and tonight (tired bones, a call from family, a bad feeling, the weather, an early start, a night that's had all it's going to have). It's about them, not anyone here.

They say so out loud, in one or two short sentences, the way they talk (%s): %s.

Then a TV caption for it, the way a Korean variety show captions a moment: two to five words in capitals, about the reason (like "THE KNEES HAVE SPOKEN" or "DEFEATED BY THE RAIN"), no names but the owner's.

Reply with ONLY a JSON object: {"line": "what they say", "caption": "THE CAPTION"}""" % [describe_owner(owner), context.get("time", ""), context.get("weather", ""), int(context.get("customers", 0)), context.get("closing", "3am"), owner.get("speech_style", ""), who]
	return [
		{"role": "system", "content": style_guide()},
		{"role": "user", "content": request},
	]


## The night's facts as lines for a prompt.
static func diary_facts_text(facts: Dictionary) -> String:
	var lines := PackedStringArray()
	lines.append("- %s%s, %s." % [facts.get("day", ""), (" " + str(facts["date"])) if str(facts.get("date", "")) != "" else "", facts.get("weather", "")])
	if str(facts.get("show_story", "")) != "":
		lines.append("- The show's story so far (worth a mention now and then, as the owner sees it): %s." % facts["show_story"])
	var people: Array = facts.get("people", [])
	var who := PackedStringArray()
	for person in people:
		var bits := str(person["name"])
		var about := PackedStringArray([str(person["pronoun"])] if person.has("pronoun") else [])
		about.append(str(person.get("job", "")))
		if str(person.get("regular", "")) != "":
			about.append(str(person["regular"]))
		if str(person.get("came_with", "")) != "":
			about.append("came in with %s (%s)" % [person["came_with"], Groups.info(str(person.get("together", ""))).get("text", "together")])
		if str(person.get("ordered", "")) != "":
			about.append("had " + str(person["ordered"]))
		who.append("%s (%s)" % [bits, ", ".join(about)])
	lines.append("- %d customers%s: %s." % [int(facts.get("customers", people.size())), (" (%s)" % facts["busy_vs_usual"]) if str(facts.get("busy_vs_usual", "")) != "" else "", "; ".join(who) if not who.is_empty() else "nobody"])
	if str(facts.get("busiest", "")) != "":
		lines.append("- Busiest at %s." % facts["busiest"])
	var cliff: Dictionary = facts.get("cliffhanger", {})
	if str(cliff.get("teaser", "")) != "":
		lines.append("- Last time's cliffhanger, \"%s\", %s tonight." % [cliff["teaser"], "came true" if bool(cliff.get("answered", false)) else "didn't come true"])
	if str(facts.get("closed_early", "")) != "":
		lines.append("- The owner closed up early, at %s%s." % [facts["closed_early"], (", saying: \"%s\"" % facts["closed_said"]) if str(facts.get("closed_said", "")) != "" else ""])
	var change: Dictionary = facts.get("menu_change", {})
	if not change.is_empty():
		lines.append("- The owner changed the menu tonight: the %s came off the board (hardly anyone ordered it), and %s went on%s." % [Catalogue.find(str(change["out"])).get("name", change["out"]),
			Catalogue.find(str(change["in"])).get("name", change["in"]), (" (\"%s\")" % change["why"]) if str(change.get("why", "")) != "" else ""])
	if not facts.get("specials", []).is_empty():
		lines.append("- Tonight's specials: %s." % " and ".join(PackedStringArray(facts["specials"].map(func(id): return str(Menu.find(str(id)).get("name", id))))))
	for moment in facts.get("moments", []):
		lines.append("- A big moment (%s): %s, \"%s\"%s." % [moment.get("mood", ""), moment.get("who", ""), moment.get("caption", ""),
			(" (they said: \"%s\")" % moment["said"]) if str(moment.get("said", "")) != "" else ""])
	for pair in facts.get("friendlier", []):
		lines.append("- %s." % pair)
	for name in facts.get("new_regulars", []):
		lines.append("- %s looks like becoming a regular." % name)
	var pronouns: Dictionary = facts.get("pronouns", {})
	for name in facts.get("missing", []):
		lines.append("- %s%s, a regular, didn't come in tonight." % [name, (" (%s)" % pronouns[name]) if pronouns.has(name) else ""])
	var others: Array = facts.get("not_here", [])
	if not others.is_empty():  # (Stage 4: the diary named regulars who weren't there, 7 on 30 Nov)
		lines.append("- Not in tonight, so leave them out of it: %s." % ", ".join(PackedStringArray(others.slice(0, 8).map(func(n): return str(n)))))
	var line: Dictionary = facts.get("line", {})
	var kept: Array = facts.get("pinned", [])
	if not kept.is_empty():
		lines.append("- The lines the show kept for the episode (the PD pinned them):")
		for said in kept:
			lines.append("  - %s: \"%s\"" % [said.get("speaker", ""), said.get("text", "")])
	elif not line.is_empty():
		lines.append("- The line of the night, from %s: \"%s\"" % [line.get("speaker", ""), line.get("text", "")])
	if not facts.get("cat_laps", []).is_empty():
		lines.append("- %s, the cat, sat on %s's lap." % [facts.get("cat", "The cat"), " and ".join(PackedStringArray(facts["cat_laps"]))])
	for robbed in facts.get("cat_thefts", []):
		lines.append("- %s, the cat, stole an odeng skewer off %s's plate and ran off with it." % [facts.get("cat", "The cat"), robbed])
	if int(facts.get("walked_on", 0)) > 0:
		lines.append("- %d %s had to walk on: every stool was taken." % [int(facts["walked_on"]), "person" if int(facts["walked_on"]) == 1 else "people"])
	if not pronouns.is_empty():
		# (Without these, a small model guesses, and gets women's names wrong: "Jin-sook... he".)
		var each := PackedStringArray()
		for name in pronouns:
			each.append("%s: %s" % [name, pronouns[name]])
		lines.append("- Use these pronouns: %s." % ", ".join(each))
	return "\n".join(lines)


## Last time's next-episode teaser, for the recap to pay off or own up to (rules/next_time.gd):
## "" with none.
static func _payoff_text(teaser: Dictionary) -> String:
	var made: Array = teaser.get("clips", [])
	if made.is_empty():
		return ""
	var shown := "; ".join(PackedStringArray(made.map(func(c): return "%s: \"%s\" (the whole line: \"%s\")" % [c.get("speaker", ""), c.get("shown", ""), c.get("text", "")])))
	if bool(teaser.get("bait", false)):
		return "Last time ended on a bait teaser for this episode: the narrator said \"%s\" over %s, cut short on purpose. Add \"payoff\": one short, sheepish line owning up to it, with a wink, saying what really happened (like \"We may have oversold that…\").

" % [teaser.get("line", ""), shown]
	return "Last time ended on a teaser for this episode: the narrator said \"%s\" over %s. Add \"payoff\": one short line that pays it off, as promised.

" % [teaser.get("line", ""), shown]


## 3am: the next-episode teaser's narrator line (rules/next_time.gd), over two or three clips of
## tonight. facts: "bar", "clips" ([{"speaker", "text", "shown"}]), "bait".
static func next_time_messages(facts: Dictionary) -> Array:
	var made: Array = facts.get("clips", [])
	var listed := "
".join(PackedStringArray(made.map(func(c): return "- %s: \"%s\"%s" % [c.get("speaker", ""), c.get("shown", ""),
		(" (the whole line: \"%s\")" % c.get("text", "")) if str(c.get("shown", "")) != str(c.get("text", "")) else ""])))
	var how := "This one's bait (a fishing teaser, the kind Korean TV loves): mislead the viewer on purpose, by framing only. Make it sound bigger, sadder or more shocking than it was, so they think something dramatic happens; but never invent who was there or what was said." 		if bool(facts.get("bait", false)) else "Play it straight: make the viewer want to watch, but promise only what really happened."
	var request := """You're the narrator of a K-drama about %s, a pojangmacha under a Seoul overpass. Tonight's episode airs next time, and it ends on a teaser for it: these clips of tonight, one after another:
%s

Write the narrator's line over them: one short, dramatic sentence (or two fragments), at most %d characters, in English. %s Name only the people in the clips, by their first name.

Reply with ONLY a JSON object: {"line": "..."}""" % [facts.get("bar", ""), listed, NextTime.LINE_MOST, how]
	return [
		{"role": "system", "content": style_guide()},
		{"role": "user", "content": request},
	]


## Opening a bar: the "Previously on…" recap of last time, in a K-drama narrator's voice, from
## the last diary's facts (see bar/next_episode.gd recap_facts).
static func recap_messages(facts: Dictionary) -> Array:
	var last: Dictionary = facts.get("last", {})
	var lines := PackedStringArray()
	if str(facts.get("last_entry", "")) != "":
		lines.append("The owner's diary from last time: \"%s\"" % facts["last_entry"])
	if not last.is_empty():
		lines.append("What the game knows about last time:\n" + diary_facts_text(last))
	for memory in facts.get("memories", []):
		lines.append("- %s" % memory)
	var season_before: Dictionary = facts.get("last_season", {})
	var recap_of := "a recap of last time"
	if not season_before.is_empty():  # (a new season's premiere: the whole of last season, as TV does)
		recap_of = "a recap of the whole of last season (season %d), not just its last night" % int(season_before["season"])
		lines.insert(0, "Last season, episode by episode:\n" + ShowSeasons.last_season_text(season_before))
	var request := """%s

You're the narrator of a K-drama about %s, a pojangmacha under a Seoul overpass. %s starts now, and opens with "Previously on…": %s, over moody shots of the tent.

Last time:
%s

Write the recap: two or three beats, each one short, dramatic sentence in the present tense, picking the moments a viewer would remember (a confession, a new face, a friendship, someone who didn't come)%s; then a teaser for tonight, one short question (one sentence, %d characters at most) about last time's story that makes the viewer want to watch (in the spirit of "%s", but your own, and about these people).

Only what's above: no other names, no numbers but the ones above, nothing invented.

Then say what the teaser asks, so the show knows if it comes true tonight: a "kind" from this list, and "who" (the full names it's about, if any): %s.

%sReply with ONLY a JSON object: {"beats": ["...", "..."], "teaser": "...?", "cliffhanger": {"kind": "...", "who": ["..."]}%s}""" % [describe_owner(facts.get("owner_data", {})) if not facts.get("owner_data", {}).is_empty() else "", facts.get("bar", ""), _episode_words(facts).left(1).to_upper() + _episode_words(facts).substr(1), recap_of, "\n".join(lines),
		_recap_scenes_text(facts.get("scenes", []), last, facts.get("online", {})), Story.MAX_RECAP_TEASER,
		str(facts.get("teaser_example", Story.RECAP_TEASER_EXAMPLES[0])), Story.cliffhanger_kinds_text(), _payoff_text(last.get("next_time", {})),
		"" if last.get("next_time", {}).get("clips", []).is_empty() else ", \"payoff\": \"...\""]
	return [
		{"role": "system", "content": style_guide()},
		{"role": "user", "content": request},
	]
