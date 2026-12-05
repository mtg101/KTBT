extends RefCounted
## Every test hook in one place: switches the tests set to make the game quick, repeatable and
## quiet, and keep it off the real saves and logs. The game reads them (as Hooks.<name>) but
## never sets them; in a normal run they're all at their defaults, so it plays as it should.
##
## Tests call for_tests() before each test (it puts every hook into a known test state, so
## nothing one suite sets can leak into the next) and restore() after (back to the defaults).
## See tests/bar_test.gd.

const Ai = preload("res://scripts/ai/ai.gd")
const AiSettings = preload("res://scripts/ai/ai_settings.gd")
const CannedAi = preload("res://scripts/ai/canned_ai.gd")
const SaveStore = preload("res://scripts/save/save_store.gd")
const NightStats = preload("res://scripts/bar/night_stats.gd")
const Menu = preload("res://scripts/rules/menu.gd")
const DebugLog = preload("res://scripts/debug_log.gd")
const Settings = preload("res://scripts/settings.gd")

# --- Time and chance ----------------------------------------------------------------------
## >= 0 scales every pause and the clock (0.01 runs a visit in a blink).
static var pause_scale_override := -1.0
## != 0 makes every run pick the same moments, customers and orders.
static var random_seed := 0
## false stops the night clock: no customers arrive by themselves and the night never ends
## (tests then bring people in themselves). The stove keeps cooking either way.
static var run_clock := true

# --- Customers ------------------------------------------------------------------------------
## >= 0 gives everyone that stay (game minutes).
static var stay_minutes_override := -1
## "chatty", "quiet" or "owner": everyone's mood for company.
static var company_override := ""
## >= 0 replaces the chance customers chat to each other.
static var chat_chance_override := -1.0
## A gender for every new customer instead of the game's roll ("non-binary").
static var gender_override := ""
## false: nobody walks past in the street.
static var strollers := true
## true offers a new bar every colour and shape (so a scripted look always fits).
static var offer_every_look := false
## false keeps the cat where it is (tests move it themselves).
static var cat_wanders := true
## false: the next new customer isn't invented ahead, while the owner's free, but when they
## arrive (as before: tests that script exact AI replies would have them used up early).
static var prepare_customers := true
## false: someone new waits for the owner's chat to finish before they're greeted (as before 5 Dec), not
## greeted alongside it (off in tests, whose scripted AI replies would be used out of order).
static var greet_alongside := true
## Rain gear for every customer coming and going in the rain or snow, instead of the dice
## (Looks.rain_gear: {"umbrella": false} runs for it). {}: the dice.
static var rain_gear := {}

