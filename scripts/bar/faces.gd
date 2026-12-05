extends RefCounted
## Faces of their own (ai/portrait_maker.gd): the image model makes the owner a face of their own as a
## new bar's made, in the gap when the GPU's free (Ollama lets go, ComfyUI starts, three casting
## photos, each split by rules/portrait_split.gd and the best picked, ComfyUI stops); the PD can step
## in on the setup screen (pick another, or reshoot). The regulars' faces, and every face's TV moods,
## are made after closing (3am, once the diary's written: the summary page's backstage note and the
## shoot, "Do it another time"), and the PD can recast a regular's face from the summary page (📷).
## Offline, off in the settings, without ComfyUI, or when every picture fails: the library's face.
## A face of their own is read in from the bar's pictures (own_face, own_moods) as it's drawn.
## (Part 15 of splitting visit.gd: see DEVLOG.md, 5 December 2026.)

const Night = preload("res://scripts/bar/night.gd")
const Captions = preload("res://scripts/rules/captions.gd")
const Text = preload("res://scripts/rules/text.gd")
const Art = preload("res://scripts/ui/art.gd")
const PeopleArt = preload("res://scripts/ui/people_art.gd")
const PortraitRules = preload("res://scripts/rules/portraits.gd")
const PortraitSplit = preload("res://scripts/rules/portrait_split.gd")
const PortraitMaker = preload("res://scripts/ai/portrait_maker.gd")
const RecastScreen = preload("res://scripts/ui/recast_screen.gd")
const PortraitHover = preload("res://scripts/ui/portrait_hover.gd")
const SaveStore = preload("res://scripts/save/save_store.gd")
const SummaryPage = preload("res://scripts/ui/summary_page.gd")
const Hooks = preload("res://scripts/test_hooks.gd")
const DebugLog = preload("res://scripts/debug_log.gd")

## Nights a regular's casting photos are tried when none come out at all (ComfyUI stuck or gone,
## not their face splitting badly) before they keep the library's for good (their "face_tries").
const FACE_NIGHTS := 3
const REGULARS_A_GAP := 3  # regulars' faces made in one gap (each about 20 seconds: three pictures and their splits)
const SHOOT_EARLIER := 8  # the shoot's earlier pictures kept beside the newest
const SHOOT_BIG := SummaryPage.SHOOT_BIG  # (the newest picture made after closing)
const SHOOT_SMALL := Vector2(40, 50)
const MOODS_A_GAP := 2  # people whose moods are made in one gap (7 pictures each, one a mood: about 65 to 80s a person on the 26th, so about 2½ minutes)
const MOOD_SEEDS := 2  # pictures of a mood at most: the second only if the first scores worse than MOOD_CLEAN_ENOUGH (portrait_maker.gd redraw's retry_over)
## A mood's best seed is kept only if it scored at least this well (react_score: lower is better).
## The art tool's own line for "looks like someone else"; the library's 882 picks all scored
## under it (median about 0.1, the worst 0.56: shock).
const MOOD_CLEAN_ENOUGH := 0.6
## Nights a mood's tried, its best scoring worse than MOOD_CLEAN_ENOUGH, before the calm face
## stands in for good (the face's "mood_tries"): 29 Nov, Lee Tae-hyun's seven moods all scored
## over 1.0 every night, 14 pictures a night for nothing. A night nothing came out isn't counted.
const MOOD_NIGHTS := 2

var night: Night  # the AI, the owner, the stats, before_night, the night's number

## The owner's casting photos, before the first night. The bar waits for them as for the setup.
var maker: Node  # PortraitMaker, while ComfyUI's ours to use
var comfy_open := false
var comfy_early_after: Array = []  # (for the tests)
var casting := false  # photos being taken now
var casting_photos: Array = []  # this round's: [{"seed", "picture", "split", "score"}]
var casting_pick := -1  # which of them is the owner's face
var casting_rounds := 0
var faces_story := {}  # what happened, for the night's stats (before_night["faces"])
var casting_regulars := false  # the regulars' photos being taken now (the bar, and the next night, wait)
var regulars_shot := [0, 0]  # ...how many done, of how many (for the setup screen's call sheet)
## Recasting a regular's face at 3am.
var recast: Control  # RecastScreen, while the PD's recasting a regular's face (3am)
var recast_button: Button
var recast_photos: Array = []  # the regular's three: [{"seed", "picture", "split", "score"}]
var recast_id := ""  # whose
var recast_shooting := false
var recast_story := {}  # what the PD did, for the next night's stats (before_night["faces_recast"])
## The summary page's pieces for the faces after closing (handed over as it's built).
var backstage: Label  # the note while the faces after closing are made (tell_backstage)
var backstage_plan := {}  # {"total": pictures planned, "done", "since": msec of the first picture asked for}
## The shoot, beside the backstage note: each picture as it's made after closing (show_shoot),
## the newest big, the ones before it small beside it; whose photos are being taken (shoot_who).
var shoot: HBoxContainer
var shoot_latest: TextureRect
var shoot_caption: Label
var shoot_strip: HBoxContainer
var shoot_who := ""
var shoot_best := -1.0  # (the last regular's cleanest casting photo's score, -1 for none: cast_regulars counts it)
var shoot_shown := 0
## "Do it another time" (put_off_faces): the button under the shoot while the faces after closing
## are made, whether it's been pressed this gap, and how many pictures were done when it was.
var put_off_button: Button
var put_off := false
var put_off_at := 0
var own_missing := {}  # faces of their own whose pictures weren't with the bar (noted once)

# The scene's live state and doings (Callables, as the other parts have them).
var host: Node  # the tent's scene: the image model and the recasting screen go in it
var closed: Callable  # () -> bool: the bar's closed (or closing)
var stopped: Callable  # () -> bool: the scene's stopping
var opening_steps: Callable  # () -> Dictionary: the steps of making a new bar done so far
var typing: Callable  # () -> Label: the typing line (what the make-up artist's doing)
var let_ai_go: Callable  # () -> bool (awaited): Ollama lets go of the GPU
var titles_wait: Callable  # () -> Dictionary: how long the faces waited for the titles
var regulars: Callable  # () -> Array: the bar's regulars
var regular: Callable  # (id) -> Dictionary: one of them, {} for nobody
var setup_screen: Callable  # () -> Control: the setup screen, while it's open
var owner_display: Callable  # () -> String: the owner's name as shown
var owner_node: Callable  # () -> Control: the owner on stage
var update_owner_hover: Callable  # (): the owner's hover redone
var three_am: Callable  # () -> ThreeAm: its writing_up
var summary_buttons: Callable  # () -> Array: the summary page's buttons, held while the faces are made
var night_written: Callable  # () -> bool: tonight's written up
var leave_requested: Callable  # () -> bool: Close the bar's been asked for
var sync_feed: Callable  # (): the clips make room for the shoot
var library_portraits: Callable  # () -> Array: the library's portraits


