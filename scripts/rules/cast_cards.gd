extends RefCounted
## The casting reveals while a new bar's made (docs/mockups/making-a-bar.html, Stage 1 of the 5 Dec
## low-hanging fruit): each thing made, as a card's words (ui/cast_board.gd draws them, slammed in
## over the loading screen's tent, then onto the cast board). Pure: from the owner, the bar, its
## cat, menu and regulars as they're made (visit.gd's _invent_owner, a step at a time).
## A card: {"slot" (owner, sign, cat, menu, regular, photo), "tag" (its 공개! in Hangul), "tag_en",
## "slot_tag", "slot_en" (its slot on the board), "name", "hangul" (or ""), "facts" (a line of
## small capitals), "line" (who or what it is, a sentence), "extra" (or ""), "short" (under the
## name on the board), "big" (words drawn big in place of a picture, or ""), and what's drawn:
## "look" (a person, as in the tent), "coat" (the cat), or "texture" (a casting photo).

## The slots on the board, in order (a founding regular's twice: the first two).
const SLOTS := ["owner", "sign", "cat", "menu", "regular", "regular", "photo"]
const LINE_MOST := 150  # characters of a line before it's cut at a sentence or a word

const TAGS := {
	"owner": ["사장님 공개!", "THE OWNER", "사장님", "OWNER"],
	"sign": ["간판 공개!", "THE SIGN", "간판", "SIGN"],
	"cat": ["고양이 공개!", "THE CAT", "고양이", "CAT"],
	"menu": ["메뉴 공개!", "THE MENU", "메뉴", "MENU"],
	"regular": ["단골 공개!", "A REGULAR", "단골", "REGULAR"],
	"photo": ["프로필 공개!", "THE OWNER'S PHOTO", "📷", "PHOTO"],
}


## The board's slots for a bar being made: the owner, the sign and the cat always; the menu, the
## founding regulars and the owner's photo only when they'll be made (menus, regulars: the test
## hooks; photo: faces of their own wanted and possible).
static func slots_for(menu: bool, regulars: int, photo: bool) -> Array:
	var out := ["owner", "sign", "cat"]
	if menu:
		out.append("menu")
	for _k in regulars:
		out.append("regular")
	if photo:
		out.append("photo")
	return out


## "45" (or 45.0, "55.0") as "40s"; "" if it isn't a number.
static func decade(age: Variant) -> String:
	var text := str(age)
	if not text.is_valid_float():
		return ""
	var years := int(float(text))
	if years <= 0:
		return ""
	return "%ds" % (years - years % 10)


## A line kept short: its first sentence, or cut at a word with "…", LINE_MOST at most.
static func short_line(text: String) -> String:
	var line := text.strip_edges()
	var stop := line.find(". ")
	if stop > 0 and stop < LINE_MOST:
		return line.substr(0, stop + 1)
	if line.length() <= LINE_MOST:
		return line
	var cut := line.substr(0, LINE_MOST)
	var space := cut.rfind(" ")
	return (cut.substr(0, space) if space > 0 else cut).trim_suffix(",") + "…"


static func _card(slot: String) -> Dictionary:
	var tags: Array = TAGS[slot]
	return {"slot": slot, "tag": tags[0], "tag_en": tags[1], "slot_tag": tags[2], "slot_en": tags[3], "name": "", "hangul": "",
		"facts": "", "line": "", "extra": "", "short": "", "big": ""}


## The owner, as the AI's just invented them.
static func owner_card(owner: Dictionary) -> Dictionary:
	var card := _card("owner")
	var age := decade(owner.get("age", ""))
	card["name"] = str(owner.get("name", ""))
	card["hangul"] = str(owner.get("hangul", ""))
	card["facts"] = " · ".join([age, str(owner.get("archetype", owner.get("title", "")))].filter(func(s): return s != "")).to_upper()
	card["line"] = short_line(str(owner.get("before", owner.get("personality", ""))))
	card["short"] = " · ".join([age, str(owner.get("title", ""))].filter(func(s): return s != ""))
	card["look"] = owner.get("look", {})
	return card