# --- Things that would use up scripted AI replies -------------------------------------------
## false: a new (or older) bar gets no founding regulars.
static var founding_regulars := true
## A new bar chooses its own menu (tests keep the classic one unless they say so).
static var bar_menus := true
## The roll for whether tonight's the night the menu changes (MenuChanges.due), once it's been
## long enough: -1 for the bar's own dice.
static var menu_change_roll := -1.0
## >= 0: a fixed roll for whether someone becomes a regular (1.0 never, 0.0 whenever possible).
static var regular_roll_override := -1.0
## false: nobody comes in with someone (Groups: a new customer now and then, close regulars).
static var groups := true
## >= 0: a fixed roll for whether a pair orders together (Groups.orders_together: 0.0 always, 1.0 never).
static var order_together_roll := -1.0
## false: no after-visit memory (the game's own verdict is used).
static var memories := true
## true: write-in plant cards can be played in offline mode (where they're greyed out, since the
## canned lines can't answer what's written), so the tests can play them.
static var write_ins_offline := false
## >= 0: a fixed roll for when the owner asks about someone's card later (0: half an hour on, 1: an hour).
static var recall_roll := -1.0
## false: no "was that a big moment?" after a spell of talk.
static var reactions := true
## false: the game writes the 3am diary itself.
static var diaries := true
## false: no "Previously on…" (or series opener) when a bar opens.
static var recaps := true
## Whether the AI names the show's niece or nephew and its channels (off: the game's own names,
## without asking, so tests' scripted replies go where they're meant).
static var channels := true
## Pictures (Images) the portrait maker (ai/portrait_maker.gd) hands back instead of asking
## ComfyUI, in turn, even offline: [] for ComfyUI itself (and none offline).
static var fake_comfy: Array = []
## With fake_comfy: the calm picture's upload refused (ai/portrait_maker.gd redraw).
static var fake_upload_refused := false
## The AI voices (sound/spoken.gd) without MOSS: each line made at once, silent, this many
## seconds long; -1 for MOSS itself (and none headless).
static var fake_voice := -1.0
## false: the voices' service (MOSS) never started (sound/spoken.gd), whatever the display: the
## tests' (4 Dec: GitHub's runner has a display, so "never headless" didn't keep its tests from
## looking for it).
static var voice_service := true
## How cleanly a regular's best casting photo must split to be their face (NAN: the rule's,
## rules/portraits.gd CLEAN_ENOUGH): tests set INF (any) or -INF (none).
static var clean_enough := NAN
## false: no TV moods made for faces of their own after closing (visit.gd _make_moods); the tests
## that want them say so.
static var own_moods := true
## How well a mood's best seed must score to be kept (NAN: visit.gd MOOD_CLEAN_ENOUGH): tests set
## INF (any) or -INF (none).
static var mood_clean_enough := NAN
## Every sound made in code, as if none had its file (sound/sound_files.gd): the made-ahead
## tunes' tests.
static var no_sound_files := false
## What the window says about being in front (Game._window_in_front, only noted): -1 asks the
## window, 0 says behind, 1 in front. The tests of a window that says wrong.
static var window_front := -1
## The display's name at launch instead of DisplayServer's ("Windows": a launch with a window, in
## the tests, which are headless).
static var display_name := ""
## The test's pictures' splits, kept for the whole run (ai/portrait_maker.gd _split): never cleared
## between tests, since the same picture always splits the same. Only used with fake_comfy.
static var kept_splits := {}
## false: last night's episode titles come from the game's templates (Story.stitched_titles), not the AI.
static var titles := true
## false: 3am's posts have the game's own words (Socials.stitched_words), not the AI's.
static var socials := true
## false: 3am's viewer comments have the game's own words (Viewers.stitched_words), not the AI's.
static var viewers := true
## false: the viewers' requests in the night have the game's own words (rules/leads.gd), not the AI's.
static var request_words := true
## false: the TV captions are only the game's own words, none written ahead by the AI (bar/caption_words.gd).
static var caption_words := true
## false: tonight's weather never turns on its own (bar/weather_turns.gd), so a test's weather stays put.
static var weather_turns := true
## >= 0: a fixed roll for whether the writers' "Previously on…" ends on a post or comment
## (Story.online_pick: 0.0 whenever there's one, 1.0 never); -1 for the bar's own dice.
static var online_roll := -1.0
## >= 0: how many seconds the 3am choice of tonight's cut waits (ui/cut_choice.gd), unscaled
## by pause_scale_override (a test that clicks it holds it open).
static var cut_seconds := -1.0
## >= 0: the 3am next-episode teaser's time scale (ui/next_time_screen.gd), unscaled by
## pause_scale_override (a test that watches it play).
static var next_time_scale := -1.0

# --- On screen ---------------------------------------------------------------------------------
## false: no speech bubbles.
static var bubbles := true
## false: no TV captions.
static var captions := true
## false: every caption shows, however close together, and every time.
static var caption_pacing := true

# --- Files -----------------------------------------------------------------------------------
## false: don't print where each night's transcript and stats went (tests: less noise).
static var print_paths := true
## Where night transcripts go: "" for the default (logs/transcripts/ in the project folder
## when running from the editor, or the user data folder otherwise).
static var transcript_folder := ""
## The day of the year a bar's first night falls on (-1: today's date, for a new bar). Tests fix
## it, so tonight's season, and so the weather, are the same whenever they run.
static var first_date := -1