func _init(the_night: Night) -> void:
	night = the_night


func _say_typing(text: String) -> void:
	var label: Label = typing.call()
	if label != null and is_instance_valid(label):
		label.text = text


func _typing_text() -> String:
	var label: Label = typing.call()
	return label.text if label != null and is_instance_valid(label) else ""


## A face of their own (ai/portrait_maker.gd: person["face"]), its portrait id once its layer's
## read from the bar's pictures into Art.own (and its moods': own_moods); "" for none, or if its
## picture's gone (the library's then).
func own_face(person: Dictionary) -> String:
	var face = person.get("face", {})
	if not face is Dictionary or str(face.get("key", "")) == "":
		return ""
	var key := str(face["key"])
	if not Art.own.has("portrait/" + key):
		var layer := SaveStore.load_picture(str(Game.bar.get("id", "")), str(face.get("file", "")))
		if layer == null:
			if not own_missing.has(key):
				own_missing[key] = true
				DebugLog.say("Faces", "%s's own face (%s) isn't with the bar: the library's instead" % [str(person.get("name", "?")), face.get("file", "?")])
			return ""
		Art.own["portrait/" + key] = layer
	own_moods(person, face, key)  # (and their moods, any made: the calm face stands in for the rest)
	return key


# --- The owner's casting photos ---------------------------------------------------------------------

## Why there'll be no face of their own ("" if there can be one): the owner's, or the regulars'.
func why_no_faces(for_regulars: bool = false) -> String:
	var setting := str(night.ai.settings.get("faces", "owner_and_regulars"))
	if setting == "off":
		return "off in the AI settings"
	if for_regulars and setting != "owner_and_regulars":
		return "the AI settings make the owner's only"
	if not Hooks.fake_comfy.is_empty():
		return ""
	if night.ai.offline:
		return "offline: %s" % night.ai.offline_reason
	return ""


## ComfyUI started as the AI starts inventing the owner (PortraitMaker.launch), not at the faces step:
## its start-up (about 25s from cold) needs no GPU, so it's done by the time the AI's made the bar
## (started after the owner on the 26th, 15s of it was still waited for: the owner took 15s).
## The model loads with the first picture, after Ollama's let go (cast_owner_face).
func start_comfy_early() -> void:
	if maker != null or why_no_faces() != "" or stopped.call():  # (not closed(): the bar isn't saved yet)
		return
	maker = PortraitMaker.new()
	host.add_child(maker)
	maker.launch()
	comfy_early_after = (opening_steps.call() as Dictionary).keys()  # (the steps of making the bar already done: none, so it overlaps them all)


## The owner's casting photos (see above). Never stops the bar: anything wrong, the library's face.
func cast_owner_face() -> void:
	var why := why_no_faces()
	if why != "":
		if maker != null:  # (started early, and not wanted after all)
			await close_casting()
		faces_story = {"owner": "library", "why": why}
		DebugLog.say("Faces", "the owner keeps the library's face: %s" % why)
		tell_setup_casting()
		return
	casting = true
	tell_setup_casting()
	_say_typing("The casting photographer's setting up...")
	var let_go: bool = await let_ai_go.call()
	DebugLog.say("Faces", "Ollama let go of the model" if let_go else "Ollama didn't let go of the model (it may not have had it loaded)")
	if closed.call():
		casting = false
		return
	if maker == null:  # (else started early, start_comfy_early)
		maker = PortraitMaker.new()
		host.add_child(maker)
	var problem: String = await maker.open()
	maker.counts.merge(night.ai.last_let_go, true)  # (whether Ollama really let go of the GPU first: ai.gd let_go)
	maker.counts.merge(titles_wait.call(), true)
	comfy_open = problem == ""
	if comfy_open and not closed.call():
		await shoot_owner()
	_say_typing("")
	if casting_photos.is_empty():
		var reason := problem if problem != "" else "every picture failed (%s)" % maker.last_error
		faces_story = {"owner": "library", "why": reason}
		DebugLog.say("Faces", "the owner keeps the library's face: %s" % reason)
	faces_story.merge(maker.counts, true)
	casting = false
	tell_setup_casting()
	if why_no_faces(true) == "" and not closed.call():  # (then the first regulars, while ComfyUI's ours)
		var people := regulars_without_faces()
		if not people.is_empty():
			if comfy_open:
				faces_story["regulars"] = await cast_regulars(people)
			else:
				faces_story["regulars"] = {"why": problem, "waiting": people.size()}
				DebugLog.say("Faces", "the regulars keep the library's faces for now: %s" % problem)
			if maker != null:
				faces_story.merge(maker.counts, true)


## A round of three casting photos of the owner; the best split's their face (by the game), unless
## none came out (the face they had stays).
func shoot_owner() -> void:
	_say_typing("The casting photographer's taking the owner's photos...")
	var prompt := casting_prompt(night.owner, night.owner.get("look", {}))
	DebugLog.say("Faces", "the owner's casting photos: %s" % prompt)
	var photos: Array = await maker.make(prompt, "owner", 3, casting_seed(), PortraitRules.split_name("owner", night.owner.get("look", {})))
	if closed.call() or photos.is_empty():
		return
	casting_rounds += 1
	casting_photos = photos
	use_owner_face(PortraitSplit.best(photos), "game")