## The bar's sign: its name, what it means, and (with its look) the name in Hangul and the tarp.
static func sign_card(bar: Dictionary) -> Dictionary:
	var card := _card("sign")
	var look: Dictionary = bar.get("look", {})
	card["name"] = str(bar.get("name", ""))
	card["hangul"] = str(look.get("hangul", ""))
	card["big"] = card["hangul"] if card["hangul"] != "" else card["name"]
	var bits := []
	if str(look.get("sign", "")) != "":
		bits.append("A %s SIGN" % str(look["sign"]).replace("_", " "))
	if str(look.get("tarp", "")) != "":
		bits.append("A %s TARP" % str(look["tarp"]).replace("_", " "))
	card["facts"] = " · ".join(bits).to_upper()
	var meaning := str(bar.get("name_meaning", ""))
	card["line"] = "“%s”" % meaning if meaning != "" else ""
	card["short"] = meaning.to_lower() if meaning.length() <= 22 else ""
	return card


## The tent's cat.
static func cat_card(cat: Dictionary, personalities: Dictionary) -> Dictionary:
	var card := _card("cat")
	var coat := str(cat.get("coat", "")).replace("_", " ")
	var kind := str(cat.get("personality", ""))
	var about := str(personalities.get(kind, kind))
	card["name"] = str(cat.get("name", ""))
	card["hangul"] = str(cat.get("hangul", ""))
	card["facts"] = ("THE TENT'S CAT · " + coat).to_upper() if coat != "" else "THE TENT'S CAT"
	card["line"] = (about.substr(0, 1).to_upper() + about.substr(1) + ".").replace(":.", ".").replace("..", ".") if about != "" else ""
	card["short"] = "a %s cat" % coat if coat != "" else "the tent's cat"
	card["coat"] = str(cat.get("coat", ""))
	return card


## The menu: its signature dishes (the owner's own), or its first two dishes if it has none yet.
static func menu_card(menu: Array, owner_name: String) -> Dictionary:
	var card := _card("menu")
	var dishes := menu.filter(func(item): return bool(item.get("signature", false)))
	if dishes.is_empty():
		dishes = menu.filter(func(item): return str(item.get("kind", "")) == "food").slice(0, 2)
	var names: Array = dishes.map(func(item): return str(item.get("name", "")))
	card["name"] = "Signature dishes" if dishes.any(func(item): return bool(item.get("signature", false))) else "On the menu"
	card["facts"] = "THE MENU · %d DISHES" % menu.size()
	card["line"] = ("%s's own: %s." % [owner_name, " and ".join(names)]) if not names.is_empty() and owner_name != "" else " and ".join(names)
	card["big"] = "\n".join(names.slice(0, 3).map(func(n): return "★ " + n))
	card["short"] = "signature dishes" if card["name"] == "Signature dishes" else "the menu"
	return card


## A founding regular (menu: to name their usual).
static func regular_card(regular: Dictionary, menu: Array) -> Dictionary:
	var card := _card("regular")
	var age := decade(regular.get("age", ""))
	var job := str(regular.get("job", ""))
	card["name"] = str(regular.get("name", ""))
	card["hangul"] = str(regular.get("hangul", ""))
	card["facts"] = " · ".join([age, job, "founding regular" if bool(regular.get("founding", false)) else "regular"].filter(func(s): return s != "")).to_upper()
	card["line"] = short_line(str(regular.get("appearance", "")))
	var usual: Array = []
	for id in regular.get("usual", []):
		for item in menu:
			if str(item.get("id", "")) == str(id):
				usual.append(str(item.get("name", "")))
	if not usual.is_empty():
		var whose: String = {"man": "His", "woman": "Her"}.get(str(regular.get("gender", "")), "Their")
		card["extra"] = "%s usual: %s" % [whose, " and ".join(usual)]
	card["short"] = " · ".join([age, job.to_lower()].filter(func(s): return s != ""))
	card["look"] = regular.get("look", {})
	return card


## The owner's casting photo (the game's pick of the round), as painted.
static func photo_card(owner: Dictionary, picture: Texture2D, of: int) -> Dictionary:
	var card := _card("photo")
	card["name"] = str(owner.get("name", ""))
	card["hangul"] = str(owner.get("hangul", ""))
	card["facts"] = "CASTING PHOTO · THE GAME'S PICK OF %d" % of
	card["line"] = "Their face for the show (pick another, or reshoot, when you step in)."
	card["short"] = "casting photo"
	card["texture"] = picture
	return card
