extends RefCounted
## After the show, at 3am (Stage 3 of the instant replays: docs/mockups/replay-tropes.html, 7 and 8):
## once the end card's had its time, the NG outtakes (NG 모음: tonight's lines the AI wrote and the
## checks threw out, rules/outtakes.gd, on ui/ng_screen.gd), then the cookie (쿠키 영상: the night's
## last few seconds of frames, played by bar/replays.gd). Both over the summary while the owner
## writes the diary under them; each plays itself, Skip ▸ ends it. The outtakes are kept as they're
## turned down (night.stats.outtakes "kept": NightStats.record_rejected); counted, logged, in the
## transcript.

const Night = preload("res://scripts/bar/night.gd")
const Outtakes = preload("res://scripts/rules/outtakes.gd")
const NgScreen = preload("res://scripts/ui/ng_screen.gd")
const Keepsakes = preload("res://scripts/rules/keepsakes.gd")
const Names = preload("res://scripts/rules/names.gd")
const NightRules = preload("res://scripts/rules/night_rules.gd")
const DebugLog = preload("res://scripts/debug_log.gd")

var night: Night
var screen: NgScreen  # the NG reel, while it's up

# The scene's live state and doings (Callables, as the other parts have them).
var screens: Control  # where the 3am screens go up (the whole window)
var is_closed: Callable  # () -> bool: the bar's gone
var scaled: Callable = func(seconds: float) -> float: return seconds  # (seconds) -> float: a pause, as the tests scale it
var screen_speed: Callable = func() -> float: return 1.0  # () -> float: the crew's speed through the TV screens
var sting: Callable  # (sound): a sound over the screens
var narrate: Callable  # (text): a line in the transcript
var cookie: Callable  # () -> bool (awaited): the cookie played (bar/replays.gd play_cookie), false if none


## 3am, the end card up: once it's had its time, the NG reel, then the cookie.
func after_end_card() -> void:
	await screens.get_tree().create_timer(scaled.call(Keepsakes.END_CARD_SECONDS)).timeout
	if is_closed.call():
		return
	await play_ng()
	if is_closed.call():
		return
	await cookie.call()


## Tonight's outtakes (Outtakes.pick of those kept), one at a time: none kept, none shown (counted).
func play_ng() -> void:
	var picked := Outtakes.pick(night.stats.outtakes.get("kept", []))
	if picked.is_empty():
		night.stats.outtakes["none"] = 1
		DebugLog.say("Outtakes", "3am: no NG reel (none of tonight's turned-down lines were bloopers)")
		return
	var takes := picked.map(func(take): return {"who": _shown(str(take["who"])), "line": str(take["line"]), "why": str(take["why"]),
		"when": NightRules.clock_text(int(take["at"]))})
	screen = NgScreen.new()
	screen.time_scale = scaled.call(1.0) / maxf(float(screen_speed.call()), 0.01)
	screen.sting = sting
	screen.setup(takes)
	screens.add_child(screen)
	sting.call("tv_trombone")
	DebugLog.say("Outtakes", "3am: the NG reel, %d of %d kept: %s" % [takes.size(), (night.stats.outtakes.get("kept", []) as Array).size(),
		" · ".join(PackedStringArray(picked.map(func(take): return "%s «%s» (%s)" % [take["who"], take["line"], take["why"]])))])
	narrate.call("NG 모음: tonight's outtakes. " + " ".join(PackedStringArray(takes.map(func(take): return "%s: «%s» (cut: %s)." % [take["who"], take["line"], take["why"]]))))
	var skipped: bool = await screen.finished
	screen = null
	night.stats.outtakes["shown"] = takes.size()
	if skipped:
		night.stats.outtakes["skipped"] = 1


## Someone as the screen names them: the owner, or their given name.
func _shown(who: String) -> String:
	if not night.owner.is_empty() and who == str(night.owner.get("name", "")):
		return "the owner"
	return Names.given_name(who)