## The owner's face from this round's photo k, by "game" or "pd": kept with the bar (the layer, and
## the model's picture for the moods to come), on them from now on.
func use_owner_face(k: int, by: String) -> void:
	if k < 0 or k >= casting_photos.size() or not Game.bar.has("id"):
		return
	var photo: Dictionary = casting_photos[k]
	var pic_seed := int(photo["seed"])
	var face := keep_face("owner", photo, by)
	if face.is_empty():
		DebugLog.say("Faces", "couldn't keep the owner's face with the bar: the library's instead")
		return
	casting_pick = k
	night.owner["face"] = face
	Game.bar["owner"]["face"] = face.duplicate()
	Game.save()
	faces_story.erase("why")
	faces_story.merge({"owner": "own", "by": by, "score": face["score"], "rounds": casting_rounds}, true)
	if maker != null:
		faces_story.merge(maker.counts, true)
	DebugLog.say("Faces", "the owner's face: seed %d (score %.3f), picked by the %s" % [pic_seed, float(photo["score"]), by])
	var on_stage: Control = owner_node.call()
	var hover: PortraitHover = on_stage.get_node_or_null("Hover") as PortraitHover if is_instance_valid(on_stage) else null
	if hover != null:
		hover.picked_for = {}  # (picked again, now with their own)
	update_owner_hover.call()


## The PD picks another of the photos on the setup screen.
func pd_picks_owner_face(k: int) -> void:
	if casting or k == casting_pick:
		return
	use_owner_face(k, "pd")
	tell_setup_casting()


## The PD wants three more photos (ComfyUI's still ours until the setup's closed).
func reshoot_owner_face() -> void:
	if casting or casting_regulars or not comfy_open or maker == null or closed.call():
		return
	casting = true
	faces_story["reshoots"] = int(faces_story.get("reshoots", 0)) + 1
	DebugLog.say("Faces", "the PD wants the owner's photos reshot")
	tell_setup_casting()
	await shoot_owner()
	_say_typing("")
	if closed.call():
		return
	if faces_story.get("owner", "") == "own":
		faces_story["by"] = "pd"  # (the PD's call to reshoot, the game's pick of the three)
	faces_story.merge(maker.counts, true)
	casting = false
	tell_setup_casting()


## Done with the image model: ComfyUI stopped (if it was ours), and what happened for the stats.
func close_casting() -> void:
	if maker != null:
		await maker.close()
		if not is_instance_valid(maker):
			return  # (the bar closed meanwhile)
		faces_story.merge(maker.counts, true)
		maker.queue_free()
		maker = null
	comfy_open = false
	if not faces_story.is_empty():
		night.before_night["faces"] = faces_story.duplicate()


## The setup screen's casting photos, as they are now.
func tell_setup_casting() -> void:
	var screen: Control = setup_screen.call()
	if screen == null or not is_instance_valid(screen):
		return
	var faces: Array = []
	for photo in casting_photos:
		faces.append({"texture": PeopleArt.paint_portrait(night.owner.get("look", {}), photo["split"]["layer"]), "score": float(photo["score"])})
	var status := "shooting" if casting else ("ready" if not faces.is_empty() else ("none" if not faces_story.is_empty() else "waiting"))
	screen.show_casting({"status": status, "why": str(faces_story.get("why", "")), "faces": faces, "pick": casting_pick,
		"can_reshoot": comfy_open and not casting and not casting_regulars, "owner": owner_display.call() if not night.owner.is_empty() else "the owner",
		"regulars": "Now the regulars' photos (the game picks theirs: you can recast them at 3am)..." if casting_regulars else "",
		"bar": str(Game.bar.get("name", "")), "regulars_done": int(regulars_shot[0]), "regulars_of": int(regulars_shot[1])})


## A new seed for a round of casting photos (three in a row from it).
func casting_seed() -> int:
	return (randi() % 90000 + 10000) * 10


## A face of their own from a casting photo, kept with the bar (the split's layer, and the model's
## picture, for the moods to come) and read into Art.own: its record (a person's "face"), or {} if
## it couldn't be kept. tag: whose ("owner", or a regular's face_tag).
func keep_face(tag: String, photo: Dictionary, by: String) -> Dictionary:
	if not Game.bar.has("id"):
		return {}
	var pic_seed := int(photo["seed"])
	var id := str(Game.bar["id"])
	var file := "portrait_%s_%d.png" % [tag, pic_seed]
	var picture_file := "portrait_%s_%d_picture.png" % [tag, pic_seed]
	var layer: Image = photo["split"]["layer"]
	if SaveStore.save_picture(id, file, layer) != OK:
		return {}
	SaveStore.save_picture(id, picture_file, photo["picture"])
	var key := PortraitRules.own_key(id, tag, pic_seed)
	Art.own["portrait/" + key] = ImageTexture.create_from_image(layer)
	return {"key": key, "file": file, "picture": picture_file, "seed": pic_seed, "score": snappedf(float(photo["score"]), 0.001), "by": by}


## A regular's name in the bar's pictures and their portrait ids.
func face_tag(person: Dictionary) -> String:
	return str(person.get("id", "regular")).replace("/", "_").replace(" ", "-")


## The regulars still to get a face of their own: no "face" yet. (One whose photos didn't come
## out keeps the library's, {"key": "", "why"}, and isn't tried again: the PD can recast them.)
## Whether the owner has never had a face of their own made (a bar made with faces off, or
## offline, or whose casting photos all failed): not one that's the library's for good.
func owner_without_face() -> bool:
	var face: Variant = Game.bar.get("owner", {}).get("face", null)
	return not (face is Dictionary and not (face as Dictionary).is_empty())


## After closing: the owner's casting photos, the game's pick their face (as a new bar's are,
## without the PD's say: they can reshoot when they next set the show up). "own", or "library"
## (none came out: tried again next time).
func cast_owner_after() -> String:
	shoot_who = str(night.owner.get("name", "the owner"))
	tell_backstage()
	casting_photos = []
	casting_pick = -1
	await shoot_owner()
	var got := "own" if casting_pick >= 0 else "library"
	DebugLog.say("Faces", "after closing, the owner's face: %s" % ("their own, from the casting photos" if got == "own" else "none came out, the library's till next time"))
	return got


func regulars_without_faces() -> Array:
	return (regulars.call() as Array).filter(func(each): return not (each.get("face", {}) is Dictionary and not (each.get("face", {}) as Dictionary).is_empty()))


