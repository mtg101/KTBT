extends RefCounted
## The game's art, arriving a piece at a time (ART.md, "The art folder"). art/manifest.json maps
## the game's facts to images ("touch/lucky_cat": a bar's lucky-cat figurine), each with where
## it came from and its licence. Whatever has an image is drawn from it, in pixels (scaled up a
## whole number of times, never smoothed); whatever hasn't, or whose image won't load, is drawn
## in code as before. So any piece can be swapped in on its own, and nothing breaks while most
## of it is still shapes.
## What was drawn which way is kept (used, summary()) for the night's stats; an image that won't
## load is an error (in the log, and in an autoplay batch's summary), and drawn in code instead.

const BarLook = preload("res://scripts/rules/bar_look.gd")
const Looks = preload("res://scripts/rules/looks.gd")
const PixelLight = preload("res://scripts/ui/pixel_light.gd")
const CatRules = preload("res://scripts/rules/cat_rules.gd")
const Captions = preload("res://scripts/rules/captions.gd")
const Clipart = preload("res://scripts/rules/clipart.gd")

## Each pixel of an image is this many on the stage (the stage's pixel scale: ART.md).
const SCALE := 3
const CAT_POSES := ["sleep", "sit", "walk_0", "walk_1", "walk_2", "walk_3"]  # (tools/art/cat.py POSES)

## The kinds of thing that can have art, and the ids each can have: what the game decides.
## More kinds come with their stage of the art (the street, people, food: PLAN.md).
static func ids(kind: String) -> Array:
	match kind:
		"touch":
			return BarLook.BAR_TOUCHES.keys()
		"person":  # the people's layers (drawn in code by tools/art/people.py; people_art.gd stacks them)
			var layers: Array = ["front_head_old", "front_glasses", "front_tote", "front_briefcase"]
			for view in ["front", "back"]:
				for clothes in Looks.CLOTHES:
					layers.append("%s_body_%s" % [view, clothes])
				for hair in Looks.HAIR_STYLES:
					layers.append("%s_hair_%s" % [view, hair])
				layers.append_array(["%s_head" % view, "%s_hairback_long" % view, "%s_apron" % view, "%s_backpack" % view])
			# From the side, walking: a body for each kind of clothes, every hairstyle, the head (and
			# an older one), the extras, and the legs and arms by frame of the stride.
			for clothes in Looks.CLOTHES:
				layers.append("side_body_" + clothes)
			for hair in Looks.HAIR_STYLES:
				layers.append("side_hair_" + hair)
			layers.append_array(["side_head", "side_head_old", "side_glasses", "side_apron", "side_tote", "side_backpack",
				"front_arm_phone", "front_arm_phone_bare", "side_arm_phone", "side_arm_phone_bare"])
			for hat in Looks.HATS:  # on the head, each way round
				layers.append_array(["front_hat_" + hat, "back_hat_" + hat, "side_hat_" + hat])
			layers.append_array(["front_lanyard", "front_mask", "side_mask"])  # (the mask: a star in disguise, rules/guests.gd)
			for gesture in ["drink", "eat", "head"]:  # seated, from behind, an arm up for a moment
				layers.append_array(["back_arm_" + gesture, "back_arm_%s_bare" % gesture])
			for gesture in ["pour", "carry", "cook_0", "cook_1", "wave_0", "wave_1", "head"]:  # facing us (the owner)
				layers.append_array(["front_arm_" + gesture, "front_arm_%s_bare" % gesture])
			for frame in 4:
				for limb in ["side_legs_%d", "side_arm_%d", "side_arm_far_%d", "side_arm_bare_%d", "side_arm_bare_far_%d", "side_briefcase_%d"]:
					layers.append(limb % frame)
			return layers
		"cat_portrait":  # the cat's face, one per coat, in its own colours (its hover and captions; tools/art/cat_portraits.py)
			return CatRules.CAT_COATS.keys()
		"cat":  # the cat, in each coat and pose (drawn in code by tools/art/cat.py; pixel_cat.gd shows them)
			var cats: Array = []
			for coat in CatRules.CAT_COATS:
				for pose in CAT_POSES:
					cats.append("%s_%s" % [coat, pose])
			return cats
		"tent":  # the tent's own pieces (drawn in code by tools/art/tent.py)
			return ["counter", "stool_red", "stool_blue", "fridge", "odeng_pot", "stove", "bulb", "neon_board"]
		"menu":  # the menu board, in each of its styles (menu_board.gd STYLE_ORDER; drawn in code by tools/art/fittings.py)
			return ["wall", "floor", "paper", "lightbox"]
		"sign":  # the sign's board, in each style (drawn in code by tools/art/fittings.py; its words stay text)
			return BarLook.SIGN_STYLES.keys()
		"tarp":  # the tent's cover, one for each colour and shape (drawn in code by tools/art/tent.py)
			var tarps: Array = []
			for tarp in BarLook.BAR_TARPS:
				for shape in BarLook.TENT_SHAPES:
					tarps.append("%s_%s" % [tarp, shape])
			return tarps
		"street":  # the pieces of the street behind the tent (street_art.gd's SLOTS: a few of each, so bars differ)
			return ["overpass", "overpass_2", "apartments", "apartments_2", "apartments_3", "apartments_4", "apartments_5", "apartments_6",
				"shops", "shops_2", "shops_3", "shops_4", "karaoke", "karaoke_2", "karaoke_3", "karaoke_4",
				"corner_shop", "corner_shop_2", "corner_shop_3", "corner_shop_4"]
		"portrait":  # a face for anyone: by gender, age range, hairstyle and glasses, repainted onto their own colours
			# ("w_60s_perm_glasses"; tools/art/portraits.py makes them, in the people's layer encoding)
			var portraits: Array = []
			for gender in ["w", "m"]:
				for age in Looks.AGE_RANGES:
					for hair in Looks.HAIR_STYLES:
						portraits.append_array(["%s_%s_%s" % [gender, age, hair], "%s_%s_%s_glasses" % [gender, age, hair]])
			return portraits
		"clipart":  # the edit's clipart stuck to people on stage, each frame of each (rules/clipart.gd CLIPS; tools/art/clipart.py)
			return Clipart.ids()
		"reaction":  # each portrait's face in each TV mood, a close-up ("w_60s_perm_glasses_shock": captions.gd REACTIONS;
			# tools/art/portraits.py, from the image model's redrawing of the portrait, in the same encoding)
			var faces: Array = []
			for portrait in ids("portrait"):
				for mood in Captions.REACTIONS:
					faces.append("%s_%s" % [portrait, mood])
			return faces
	return []