## The test state, before every test: quick, repeatable, quiet, offline (the canned AI with
## nothing scripted), and every extra AI call off (tests turn on what they test). Saves, night
## logs and transcripts go to the test's own folders.
static func for_tests(saves: String, stats: String, transcripts: String) -> void:
	restore()
	pause_scale_override = 0.01
	random_seed = 1234
	first_date = 318  # 15 November: late autumn
	strollers = false  # (on, the squeezed time sent someone walking past nearly every frame: most of a scene test's time; the street's tests turn them on)
	offer_every_look = true
	founding_regulars = false
	bar_menus = false
	prepare_customers = false
	greet_alongside = false
	regular_roll_override = 1.0  # nobody becomes a regular unless a test says so
	memories = false
	groups = false
	reactions = false
	diaries = false
	recaps = false
	channels = false
	fake_comfy = []
	fake_upload_refused = false
	fake_voice = -1.0
	voice_service = false  # (the voices' service never started in a test)
	clean_enough = NAN
	own_moods = false
	mood_clean_enough = NAN
	no_sound_files = false
	window_front = -1
	display_name = ""
	titles = false
	socials = false
	viewers = false
	request_words = false
	caption_words = false
	weather_turns = false
	online_roll = 1.0  # no post or comment in the writers' recap unless a test says so
	cut_seconds = -1.0
	next_time_scale = -1.0
	bubbles = false
	caption_pacing = false  # (pacing has its own rule tests)
	transcript_folder = transcripts
	DebugLog.folder = "user://test_debug/"
	print_paths = false
	SaveStore.folder = saves
	NightStats.folder = stats
	AiSettings.override = {"backend": "canned", "faces": "owner"}  # (a test of the regulars' faces asks for them)
	CannedAi.scripted = []
	Ai.simulate_unreachable = false
	Ai.canned_think_seconds = 0.0
	Ambience.make_sound = false
	Settings.path = "user://test_settings.cfg"
	LoadingScreen.on_air_hold = 0.0  # (no second's wait each time a bar opens)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Settings.path))  # (each test from a first launch's settings)
	Settings.counts = {}


## Everything back to how the game runs normally.
static func restore() -> void:
	Menu.use([])  # (the classic menu)
	pause_scale_override = -1.0
	random_seed = 0
	run_clock = true
	stay_minutes_override = -1
	first_date = -1
	company_override = ""
	chat_chance_override = -1.0
	gender_override = ""
	strollers = true
	offer_every_look = false
	cat_wanders = true
	rain_gear = {}
	prepare_customers = true
	greet_alongside = true
	founding_regulars = true
	groups = true
	order_together_roll = -1.0
	bar_menus = true
	menu_change_roll = -1.0
	regular_roll_override = -1.0
	memories = true
	reactions = true
	write_ins_offline = false
	recall_roll = -1.0
	diaries = true
	recaps = true
	channels = true
	fake_comfy = []
	fake_upload_refused = false
	fake_voice = -1.0
	voice_service = true
	clean_enough = NAN
	own_moods = true
	mood_clean_enough = NAN
	no_sound_files = false
	window_front = -1
	display_name = ""
	titles = true
	socials = true
	viewers = true
	request_words = true
	caption_words = true
	weather_turns = true
	online_roll = -1.0
	cut_seconds = -1.0
	next_time_scale = -1.0
	bubbles = true
	captions = true
	caption_pacing = true
	transcript_folder = ""
	DebugLog.folder = ""
	print_paths = true
	SaveStore.folder = "user://saves/"
	NightStats.folder = ""
	AiSettings.override = {}
	CannedAi.scripted = []
	Ai.simulate_unreachable = false
	Ai.canned_think_seconds = 0.0
	Ambience.make_sound = true
	Settings.path = "user://settings.cfg"
	Settings.counts = {}
	LoadingScreen.on_air_hold = 1.0