## Casting photos of these regulars, up to REGULARS_A_GAP of them (the rest next time), each
## auto-picked (shoot_regular). After maker.open(). What happened, for the stats: {"own",
## "library", "left" (still to do), "names"}.
func cast_regulars(people: Array) -> Dictionary:
	casting_regulars = true
	regulars_shot = [0, mini(people.size(), REGULARS_A_GAP)]
	tell_setup_casting()
	var story := {"own": 0, "library": 0, "left": maxi(0, people.size() - REGULARS_A_GAP), "names": []}
	for each in people.slice(0, REGULARS_A_GAP):
		if closed.call() or maker == null or put_off or maker.ended != "":
			break
		var got := await shoot_regular(each)
		regulars_shot[0] = int(regulars_shot[0]) + 1
		tell_setup_casting()
		if got == "later":  # (put off part-way: they wait for the next gap, nothing marked)
			break
		story[got] = int(story.get(got, 0)) + 1
		if shoot_best >= 0.0:  # (their cleanest casting photo's score, kept or not: the 1 Dec baseline, 4 of 8 all over 0.30)
			story["best"] = story.get("best", []) + [snappedf(shoot_best, 0.001)]
		story["names"].append(str(each.get("name", "?")) + {"own": "", "library": " (the library's)", "again": " (again next night)"}[got])
	if put_off or (maker != null and maker.ended != ""):
		story["left"] = people.size() - story["names"].size()
	_say_typing("")
	casting_regulars = false
	tell_setup_casting()
	return story


## A casting photo's prompt for someone (the owner or a regular): their look, and their manner
## (PortraitRules.manner_of, never their clothes or hair), noted when it's dropped for naming one.
func casting_prompt(person: Dictionary, look: Dictionary) -> String:
	var manner := PortraitRules.manner_of(person)
	if str(manner["dropped"]) != "":
		DebugLog.say("Faces", "%s's manner left out of the casting photos, as it says how they look (\"%s\"): %s" % [person.get("name", "someone"), manner["dropped"], person.get("personality", person.get("speech_style", ""))])
	return PortraitRules.prompt_for(str(person.get("gender", "")), look, int(person.get("age", 0)), str(manner["text"]))


## Three casting photos of a regular, the cleanest split their face if it's clean enough
## (PortraitRules.CLEAN_ENOUGH), else the library's for good (noted with why). "own" or "library",
## or "later" when the PD put the rest off part-way (put_off) and none of those made would do: no
## face set, so they're tried again next time.
func shoot_regular(person: Dictionary) -> String:
	var who := str(person.get("name", "a regular"))
	var look: Dictionary = person.get("look", {})
	_say_typing("The casting photographer's taking %s's photos..." % who)
	shoot_who = who
	shoot_best = -1.0
	tell_backstage()
	var prompt := casting_prompt(person, look)
	DebugLog.say("Faces", "%s's casting photos: %s" % [who, prompt])
	var photos: Array = await maker.make(prompt, face_tag(person), 3, casting_seed(), PortraitRules.split_name(face_tag(person), look))
	if closed.call():
		return "library"
	var k := PortraitSplit.best(photos) if not photos.is_empty() else -1
	shoot_best = float(photos[k]["score"]) if k >= 0 else -1.0
	var most: float = PortraitRules.CLEAN_ENOUGH if is_nan(Hooks.clean_enough) else Hooks.clean_enough
	if put_off and (k < 0 or float(photos[k]["score"]) > most):
		DebugLog.say("Faces", "%s's casting photos put off to another time (%d of 3 made, none kept): tried again next time" % [who, photos.size()])
		return "later"
	var why := ""
	if k < 0:
		why = "every picture failed (%s)" % (maker.last_error if maker != null else "?")
		var tries := int(person.get("face_tries", 0)) + 1
		if tries < FACE_NIGHTS:  # (nothing came out: ComfyUI's fault, not their face's, so tried again)
			person["face_tries"] = tries
			Game.save()
			DebugLog.say("Faces", "%s keeps the library's face tonight, tried again next night (%d of %d nights): %s" % [who, tries, FACE_NIGHTS, why])
			return "again"
		why += ", %d nights running" % tries
	elif float(photos[k]["score"]) > most:
		why = "none split cleanly enough (the best scored %.3f, over %.2f)" % [float(photos[k]["score"]), most]
	var face := keep_face(face_tag(person), photos[k], "game") if why == "" else {}
	if why == "" and face.is_empty():
		why = "couldn't keep it with the bar"
	if why != "":
		person["face"] = {"key": "", "why": why, "night": night.number}
		person.erase("face_tries")
		Game.save()
		DebugLog.say("Faces", "%s keeps the library's face for good (the PD can recast them): %s" % [who, why])
		return "library"
	person["face"] = face
	person.erase("face_tries")
	Game.save()
	DebugLog.say("Faces", "%s's face: seed %d (score %.3f), picked by the game" % [who, int(face["seed"]), float(face["score"])])
	return "own"


# --- After closing: the regulars' faces and the moods, backstage ------------------------------------