## Where the art is (tests point it at their own).
static var folder := "res://art/"
static var used := {}  # key -> "image", "drawn" (in code) or "broken" (its image wouldn't load)
static var _manifest = null  # (read once)
static var _textures := {}
## Faces of people's own (ai/portrait_maker.gd), made during the game and kept with the bar, not
## in the art folder: "portrait/own_..." -> the layer's texture. Kept through reset(), as they're the bar's.
static var own := {}


## Forget everything read (after changing folder).
static func reset() -> void:
	_manifest = null
	_textures = {}
	used = {}


## The manifest: {key: {"file", "source", "licence"}}. None, or unreadable, is no art.
static func manifest() -> Dictionary:
	if _manifest == null:
		_manifest = {}
		var path := folder + "manifest.json"
		if FileAccess.file_exists(path):
			var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
			if parsed is Dictionary:
				_manifest = parsed
			else:
				push_error("Art: %s isn't a JSON object: everything's drawn in code" % path)
	return _manifest


## Whether this has an image (one that loads).
static func has(key: String) -> bool:
	return texture(key) != null


## The image for a key, or null (none, or it wouldn't load: an error, once).
static func texture(key: String) -> Texture2D:
	if own.has(key):
		return own[key]
	if _textures.has(key):
		return _textures[key]
	var found: Texture2D = null
	var entry = manifest().get(key, {})
	if entry is Dictionary and str(entry.get("file", "")) != "":
		var path := folder + str(entry["file"])
		if ResourceLoader.exists(path):
			found = load(path) as Texture2D
		if found == null:
			if FileAccess.file_exists(path) and not ResourceLoader.exists(path):  # (new art the editor hasn't seen yet)
				push_error("Art: %s's image %s isn't imported yet (open the project in the Godot editor once): drawn in code instead" % [key, path])
			else:
				push_error("Art: %s's image %s couldn't be loaded: drawn in code instead" % [key, path])
			used[key] = "broken"
	_textures[key] = found
	return found