## 3am, once the diary's written: faces of their own for the regulars without one (tonight's new
## regulars, or ones from before the setting allowed it), then the TV moods for the faces of their
## own without them (make_moods), in the gap before the next night, the summary page's buttons
## waiting: Ollama lets go, ComfyUI starts, and it's stopped again before the next night's first AI
## call. Counted in tonight's stats ("faces_after") and noted.
func faces_after_closing() -> void:
	var setting := str(night.ai.settings.get("faces", "owner_and_regulars"))
	var people := regulars_without_faces() if setting == "owner_and_regulars" else []
	var owner_too := owner_without_face() and setting != "off"  # (a bar made with faces off, as autoplay's are: the owner's too, first)
	if (people.is_empty() and not owner_too and faces_wanting_moods().is_empty()) or closed.call():
		return
	var why := why_no_faces()
	if why != "":
		night.stats.story["faces_after"] = {"why": why, "waiting": people.size(), "moods_waiting": faces_wanting_moods().size()}
		DebugLog.say("Faces", "%d %s keep the library's faces, %d faces of their own their calm one, for now: %s" % [people.size(), "regular" if people.size() == 1 else "regulars", faces_wanting_moods().size(), why])
		return
	var at_3am: Object = three_am.call()
	at_3am.writing_up = true
	for button in summary_buttons.call():
		button.disabled = true
	backstage_plan = {"total": planned_pictures(people) + (3 if owner_too else 0), "done": 0, "since": 0}
	clear_shoot()
	show_put_off(true)
	_say_typing("The image model's being set up for the make-up artist...")
	tell_backstage()
	DebugLog.say("Faces", "after closing: about %d pictures to make (%d regulars' casting photos, then the moods)" % [int(backstage_plan["total"]), mini(people.size(), REGULARS_A_GAP)])
	var let_go: bool = await let_ai_go.call()
	DebugLog.say("Faces", "after closing: Ollama let go of the model" if let_go else "after closing: Ollama didn't let go of the model (it may not have had it loaded)")
	var story := {}
	if put_off and not closed.call():  # (put off before ComfyUI was started: not started at all)
		story = {"why": "the PD put them off to another time", "waiting": people.size(), "moods_waiting": faces_wanting_moods().size()}
		DebugLog.say("Faces", "after closing, put off before ComfyUI started: everyone waits for the next gap")
	elif not closed.call():
		maker = PortraitMaker.new()
		host.add_child(maker)
		maker.picture_done.connect(picture_backstage)
		maker.picture_made.connect(show_shoot)
		var problem: String = await maker.open()
		maker.counts.merge(night.ai.last_let_go, true)  # (whether Ollama really let go of the GPU first: ai.gd let_go)
		maker.counts.merge(titles_wait.call(), true)
		backstage_plan["since"] = Time.get_ticks_msec()
		tell_backstage()
		if problem == "" and not closed.call() and not put_off:
			var owner_story := ""
			if owner_too:
				owner_story = await cast_owner_after()
			if not people.is_empty() and not closed.call() and not put_off:
				story = await cast_regulars(people)
			if owner_story != "":
				story["owner"] = owner_story
			var moody := faces_wanting_moods()  # (tonight's new faces too, once they're made)
			if not moody.is_empty() and not closed.call() and maker != null and not put_off:
				story["moods"] = await make_moods(moody)
		else:
			story = {"why": problem if problem != "" else ("the PD put them off to another time" if put_off else "the bar closed"), "waiting": people.size(), "moods_waiting": faces_wanting_moods().size()}
			DebugLog.say("Faces", "after closing, the regulars keep the library's faces and their own faces their calm one, for now: %s" % story["why"])
		if maker != null:
			await maker.close()
			if maker != null:
				story.merge(maker.counts, true)
				maker.queue_free()
				maker = null
	show_put_off(false)
	if put_off:
		story["put_off"] = put_off_at
	story["planned"] = int(backstage_plan.get("total", 0))
	note_fewer(story)
	put_off = false  # (the next gap, or a new bar's casting, starts afresh)
	if shoot_shown > 0:
		story["shown"] = shoot_shown
		shoot_caption.text = "Tonight's shoot: %d %s, the last one big" % [shoot_shown, "picture" if shoot_shown == 1 else "pictures"]
	night.stats.story["faces_after"] = story
	backstage_plan = {}
	tell_backstage()
	_say_typing("")
	at_3am.writing_up = false
	for button in summary_buttons.call():
		button.disabled = Game.autoplay != null
	update_recast_button()


## After closing: when fewer pictures were made than planned, why (noted): the shoot ended or was
## put off, regulars whose photos didn't come out (tried again next night, or the library's for
## good), the moods planned for a new face that never came, or failures along the way.
func note_fewer(story: Dictionary) -> void:
	var planned := int(story.get("planned", 0))
	var made := int(story.get("made", 0))
	if planned <= 0 or made >= planned:
		return
	DebugLog.say("Faces", "after closing: %d of about %d pictures made: %s" % [made, planned, fewer_why(story)])


## Why fewer were made than planned, from the gap's story (faces_after_closing): "the shoot ended
## (ComfyUI stuck again after its restart) · 2 regulars' photos didn't come out, tried again next
## night · the moods planned for their new faces not made, as no face came out".
static func fewer_why(story: Dictionary) -> String:
	var parts := PackedStringArray()
	if story.has("why"):
		parts.append("none tried: " + str(story["why"]))
	if str(story.get("ended", "")) != "":
		parts.append("the shoot ended (%s)" % str(story["ended"]))
	if story.has("put_off"):
		parts.append("the PD put the rest off")
	var again := int(story.get("again", 0))
	if again > 0:
		parts.append("%d %s photos didn't come out, tried again next night" % [again, "regular's" if again == 1 else "regulars'"])
	var library := int(story.get("library", 0))
	if library > 0:
		parts.append("%d kept the library's face for good" % library)
	if (again > 0 or library > 0) and Hooks.own_moods:
		parts.append("the moods planned for their new %s not made, as no face came out" % ("face" if again + library == 1 else "faces"))
	if int(story.get("left", 0)) > 0:
		parts.append("%d still to do another night" % int(story["left"]))
	if parts.is_empty() and int(story.get("failed", 0)) > 0:
		parts.append("%d failed along the way" % int(story["failed"]))
	if parts.is_empty():
		parts.append("fewer moods needed a second try than allowed for")
	return " · ".join(parts)


## About how many pictures this gap will make: the regulars' casting photos (three each, up to
## REGULARS_A_GAP), then MOODS_A_GAP people's moods (one each of the moods they're missing, retries aside;
## a regular cast tonight is missing all of them), the owner first.
func planned_pictures(people: Array) -> int:
	var cast: Array = people.slice(0, REGULARS_A_GAP)
	var total := cast.size() * 3
	var moody: Array = faces_wanting_moods().map(func(each): return moods_wanting(each["person"]["face"]).size())
	if Hooks.own_moods:
		for _each in cast:
			moody.append(Captions.REACTIONS.size())  # (once they've their face; roughly in turn)
	for wanted in moody.slice(0, MOODS_A_GAP):
		total += int(wanted)
	return total


## A picture's come out after closing (PortraitMaker.picture_made): shown on the summary page
## under the backstage note, the newest big and the ones before it small beside it (up to
## SHOOT_EARLIER), each saying whose and what on hover. Counted (tonight's faces_after "shown")
## and noted.
func show_shoot(picture: Image, person: String, mood: String) -> void:
	if shoot == null or not is_instance_valid(shoot) or picture == null or picture.is_empty():
		return
	var what := "%s's %s" % [shoot_who if shoot_who != "" else person, ("face for the TV, %s" % mood) if mood != "" else "casting photo"]
	if shoot_latest.texture != null:  # (the last newest moves into the strip, the newest of them first)
		var earlier := SummaryPage.picture(shoot_latest.texture, SHOOT_SMALL, shoot_latest.tooltip_text)
		earlier.name = "ShootEarlier%d" % shoot_shown
		shoot_strip.add_child(earlier)
		shoot_strip.move_child(earlier, 0)
		while shoot_strip.get_child_count() > SHOOT_EARLIER:
			var oldest := shoot_strip.get_child(shoot_strip.get_child_count() - 1)
			shoot_strip.remove_child(oldest)
			oldest.queue_free()
	var small := picture.duplicate() as Image  # (kept small: the model's picture is still being split)
	small.resize(int(SHOOT_BIG.x) * 2, int(SHOOT_BIG.y) * 2, Image.INTERPOLATE_BILINEAR)
	shoot_latest.texture = ImageTexture.create_from_image(small)
	shoot_latest.tooltip_text = Text.tip(what)
	shoot_caption.text = "Just made: " + what
	shoot.visible = true
	sync_feed.call()  # (the clips make room)
	shoot_shown += 1
	DebugLog.say("Faces", "the shoot on the summary page: %s (picture %d tonight)" % [what, shoot_shown])


## The shoot emptied for a new gap's pictures, and hidden until the first comes out.
func clear_shoot() -> void:
	shoot_shown = 0
	shoot_who = ""
	if shoot == null or not is_instance_valid(shoot):
		return
	for each in shoot_strip.get_children():
		shoot_strip.remove_child(each)
		each.queue_free()
	shoot_latest.texture = null
	shoot_latest.tooltip_text = Text.tip("")
	shoot_caption.text = ""
	shoot.visible = false
	sync_feed.call()


## The "Do it another time" button beside the shoot: shown (and ready) while the faces after
## closing are made, gone after.
func show_put_off(on: bool) -> void:
	if on:
		put_off = false
		put_off_at = 0
	if put_off_button == null or not is_instance_valid(put_off_button):
		return
	put_off_button.visible = on
	put_off_button.disabled = not on
	put_off_button.text = "Do it another time"


## "Do it another time" pressed while the faces after closing are made: the picture being made
## finished and kept (PortraitMaker.stop_soon), every face and mood done so far kept, then ComfyUI
## stopped as usual. Whoever wasn't reached (or whose photos so far weren't clean enough) waits
## for the next gap, nothing marked for good. Noted, and counted (faces_after "put_off": the
## pictures done when it was pressed).
func put_off_faces() -> void:
	if put_off or backstage_plan.is_empty():
		return
	put_off = true
	put_off_at = int(backstage_plan["done"])
	if maker != null:
		maker.stop_soon()
	if put_off_button != null and is_instance_valid(put_off_button):
		put_off_button.disabled = true
		put_off_button.text = "Stopping after this picture..."
	_say_typing("The make-up artist's finishing this picture, the rest another time...")
	tell_backstage()
	DebugLog.say("Faces", "Do it another time pressed after %d %s: the one being made finished and kept, the rest next time" % [put_off_at, "picture" if put_off_at == 1 else "pictures"])


## A picture's done (made or not): the backstage note moves on.
func picture_backstage() -> void:
	if backstage_plan.is_empty():
		return
	backstage_plan["done"] = int(backstage_plan["done"]) + 1
	tell_backstage()


## The summary page's note while the faces after closing are made: what the make-up artist's doing
## (the same words as the typing line), how far through, and about how long's left from how long
## the pictures have taken so far; hidden once they're done.
func tell_backstage() -> void:
	if backstage == null or not is_instance_valid(backstage):
		return
	backstage.visible = not backstage_plan.is_empty()
	if backstage_plan.is_empty():
		backstage.text = ""
		return
	var total := maxi(int(backstage_plan["total"]), int(backstage_plan["done"]) + 1)
	var done := int(backstage_plan["done"])
	var doing := _typing_text().strip_edges()
	var far := "picture %d of about %d" % [mini(done + 1, total), total]
	var left := ""
	if done > 0 and int(backstage_plan["since"]) > 0:
		var each := (Time.get_ticks_msec() - int(backstage_plan["since"])) / 1000.0 / done
		var minutes := roundi(each * (total - done) / 60.0)
		left = " · about %s to go" % ("a minute" if minutes <= 1 else "%d minutes" % minutes)
	var waiting := " Close the bar waits for them." if leave_requested.call() else ""
	backstage.text = "Backstage, while the GPU's free between nights: %s (%s%s).%s" % [doing.trim_suffix("...").trim_suffix(".") if doing != "" else "the make-up artist's at work", far, left, waiting]


# --- Their moods (a face of their own in each TV mood, made after closing) ------------------------
# PLAN.md: a face of their own is redrawn in each TV mood (captions.gd REACTIONS) from its calm
# picture (ai/portrait_maker.gd redraw), one seed each (a second, up to MOOD_SEEDS, if it scores badly), the best kept with the
# bar (portrait_<tag>_<seed>_<mood>.png, the face's "moods") and read into Art.own as
# reaction/<own key>_<mood> (own_moods), so PeopleArt.portrait(look, key, mood) and the TV boxes
# find it. A mood that failed, or scored worse than MOOD_CLEAN_ENOUGH, has the calm face standing in
# (noted with why) and is tried again another night. A recast's a new key: its moods start again.

## The moods a face of their own hasn't got yet (all of REACTIONS for a new one), but for those
## given up on (tried MOOD_NIGHTS nights, scoring badly: the calm face stands in for good).
func moods_wanting(face: Dictionary) -> Array:
	var got: Dictionary = face.get("moods", {}) if face.get("moods", {}) is Dictionary else {}
	var tries: Dictionary = face.get("mood_tries", {}) if face.get("mood_tries", {}) is Dictionary else {}
	var wanting := []
	for mood in Captions.REACTIONS.keys():
		if not got.has(mood) and int(tries.get(mood, 0)) < MOOD_NIGHTS:
			wanting.append(mood)
	return wanting


## Who's got a face of their own still without some of its moods: the owner first, then the
## regulars (as the setting allows). [{"person", "tag", "owner": bool}]. A face without its model's
## picture (nothing to redraw from) is left out, and noted once.
func faces_wanting_moods() -> Array:
	var setting := str(night.ai.settings.get("faces", "owner_and_regulars"))
	if setting == "off" or not Hooks.own_moods:
		return []
	var out: Array = []
	var people: Array = [{"person": night.owner, "tag": "owner", "owner": true}]
	if setting == "owner_and_regulars":
		for each in regulars.call():
			people.append({"person": each, "tag": face_tag(each), "owner": false})
	for each in people:
		var face = (each["person"] as Dictionary).get("face", {})
		if not face is Dictionary or str(face.get("key", "")) == "" or moods_wanting(face).is_empty():
			continue
		if str(face.get("picture", "")) == "":
			if not own_missing.has(str(face["key"]) + "|picture"):
				own_missing[str(face["key"]) + "|picture"] = true
				DebugLog.say("Faces", "%s's own face has no picture of the model's to redraw: no moods (the calm face stands in)" % str(each["person"].get("name", "?")))
			continue
		out.append(each)
	return out