## Puts a key's image on the stage, its pixels SCALE times over (or scale: 1 on a pixel grid
## of its own, like the street's): its bottom-centre at spot
## (anchor "bottom": things standing) or its top-centre (anchor "top": things hanging). The
## image ("topleft": spot is its top-left corner), or null if there's none (then draw it in code, and say so: drawn()).
static func place(parent: Control, key: String, spot: Vector2, anchor: String = "bottom", scale: int = SCALE) -> TextureRect:
	var image := texture(key)
	if image == null:
		return null
	var rect := TextureRect.new()
	rect.name = "Art_" + key.replace("/", "_")
	rect.texture = image
	rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_SCALE
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	PixelLight.light(rect, "street" if key.begins_with("street/") else ("tarp" if key.begins_with("tarp/") else "tent"))  # (by the hour: pixel_light.gd)
	rect.size = image.get_size() * scale
	rect.position = (spot - Vector2(rect.size.x / 2, rect.size.y if anchor == "bottom" else 0.0)).round()
	if anchor == "topleft":  # (spot is its top-left corner: on a grid's lines)
		rect.position = spot
	else:  # (onto the grid's lines, so its pixels line up with everything else's)
		rect.position = (rect.position / scale).round() * scale
	parent.add_child(rect, true)  # (readable names: a second lantern is Art_touch_lanterns2)
	used[key] = "image"
	return rect


## A key drawn in code (no image yet).
static func drawn(key: String) -> void:
	if not used.has(key):
		used[key] = "drawn"


## For the night's stats: {"images": [keys], "drawn": [keys], "broken": [keys]}, each sorted.
static func summary() -> Dictionary:
	var out := {"images": [], "drawn": [], "broken": []}
	for key in used:
		out[{"image": "images", "drawn": "drawn", "broken": "broken"}[used[key]]].append(key)
	for list in out.values():
		list.sort()
	return out


## What's wrong with a manifest, if anything: each key a kind and id the game has, its file
## there, and where it came from and its licence given, and in LICENSE-ASSETS.md (licences:
## that file's text).
static func check_manifest(entries: Dictionary, licences: String) -> Array:
	var problems: Array = []
	var known := {}  # kind -> {id: true} (looked up once a kind: the faces are hundreds)
	for key in entries:
		var parts := str(key).split("/")
		if parts.size() == 2 and not known.has(parts[0]):
			known[parts[0]] = {}
			for id in ids(parts[0]):
				known[parts[0]][str(id)] = true
		if parts.size() != 2 or known[parts[0]].is_empty():
			problems.append("%s: no such kind of art (\"kind/id\", the kinds in art.gd's ids())" % key)
			continue
		if not known[parts[0]].has(parts[1]):
			problems.append("%s: no %s called \"%s\"" % [key, parts[0], parts[1]])
		var entry = entries[key]
		if not entry is Dictionary:
			problems.append("%s: not {\"file\", \"source\", \"licence\"}" % key)
			continue
		var file := str(entry.get("file", ""))
		if file == "" or not FileAccess.file_exists(folder + file):
			problems.append("%s: its file \"%s\" isn't in %s" % [key, file, folder])
		for field in ["source", "licence"]:
			if str(entry.get(field, "")).strip_edges() == "":
				problems.append("%s: no %s" % [key, field])
		if file != "" and not licences.contains(file):
			problems.append("%s: %s isn't listed in LICENSE-ASSETS.md" % [key, file])
	return problems