## The moods of up to MOODS_A_GAP of these (the rest next time). After maker.open(). What
## happened, for the stats: {"people": made for, "kept", "stood_in" (moods), "left" (people still
## to do), "names": ["Kim Mi-ra 7", "Lee Jun 5 (2 the calm face's)"]}.
func make_moods(people: Array) -> Dictionary:
	var story := {"people": 0, "kept": 0, "stood_in": 0, "left": maxi(0, people.size() - MOODS_A_GAP), "names": []}
	for each in people.slice(0, MOODS_A_GAP):
		if closed.call() or maker == null or put_off or maker.ended != "":
			break
		var got := await make_moods_for(each["person"], str(each["tag"]), bool(each["owner"]))
		story["people"] = int(story["people"]) + 1
		story["kept"] = int(story["kept"]) + int(got["kept"])
		story["stood_in"] = int(story["stood_in"]) + int(got["stood_in"])
		story["given_up"] = int(story.get("given_up", 0)) + int(got["given_up"])
		story["names"].append("%s %d%s" % [str(each["person"].get("name", "?")), int(got["kept"]), (" (%d the calm face's)" % int(got["stood_in"])) if int(got["stood_in"]) > 0 else ""])
	_say_typing("")
	if put_off or (maker != null and maker.ended != ""):
		story["left"] = people.size() - int(story["people"])
	if int(story["left"]) > 0:
		DebugLog.say("Faces", "moods: %d more %s next time" % [int(story["left"]), "face" if int(story["left"]) == 1 else "faces"])
	return story


## One person's moods still wanted, redrawn from their calm picture: each mood's best seed kept
## (if it's clean enough), the rest the calm face's for now. {"kept", "stood_in"}.
func make_moods_for(person: Dictionary, tag: String, is_owner: bool) -> Dictionary:
	var who := str(person.get("name", "someone"))
	var face: Dictionary = person["face"]
	var key := str(face["key"])
	var wanted := moods_wanting(face)
	var id := str(Game.bar.get("id", ""))
	_say_typing("The make-up artist's doing %s's faces for the TV..." % who)
	shoot_who = who
	tell_backstage()
	DebugLog.say("Faces", "%s's moods (%s): redrawn from their calm picture" % [who, ", ".join(PackedStringArray(wanted))])
	var calm := SaveStore.load_picture(id, str(face.get("picture", "")))
	var most: float = MOOD_CLEAN_ENOUGH if is_nan(Hooks.mood_clean_enough) else Hooks.mood_clean_enough
	var made: Dictionary = await maker.redraw(calm.get_image() if calm != null else null, tag, bool(person.get("look", {}).get("glasses", false)), wanted, MOOD_SEEDS, casting_seed(), most)
	if closed.call():
		return {"kept": 0, "stood_in": wanted.size(), "given_up": 0}
	var moods: Dictionary = (face.get("moods", {}) as Dictionary).duplicate() if face.get("moods", {}) is Dictionary else {}
	var got := {"kept": 0, "stood_in": 0, "given_up": 0}
	var tries: Dictionary = (face.get("mood_tries", {}) as Dictionary).duplicate() if face.get("mood_tries", {}) is Dictionary else {}
	for mood in wanted:
		var pick: Dictionary = made.get(mood, {})
		if pick.is_empty() and put_off:  # (not reached before the PD put the rest off: still wanted, nothing counted)
			DebugLog.say("Faces", "%s, %s: put off to another time" % [who, mood])
			continue
		if pick.is_empty() and maker != null and maker.ended != "":  # (not reached before the shoot ended: still wanted, nothing counted)
			DebugLog.say("Faces", "%s, %s: not reached, the shoot ended: tried again next night" % [who, mood])
			continue
		var why := ""
		if pick.is_empty():
			why = "nothing could be tried (%s)" % (maker.last_error if maker != null else "?")
		elif pick.has("failed"):
			why = "no picture came out (%s)" % str(pick["failed"])
		elif float(pick["score"]) > most:
			why = "the best scored %.3f, over %.2f (another face, perhaps)" % [float(pick["score"]), most]
		var file := "portrait_%s_%d_%s.png" % [tag, int(face.get("seed", 0)), mood]
		if why == "":
			var layer: Image = pick["split"]["layer"]
			if SaveStore.save_picture(id, file, layer) != OK:
				why = "couldn't keep it with the bar"
			else:
				Art.own["reaction/%s_%s" % [key, mood]] = ImageTexture.create_from_image(layer)
				moods[mood] = {"file": file, "seed": int(pick["seed"]), "score": snappedf(float(pick["score"]), 0.001)}
				got["kept"] = int(got["kept"]) + 1
				DebugLog.say("Faces", "%s, %s: seed %d kept (score %.3f)" % [who, mood, int(pick["seed"]), float(pick["score"])])
				continue
		got["stood_in"] = int(got["stood_in"]) + 1
		if why.begins_with("the best scored"):  # (scored badly: counted against the face; nothing coming out isn't)
			tries[mood] = int(tries.get(mood, 0)) + 1
		if int(tries.get(mood, 0)) >= MOOD_NIGHTS:
			got["given_up"] = int(got["given_up"]) + 1
			DebugLog.say("Faces", "%s, %s: the calm face stands in for good, %d nights scoring badly: %s" % [who, mood, int(tries[mood]), why])
		else:
			DebugLog.say("Faces", "%s, %s: the calm face stands in, tried again another night: %s" % [who, mood, why])
	face["moods"] = moods
	if not tries.is_empty():
		face["mood_tries"] = tries
	if is_owner and Game.bar.get("owner", {}) is Dictionary:
		Game.bar["owner"]["face"] = face.duplicate(true)  # (the bar's copy of the owner)
	PeopleArt.forget_moods(key)  # (any mood looked up before it was made: null, kept)
	Game.save()
	return got


## A face of their own's moods (person["face"]["moods"]) read from the bar's pictures into
## Art.own (as reaction/<key>_<mood>), the ones not there yet; a missing picture noted once (the
## calm face stands in for it).
func own_moods(person: Dictionary, face: Dictionary, key: String) -> void:
	var moods = face.get("moods", {})
	if not moods is Dictionary:
		return
	var read := 0
	for mood in moods:
		var art_id := "reaction/%s_%s" % [key, mood]
		if Art.own.has(art_id) or own_missing.has(art_id):
			continue
		var layer := SaveStore.load_picture(str(Game.bar.get("id", "")), str(moods[mood].get("file", "")))
		if layer == null:
			own_missing[art_id] = true
			DebugLog.say("Faces", "%s's own %s face (%s) isn't with the bar: the calm face stands in" % [str(person.get("name", "?")), mood, moods[mood].get("file", "?")])
			continue
		Art.own[art_id] = layer
		read += 1
	if read > 0:
		PeopleArt.forget_moods(key)
		DebugLog.say("Faces", "%s's own moods read in: %d" % [str(person.get("name", "?")), read])


# --- Recasting a regular's face (3am: the summary page's 📷 button) -------------------------------
# The PD picks a regular, three new casting photos are taken (ComfyUI started for it, and stopped
# when they're done), and they click one to use it (by "pd"), or keep the face they have. Only
# while the GPU's free: the night's written up, and before the next one opens.

## Whether the PD can recast now: the setting, not offline, regulars, and not the crew's night.
func can_recast() -> bool:
	return why_no_faces(true) == "" and not (regulars.call() as Array).is_empty() and Game.autoplay == null


func update_recast_button() -> void:
	if recast_button != null:
		recast_button.visible = night_written.call() and can_recast()


## The 📷 button: the recasting screen over the summary.
func open_recast() -> void:
	if recast != null or three_am.call().writing_up or not can_recast():
		return
	recast = RecastScreen.new()
	host.add_child(recast)
	recast.open((regulars.call() as Array).map(func(each): return {"id": str(each["id"]), "name": str(each.get("name", "?")), "texture": face_texture(each),
		"own": own_face(each) != ""}))
	recast.chosen.connect(recast_regular)
	recast.face_picked.connect(recast_pick)
	recast.finished.connect(close_recast)
	recast_story = {"shot": 0, "picked": []}
	DebugLog.say("Faces", "the PD opens the recasting")


## Someone's face as it is now: their own, or the library's (as the scene's _give_portrait picks it).
func face_texture(person: Dictionary) -> Texture2D:
	var own := own_face(person)
	if own != "":
		return PeopleArt.portrait(person.get("look", {}), own)
	var picked := PortraitRules.pick(str(person.get("gender", "")), person.get("look", {}), library_portraits.call(), int(person.get("age", 0)))
	return PeopleArt.portrait(person.get("look", {}), str(picked["key"]))


## The PD picks whose face to recast: three new photos of them.
func recast_regular(id: String) -> void:
	var person: Dictionary = regular.call(id)
	if recast_shooting or person.is_empty() or recast == null:
		return
	recast_shooting = true
	recast_id = id
	recast_photos = []
	var who := str(person.get("name", "?"))
	recast.show_state({"status": "shooting", "who": who})
	DebugLog.say("Faces", "the PD recasts %s's face" % who)
	var problem := ""
	if maker == null:
		var let_go: bool = await let_ai_go.call()
		DebugLog.say("Faces", "Ollama let go of the model" if let_go else "Ollama didn't let go of the model (it may not have had it loaded)")
		if recast == null:
			recast_shooting = false
			return
		maker = PortraitMaker.new()
		host.add_child(maker)
		problem = await maker.open()
		maker.counts.merge(night.ai.last_let_go, true)  # (whether Ollama really let go of the GPU first: ai.gd let_go)
		maker.counts.merge(titles_wait.call(), true)
	var photos: Array = []
	if problem == "" and maker != null:
		var look: Dictionary = person.get("look", {})
		var prompt := casting_prompt(person, look)
		DebugLog.say("Faces", "%s's casting photos: %s" % [who, prompt])
		photos = await maker.make(prompt, face_tag(person), 3, casting_seed(), PortraitRules.split_name(face_tag(person), look))
		recast_story["shot"] = int(recast_story.get("shot", 0)) + 1
	recast_shooting = false
	if recast == null or not is_instance_valid(recast):
		return
	recast_photos = photos
	if photos.is_empty():
		var why := problem if problem != "" else "every picture failed (%s)" % (maker.last_error if maker != null else "?")
		DebugLog.say("Faces", "no photos of %s to recast with: %s" % [who, why])
		recast.show_state({"status": "none", "who": who, "why": why})
		return
	show_recast(person, -1)


func show_recast(person: Dictionary, pick: int) -> void:
	var faces: Array = []
	for photo in recast_photos:
		faces.append({"texture": PeopleArt.paint_portrait(person.get("look", {}), photo["split"]["layer"]), "score": float(photo["score"])})
	recast.show_state({"status": "ready", "who": str(person.get("name", "?")), "faces": faces, "pick": pick, "now": face_texture(person)})


## The PD clicks one of the three: it's their face now.
func recast_pick(k: int) -> void:
	var person: Dictionary = regular.call(recast_id)
	if person.is_empty() or k < 0 or k >= recast_photos.size() or recast_shooting:
		return
	var face := keep_face(face_tag(person), recast_photos[k], "pd")
	if face.is_empty():
		DebugLog.say("Faces", "couldn't keep %s's new face with the bar" % person.get("name", "?"))
		return
	person["face"] = face
	Game.save()
	(recast_story["picked"] as Array).append(str(person.get("name", "?")))
	DebugLog.say("Faces", "%s's face: seed %d (score %.3f), picked by the PD" % [person.get("name", "?"), int(face["seed"]), float(face["score"])])
	show_recast(person, k)
	recast.update_regular(recast_id, face_texture(person))


## Done recasting: ComfyUI stopped (if it was ours), and what the PD did for the next night's stats.
func close_recast() -> void:
	recast = null
	while recast_shooting:
		await host.get_tree().process_frame
	if maker != null:
		await maker.close()
		if maker != null:
			recast_story.merge(maker.counts, true)
			maker.queue_free()
			maker = null
	if int(recast_story.get("shot", 0)) > 0:
		night.before_night["faces_recast"] = recast_story.duplicate(true)
	DebugLog.say("Faces", "the PD's done recasting: %d rounds of photos, %d %s" % [int(recast_story.get("shot", 0)), (recast_story.get("picked", []) as Array).size(),
		"new face" if (recast_story.get("picked", []) as Array).size() == 1 else "new faces"])
