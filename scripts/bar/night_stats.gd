extends RefCounted
## Debug stats for one night, for testing and tuning: who came, how much talking there was
## (owner and customer chats), how long people waited, and how the AI did. The visit scene
## counts things as they happen; this shows them in the stats panel and, when the night
## ends (or the bar's closed partway through), writes them to a log file in stats/ in the
## user data folder, one per night, to compare runs.

const FaveTropes = preload("res://scripts/rules/fave_tropes.gd")
const Text = preload("res://scripts/rules/text.gd")
const Outtakes = preload("res://scripts/rules/outtakes.gd")
const Talk = preload("res://scripts/rules/talk.gd")
const Glossary = preload("res://scripts/rules/glossary.gd")
const PeopleArt = preload("res://scripts/ui/people_art.gd")
const NightRules = preload("res://scripts/rules/night_rules.gd")
const Menu = preload("res://scripts/rules/menu.gd")
const Captions = preload("res://scripts/rules/captions.gd")
const PortraitMaker = preload("res://scripts/ai/portrait_maker.gd")
const TonightSoFar = preload("res://scripts/rules/tonight_so_far.gd")
const DebugLog = preload("res://scripts/debug_log.gd")
const Watchdog = preload("res://scripts/watchdog.gd")
const Leads = preload("res://scripts/rules/leads.gd")

## Where the logs go: "" for the default (the project's logs/stats/ when playing from the
## editor, beside the transcripts, so a night's log can be read and checked; otherwise stats/
## in the user data folder). Tests point this at their own folder.
static var folder := ""


static func logs_folder() -> String:
	if folder != "":
		return folder
	return "res://logs/stats/" if OS.has_feature("editor") else "user://stats/"

## Every night event, counted by kind (so a new kind of event is always counted, even
## before it has a stat of its own).
var event_counts := {}

# People
var who := {}  # gender ("woman", "man", "non-binary") -> how many came in
var ages := {}  # age range ("20s"...) -> how many
var company_mix := {}  # mood for company ("chatty", "quiet", "owner") -> how many
var tipsy := 0  # customers who had enough to sway
## The night as a story: how it opened (how long the loading screen took, the recap's style
## and who wrote it: "ai" or "game") and the diary (its stamp, and who wrote it).
var story := {}
## The art: which of the game's pieces were drawn from images, which in code, and which images
## wouldn't load (Art.summary(): {"images", "drawn", "broken"}, each a list of keys).
var art := {}
var gestures := {}  # gestures, by kind: customers' "drink" (a glass raised), "eat" (mouthfuls) (visit.gd _gestures); the owner's "pour", "carry", "cook", "wave"
var card_turns := 0  # someone a card had just happened to, turned to first (before a greeting or a chat)
var worn_let_through := 0  # lines let through with a worn-out phrase, rather than a chat given up
var poses := 0  # big moments shown in someone's pose (people_view.gd pose)
## Portraits in people's hovers (visit.gd _give_portrait): "own" (a face made for them, kept with the
## bar: ai/portrait_maker.gd), "matched" (the library's for their look), "fallback" (the
## nearest the library had), "none" (no portrait), one each per person; "seen": hovers opened with one;
## "card_customer", "card_owner", "card_cat": their hover cards opened (person_card_opened);
## the cat's: "cat_face" (its coat's portrait) or "cat_none", and "cat_seen" (its hover opened with it).
var portraits := {}
## Faces on the captions (captions_on_screen.gd, ui/face_sticker.gd): "beside" (slapped onto a
## caption over the stage) and "zoom" (the caption and its face over the whole window); their
## faces, "mood" (the caption's own face), "calm" (the plain one, asked for), "stood_in" (the
## plain one, the mood's face missing), "cat" (the cat's one face); "none": a caption that wanted a face and had nobody's.
var stings := {}
## Tonight's sound cues (sound/ambience.gd cue, the cue table sound/cues.gd): "played" each
## sound -> how many times it was cued (heard or not), "muted" (cued but not heard: Sound or
## Effects off, or no audio device, as in autoplay), "ducked" (the tent and music dipped under
## it), "cut" (a lower-ranked one cut off), "delayed" (waited for its gap), "dropped" why ->
## how many ("busy": a bigger one playing, "repeat", "gap", "unknown"), "silent": events with
## no sound of their own (by kind in event_counts); "music": the tunes over the night's music
## (sound/music.gd counts: "over" tune -> times, "moods" mood -> times, "not_heard",
## "cut_short", "unknown"); "background": the window behind another and every sound quiet
## (Game.quiet_counts: "times", "seconds"); "voices": the babble (sound/babble.gd counts: "lines",
## "syllables", "cut", "on camera", "the wide shot", "murmured", "voices"); "spoken": the AI voices
## (sound/spoken.gd counts: "voiced", "seconds", "made", "made_ms", "waited", "waited_ms", "late",
## "failed", "start_ms", "speed" (the Voice speed), "first_ms" (till each line's first sound), "stalled" (a pause mid-line), "on camera", "the wide shot", "off camera", "off": why there were none).
var sound := {"music": {}, "voices": {}, "spoken": {}}
## The edit's clipart stuck to people on stage (rules/clipart.gd, ui/clipart_sticker.gd): each
## clipart -> how many captions it went on; "missing": one picked whose art wasn't there.
var clipart := {}
## 3am's keepsakes (rules/keepsakes.gd): "end_card" (whose moment, its mood and size, if one
## went up), "end_card_faceless" (a moment, but no face for it), "polaroids" (on the diary
## page), "faces_kept" (everyone's portrait kept with the entry).
var keepsakes := {}
## 3am's posts (rules/socials.gd, visit.gd _post_socials): "posts" (up round the diary page),
## "pictures" (real snapshots kept with them), "drawn" (a picture that wasn't taken, drawn),
## "text" (words alone), "dropped" (failing the check), "picked", "words_ai" / "words_game" (whose
## words: the AI's, or the game's own), "ai_turned_down" (the AI's words for a post failing the
## check, so the game's instead), "tags_from_words" (the AI's posts with hashtags in their words,
## taken out: Socials.validate_reply), "viewer_comments" (the viewers' comments shown: rules/viewers.gd,
## visit.gd _viewers_comment), "viewer_words_ai" / "viewer_words_game", "viewer_ai_turned_down",
## "viewer_dropped" (failing the check, not shown), "snapshots" (bar/snapshots.gd counts: asked, taken, failed, over, no_screen).
var socials := {}
## The recorder (bar/recorder.gd counts: frames, read-back, memory; with --recorder-bench, "bench").
var recorder := {}
## The instant replays (bar/replays.gd): played ("auto", "desk", "crew"), "triple", "skipped", "held_ms" (the night held,
## all told), and none: "no_frames", "busy", "waiting" (the button pressed before its minute), "small", "too_many", "too_soon".
var replays := {}
## The NG outtakes (bar/outtakes.gd): "kept" (tonight's turned-down lines that are bloopers, as
## they're turned down: rules/outtakes.gd take), "shown", "skipped", "none".
var outtakes := {}
var shared := {}  # Share ▸ (bar/share.gd): "replay", "clip" (pressed), "files" (saved), "no_picture" (no screen), "no_film", "failed"
var films := {}  # the videos (bar/films.gd): "cut", "no_frames", "let_go" (held too long), "kept" (with the bar), "kept_failed", "kept_sound" (its sound beside it), "kept_sound_failed"
## The ratings so far tonight (Ratings.score, before the luck: that's only known at 3am), kept
## up to date as things happen, and the last nights' ratings, for the panel's RATINGS section.
var ratings_so_far := {}
## Tonight's minute-by-minute ratings at 3am (bar/minute_line.gd counts): {"peak" (its minute),
## "peak_words", "points" (its part of the score), "bumps" (kind -> how many), "on_camera", "highest"}.
var minute_ratings := {}
## The autopilot PD's night, in an autoplay batch (Autopilot.counts): {} when a player's at the desk.
var autopilot := {}
## The crew running it (autoplay: visit.gd, "Let the crew run it"), tonight: {"from" (the menu or
## the command line), "nights", "night" ("night 3 of 10"), "took_over" (a time, if they took over
## part-way through), "stopped" (how, if they were), "handed_back" (when)}; {} when they weren't.
var crew_run := {}
## The transcript's toolbar tonight (transcript_view.gd): {"searches", "jumps", "talk", "events",
## "all" (the filter picked, each time), "catch_ups", "caught" (lines caught up on), "size" and
## "compact" (as it is: set as the night opens, then as it's changed)}.
var transcript_use := {}
var esc_menu := 0  # times the Esc menu was opened tonight
var settings := {}  # the Options changed tonight (settings.gd counts): setting's name -> times
## The top bar tonight (visit.gd _update_clock_label, _show_minutes): "moment", "graph" and "ratings"
## (times the hover cards were opened: the middle line's, the minute line's, the ratings'), "opened_the_show"
## (the 시청률 clicked, opening the side panel's The show), "icons" (each weather icon shown
## -> the weather's words: one a night, for now, till the weather can change in the night).
var top_bar := {}
## The PD's desk tonight (bar/pd_desk.gd: all on screen, never scrolled): "needs" (the most height
## it's needed, px), "room" (its panel's), "over" (times it didn't fit), and "hovers" (its hover
## cards opened: "card", "played", "pin", "bgm", "sfx").
var desk := {}
var quit_asked := {}  # quitting with the bar open (the window's ✕ or the menu's Quit game): "asked" and the answer ("close_up_first", "quit_after_tonight": the crew's, "quit_now", "kept_playing") -> times
var ratings_before: Array = []
var arrived := 0
var served := 0  # paid and left
var walked_past := 0  # gave up waiting for a stool
var closing_up := {}  # closing up early: "seated" (at the counter when Close the bar was pressed), "seconds" (real seconds until the tent was empty)
var peak_seated := 0
var prepared := 0  # new customers invented ahead, while the owner was free
var prepared_used := 0  # ...who came in
var prepared_stale := 0  # ...thrown away: too long waiting (another hour), or their name was taken by then
var quick_greetings := 0
var proper_greetings := 0
var greeted_alongside := 0  # greeted while the owner's voice was busy with someone else (not waiting for it)
var greet_waits: Array = []  # game minutes from arriving to the owner coming to greet them
var serve_waits: Array = []  # game minutes from arriving to their first drinks on the table (AI thinking included)
var queue_urgent: Array = []  # real seconds each urgent call to the AI (a newcomer's way in) waited for its turn (ai.gd _turn)
var queue_rest: Array = []  # ...and every other call
var owner_lines_each: Array = []  # for each customer who paid: lines in their chat with the owner

# Talk
var owner_lines := 0  # lines in owner–customer conversations (either of them speaking)
var chat_lines := 0  # lines in customer chats (owner joining in included)
var chats_started := 0
var chats_drawn_in := 0  # ...of them, a quiet customer drawn in by a chatty one (CounterChats.reserved)
var phrases := {}  # three-word turns of phrase said tonight -> how many lines (Text.phrases_in)
var _known_words := {}  # every word of the Korean the game knows (the menu among it): never part of a turn of phrase
const WORN_OUT := 3  # said in this many lines, a phrase is worn out: a line saying it again is sent back
var topics := {}  # what the game steered talk to: "owner: food", "chat: food_fight" -> how many spells
var owner_joins := 0
var customer_joins := 0
var free_turns := 0  # times the owner's voice was free (nobody to greet or settle up with)
var chat_chances := 0  # times a customer chat could have started (or carried on) when the owner was free
var chats_continued := 0  # spells that carried on a chat already going
var hints_given := {}  # hint kind (Talk.moment_kind: a menu id, "food", "pour"...) -> times given
var hints_taken := {}  # ...and how many of those lines seemed to take it up (rough: Talk.hint_taken)
var korean_words := {}  # word (Glossary: "Imo", "Soju", "Aigoo"...) -> times said
## How lines start, by what they are ("order": first orders; "owner": the owner's first proper
## word with someone) -> their first two words -> how many. To see how samey they are.
var openings := {"order": {}, "owner": {}}
var order_situations := 0  # first orders given a situation (Talk.order_moment and/or a craving)
var opener_situations := 0  # the owner's first proper words given a situation (Talk.opener_moment)
var wishes_ordered := 0  # a customer wished for something not on the table ("we should get soju"), and ordered it next (Talk.wished_for)
var sides_added := 0  # sides an order line asked for that the AI left out, added (Orders.add_mentioned_sides)
var unsaid_dropped := 0  # things in an order the line never asked for, taken off (Orders.drop_unsaid)
var dozed_off := 0  # nodded off face-down on the counter (rules/drinking.gd)
var drunk_calls := 0  # rang their ex from the counter, a few drinks in (rules/drinking.gd)
var piggybacks := 0  # one of a group carried home on another's back (bar/piggyback.gd)
var menu_opened := 0  # times the menu board was clicked open
var rituals := {}  # drinking rituals seen: tornado, kya, turned_away (and table games, as events)
## Out in the street and coming in: who walked by (alone, in twos, in threes), on phones,
## under which umbrellas, sharing one, running for it; customers under umbrellas or running in.
var street := {}
var cravings := 0  # ...of which with a craving (Talk.craving)
var specials: Array = []  # tonight's specials (menu ids)
var sold_out: Array = []  # what's run out tonight (menu ids)

# Regulars
var regular_pulls := {}  # name -> pull, for everyone on the books
var founding_regulars := 0
var regulars_in := 0  # regulars who came in (and paid) tonight
var became_regulars := 0
var faded_regulars := 0
var verdicts := {}  # how each visit went (the AI's verdict, or the game's if it couldn't)
var memories_failed := 0
## Regulars who remember (rules/moments.gd): "kept" (moments into their books), "offered" (picked
## for tonight's prompts), "by_meaning" (of those, picked with embeddings: Stage B), "called_back"
## (a line brought one back), "on_camera" (...on camera), "by_owner" (...said by the owner), "callback_by_meaning" (...its meaning close enough too:
## Moments.by_meaning), "not_by_meaning" (a shared word, but not close enough in meaning), "again" (the
## same as one kept, refreshed: Moments.same_as), "too_alike" (left out of tonight's picks as the same story), "embed_failed"
var moment_counts := {}
## Each callback judged by meaning (regulars_here.gd): {"score", "kept", "moment", "line"} (both shortened),
## for the batch's rollup to read the scores near the line (rules/batch_rollup.gd) and move it on.
var callback_scores: Array = []
var threads := {}  # something coming up a regular mentioned: "opened", "asked", "closed", "dropped", "turned_down" (the words didn't take it as one) (and "between": mentioned to another regular) -> times
var who_you_know := 0  # lines given who the speaker knows here (from their side) or what they've said about themselves
var pair_memories := {}
var closeness := {}
var groups := {}  # customers coming in together: kind (couple, colleagues...) -> pairs; "paid_" + how they paid -> pairs  # closeness paying off: "sat_by_a_friend", "waved_over", "saved_for_them", "together" -> times  # regulars remembering each other at closing: "saved", "failed" -> pairs
var facts_learned := {}  # a thing that sticks learned or changed (job, family...) -> times
var facts_heard := {}  # who heard them said: "the owner", "in a chat", "only them" -> times
var facts_reworded := 0  # of those, the same fact said again in other words (Memories.learn_fact): who'd heard it kept
var bonds := {}  # the bar's bonds by how close (bonds.gd LEVELS) -> how many, at the night's end
var friendlier_moments := 0  # two regulars on "eonni" (or oppa, hyung, nuna) terms

# TV captions
var captions := {}  # kind -> how many shown tonight
var captions_held_back := 0  # ones that would have come too soon after another
var caption_words := {}  # the captions' words: "written" (the AI's, ahead), "turned_down", "shown_ai", "shown_game" (bar/caption_words.gd)
var reactions_asked := 0  # times the AI was asked "was that a big moment?"
var reactions_shown := {}  # mood -> how many shown
var moments_from := {}  # "light", "deep" or "other" talk (its topic: Talk.LIGHT_TOPICS) -> the AI's mood for each big moment it made -> how many
var reactions_none := 0  # ...answered "nothing special"
var leads := {}  # the desk's leads tonight: kind -> how many came up, and "clicked" / "request_clicked" (rules/leads.gd)
var requests := {}  # the viewers' requests: "made", "followed", "let_go" (and "gone": of those, as whoever it was about went)
var moment_shots := {}  # how each big moment was shot: "camera" (on them), "wide" (on nobody), "b_cam" (caught on the B-cam)
var reaction_sizes := {}  # ...how big the AI called each moment ("1" to "5"), to tune the bar for a caption
var reactions_dropped := 0  # ...answered with something that failed the checks
var reactions_put_off := 0  # ...put off, because someone was waiting for the owner (asked once she's free)
var reactions_skipped := 0  # ...of those, never asked: too late by then, or a newer one came along

# Food
var ordered := {}  # menu id -> how many ordered
var first_orders := 0
var extra_orders := 0  # orders after the first
var dishes_cooked := 0
var food_waits: Array = []  # game minutes from ordering a cooked dish to it reaching the table

# How the game ran (record_frame; the errors, freezes and saves handed in by visit.gd)
## A frame over this is slow (counted); over HITCH_SECONDS, a hitch (noted as it happens).
const SLOW_FRAME_MS := 100.0
const HITCH_SECONDS := 1.0
## "frames", "seconds" (real time in them), "slow" (frames over SLOW_FRAME_MS), "worst_ms",
## "hitches", "peak_ram_mb" (the game's own memory: Performance's static memory), "peak_vram_mb";
## "errors" (error_notes.gd tonight(): {"count", "kept", "repeated"}), "freezes" and
## "longest_freeze" (watchdog.gd), "saves" (Game.save_counts: "ok", "failed", "longest_ms");
## "counts": what's alive, as the night opens and as it ends ({"open": {...}, "close": {...}}: count_alive).
var ran := {"frames": 0, "seconds": 0.0, "slow": 0, "worst_ms": 0.0, "hitches": 0, "peak_ram_mb": 0.0, "peak_vram_mb": 0.0,
	"errors": {}, "freezes": 0, "longest_freeze": 0.0, "saves": {}, "counts": {}}

# The AI
var ai_calls := 0
var ai_seconds: Array = []  # real seconds per call, retries included
var rejected := 0
var rejections := {}  # kind of problem -> how many times
## kind of problem -> the different reasons given, with what was being asked for and how
## often ("order: there's no food... (x3)"), for tuning prompts. Only in the log.
var rejection_reasons := {}
const REASONS_PER_KIND := 10
## A few of the rejected replies themselves, for each kind of problem: {kind: [{"for", "problem",
## "reply"}]}, so the logs show what the AI wrote, not just why it was turned down.
var rejected_replies := {}
const REPLIES_PER_KIND := 3
const REPLY_MOST := 600
var events: Array = []  # tonight's events (NightEvents.timeline), for the log
var pins_made := 0  # lines the PD pinned for the episode tonight...
var pins_dropped := 0  # ...a fourth dropping the oldest
var fave_tropes := {}  # the user's fave tropes heard in lines said (rules/fave_tropes.gd KINDS): kind -> lines
var pins_from_bubbles := 0  # ...of them (and unpins), clicked on a speech bubble rather than the transcript's 📌
var tags_lifted := 0  # name tags lifted clear of a neighbour's (people_view.gd keep_tags_apart: each time one goes from home to lifted)
var pinned: Array = []  # ...and the ones kept at the end: {"speaker", "text"}
var pin_bumps: Array = []  # ...each pin's bump on the minute line, by why it's worth keeping ("moment", "card", "camera", "ordinary": rules/pin_cut.gd)
var night_cut := {}  # how tonight went out at 3am: {"by" ("writers"/"pd"), "how", "points", "pins", "worth_keeping", "yours_would_be", "writers"}
var clips: Array = []  # tonight's clips, one a pin kept: {"speaker", "views", "why", "best"}
var next_time := {}  # the next-episode teaser at 3am (rules/next_time.gd): {"bait", "by", "switch", "clips", "line_by", "skipped", "words"}
var teaser_paid := {}  # last time's teaser paying off tonight: {"points", "words", "payoff_by"}
var edits_offered := 0  # big moments the PD could edit
var edits_made := {}  # "the AI's mood→the PD's" -> how many
var edits_missed := 0  # ... that went out because time ran out (nothing picked: was the popup missed?)
var edit_log: Array = []  # each edit offered: {"spins": [{"mood", "caption"}], "aired": the spin that went out (0: the AI's)}, for the log
var written: Array = []  # the PD's write-in cards: {"card", "text", "who", "what", "lines" (the replies, for the log)}
var written_tells := {}  # card -> the words that show a line took up what the PD wrote
var written_refused := 0  # write-ins the checks sent back
## Tonight's hand as it was dealt (see PdDesk.tick): "opening" (the cards), "later" ([card, at]),
## "situations" ([card, why]), "full" (deals skipped, the hand full), "empty" (the pack run out),
## "written_ahead", "rewritten", "played_ahead" (write-ins written ahead, rewritten, then played
## as written), "dates_sent", "dates_met" (blind dates set up, and turning up).
var hand := {"opening": [], "later": [], "situations": [], "full": 0, "empty": 0, "written_ahead": 0, "rewritten": 0, "played_ahead": 0,
	"dates_sent": 0, "dates_met": 0}
const WRITTEN_LINES := 4  # replies kept for each, for the log
var plant_watch := {}  # plant cards played: how many more lines (anyone's) to watch for it coming up
var plant_watch_for := {}  # ...a card played for someone: watched for as long as they're here (card -> their name)
var plant_mentions := {}  # ... and how many of them did (card: count)
const PLANT_WATCH_LINES := 12
var plant_later := {}  # card -> lines (anyone's) bringing it up TonightSoFar.LATER_MINUTES or more after it was played ("an hour on")
var so_far_prompts := 0  # prompts given "tonight so far" (TonightSoFar.text)
var card_stays: Array = []  # the owner staying with someone a card had just happened to: the exchanges had, each time
var recalls := {}  # card -> [asked about later, the owner's line bringing it up (by its words)]
var card_goodbyes := 0  # goodbyes told about their own card tonight
var dark_lines := 0  # lines said with the lights out (the power card)
var cards_waited := {}  # card -> times its moment or aftermath had to wait its turn behind another's (see CardSlots)
var cards_lost := {}  # card -> times it never came up: they left first, or too many were waiting
var camera_lines := 0  # lines said tonight (the owner's conversations and the chats)...
var camera_lines_on := 0  # ...and how many of them with whoever the PD's camera was following
var gave_up_by := {}  # what the AI was being asked for -> how many times it gave up
var calls_by := {}  # what the AI was being asked for -> how many times (the bar opening's too: menu, signatures, recap)
var gave_up := 0  # calls that never got a usable reply
var stale_redone := 0  # lines asked for again because things changed while the AI wrote them

# Time (real seconds)
var real_seconds := 0.0
var seated_seconds := 0.0  # people at the counter, added up over time (for the average)
var together_seconds := 0.0  # time with two or more at the counter (so they could chat)
var owner_trips := {}  # why the owner went over to someone's stool -> times (pour, serve, carry, settle, moment, talk)
var owner_stove_seconds := 0.0  # real seconds at the stove...
var owner_front_seconds := 0.0  # ...and out along the counter
var from_the_stove := 0  # times a customer was told the owner's talking to them from the stove
var voice_busy_seconds := 0.0  # the owner's voice was busy (an AI conversation task)
var waiting_on_voice_seconds := 0.0  # ...while someone was waiting for it (to be greeted, or to pay)


## One AI call: how long it took, what was wrong with any replies it rejected, and whether
## it got a usable reply in the end.
## purpose: what was being asked for ("order", "line"...).
## Counts a night event (see night_events.gd: this listens to them). The events themselves
## are kept too (events: the night's NightEvents.timeline), and saved in the night's log.
func record_event(kind: String, facts: Dictionary, _about: Variant = null, _spot: Vector2 = Vector2.ZERO) -> void:
	event_counts[kind] = int(event_counts.get(kind, 0)) + 1
	match kind:
		"plant_played":
			var card := str(facts.get("card", ""))
			plant_watch[card] = PLANT_WATCH_LINES
			plant_watch_for.erase(card)
			if str(facts.get("name", "")) != "":
				plant_watch_for[card] = str(facts["name"])
		"left":
			for card in plant_watch_for.keys():
				if plant_watch_for[card] == str(facts.get("name", "")):
					plant_watch_for.erase(card)
					if int(plant_watch.get(card, 0)) <= 0:
						plant_watch.erase(card)
		"ordered":
			if bool(facts.get("first", false)):
				first_orders += 1
			else:
				extra_orders += 1
			for id in facts.get("items", []):
				ordered[str(id)] = int(ordered.get(str(id), 0)) + 1
		"arrived":
			arrived += 1
		"walked_on":
			walked_past += 1
		"sat_down":
			peak_seated = maxi(peak_seated, int(facts.get("seated", 0)))
			for pair in [[who, "gender"], [ages, "age_range"], [company_mix, "company"]]:
				var value := str(facts.get(pair[1], ""))
				if value != "":
					pair[0][value] = int(pair[0].get(value, 0)) + 1
		"greeted":
			if bool(facts.get("quick", false)):
				quick_greetings += 1
			else:
				proper_greetings += 1
		"dish_served":
			dishes_cooked += 1
			food_waits.append(float(facts.get("wait", 0.0)))
		"paid":
			served += 1
		"chat_started":
			chats_started += 1
			if bool(facts.get("drawn_in", false)):
				chats_drawn_in += 1
		"chat_continued":
			chats_continued += 1
		"joined_chat":
			customer_joins += 1
		"owner_joined":
			owner_joins += 1
		"became_regular":
			became_regulars += 1
		"friendlier":
			friendlier_moments += 1
		"big_moment":
			var mood := str(facts.get("mood", ""))
			reactions_shown[mood] = int(reactions_shown.get(mood, 0)) + 1
			var shot := str(facts.get("shot", "wide"))
			moment_shots[shot] = int(moment_shots.get(shot, 0)) + 1
			var talk := "light" if str(facts.get("topic", "")) in Talk.LIGHT_TOPICS else ("deep" if str(facts.get("topic", "")) in Talk.DEEP_TOPICS else "other")
			var by_mood: Dictionary = moments_from.get(talk, {})
			by_mood[str(facts.get("ai_mood", mood))] = int(by_mood.get(str(facts.get("ai_mood", mood)), 0)) + 1
			moments_from[talk] = by_mood


## A line said with a hint in its direction (see Talk.moment_kind): counted, and whether
## the line seems to have taken it up (returned: whether it did).
func record_hint(kind: String, line: String, extra_tells: Array = []) -> bool:
	if kind == "":
		return false
	extra_tells = extra_tells + written_tells.get(kind.trim_prefix("plant_"), [])
	hints_given[kind] = int(hints_given.get(kind, 0)) + 1
	if Talk.hint_taken(kind, line, extra_tells) or kind == "plant_interview":  # (an interview's next line is the answer, to camera: taken up by being said)
		hints_taken[kind] = int(hints_taken.get(kind, 0)) + 1
		return true
	return false


## A line of this kind ("order" or "owner"): counts how it starts (its first two words).
func record_opening(kind: String, line: String) -> void:
	var start := " ".join(PackedStringArray(RegEx.create_from_string("[a-z']+").search_all(line.to_lower()).slice(0, 2).map(func(m): return m.get_string())))
	if start == "":
		return
	var counts: Dictionary = openings.get(kind, {})
	counts[start] = int(counts.get(start, 0)) + 1
	openings[kind] = counts


## The commonest opening of this kind, out of all of them: "\"ajumma i'll\" 12 of 19".
func opening_text(kind: String) -> String:
	var counts: Dictionary = openings.get(kind, {})
	if counts.is_empty():
		return "(none yet)"
	var total := 0
	var top := ""
	for start in counts:
		total += int(counts[start])
		if top == "" or int(counts[start]) > int(counts[top]):
			top = start
	return "\"%s\" %d of %d" % [top, int(counts[top]), total]


## Something seen in the street (or someone coming in out of the weather): see street.
func record_street(what: String) -> void:
	street[what] = int(street.get(what, 0)) + 1


## A line said (by anyone): counts its Korean words. names: people's names, which don't count.
## now: the clock (game minutes), for a card brought up an hour on; -1 if not known.
func record_line(line: String, names: Array = [], now: float = -1.0) -> void:
	for word in Glossary.words_in(line, names):
		korean_words[word] = int(korean_words.get(word, 0)) + 1
	for phrase in Text.phrases_in(line, _not_phrases(names)):
		phrases[phrase] = int(phrases.get(phrase, 0)) + 1
	# A plant card just played: does it come up, in anyone's lines (the owner's too), soon after?
	for card in plant_watch.keys():
		if Talk.hint_taken("plant_" + str(card), line, written_tells.get(card, [])):
			plant_mentions[card] = int(plant_mentions.get(card, 0)) + 1
		plant_watch[card] = int(plant_watch[card]) - 1
		if int(plant_watch[card]) <= 0 and not plant_watch_for.has(card):
			plant_watch.erase(card)
	# ... and an hour on (from tonight's timeline: each card once a line, however often it was played)
	if now >= 0.0:
		var later := {}
		for event in events:
			var card := str(event.get("card", ""))
			if str(event.get("kind", "")) == "plant_played" and now - float(event.get("at", now)) >= TonightSoFar.LATER_MINUTES and not later.has(card):
				if Talk.hint_taken("plant_" + card, line, written_tells.get(card, [])):
					later[card] = true
					plant_later[card] = int(plant_later.get(card, 0)) + 1


## Words that are never part of a turn of phrase: the Korean the game knows (the menu among
## it), what people call the dishes ("a bowl of rice" is an order, not a cliché), and names.
func _not_phrases(names: Array) -> Dictionary:
	if _known_words.is_empty():
		for spelling in Glossary.lookup():
			for part in Text.words(str(spelling)):
				_known_words[part] = true
		for item in Menu.items():
			for called in [str(item["name"])] + Array(item.get("aliases", [])):
				for part in Text.words(str(called)):
					_known_words[part] = true
	var skip := _known_words.duplicate()
	for person in names:
		for part in Text.words(str(person)):
			skip[part] = true
	return skip


## A worn-out phrase (said in WORN_OUT lines already tonight) that a line would say again, or "".
## (The note asking for another way was ignored now and then: night 28's "a long night", ×4.)
func worn_out_in(line: String, names: Array = []) -> String:
	for phrase in Text.phrases_in(line, _not_phrases(names)):
		if int(phrases.get(phrase, 0)) >= WORN_OUT:
			return str(phrase)
	return ""


## The phrases said in WORN_OUT lines or more tonight (or at), most first (at most most).
func worn_out(most: int = 5, at: int = WORN_OUT) -> Array:
	var keys := phrases.keys().filter(func(k): return int(phrases[k]) >= at)
	keys.sort_custom(func(a, b): return int(phrases[a]) > int(phrases[b]) or (int(phrases[a]) == int(phrases[b]) and str(a) < str(b)))
	return keys.slice(0, most)


## The next-episode teaser (rules/next_time.gd), one line: tonight's, and last time's paying off.
func teaser_text() -> String:
	var tonight := "none (no clips)"
	if not next_time.is_empty():
		tonight = "%s, %s (switch: %s) · %d clips · line the %s%s" % ["bait" if bool(next_time.get("bait", false)) else "straight", "the PD's" if str(next_time.get("by", "")) == "pd" else "the writers'",
			str(next_time.get("switch", "")) if str(next_time.get("switch", "")) != "" else "left alone", int(next_time.get("clips", 0)), "AI's" if str(next_time.get("line_by", "")) == "ai" else "game's",
			" · skipped" if bool(next_time.get("skipped", false)) else ""]
	var paid := "none"
	if not teaser_paid.is_empty():
		paid = "%s %+.1f (payoff the %s)" % [str(teaser_paid.get("words", "")), float(teaser_paid.get("points", 0.0)), "AI's" if str(teaser_paid.get("payoff_by", "")) == "ai" else "game's"]
	return "Next-episode teaser: %s · last time's: %s" % [tonight, paid]


## A line said: the fave tropes spotted in it (FaveTropes.spot), counted.
func note_tropes(kinds: Array) -> void:
	for kind in kinds:
		fave_tropes[kind] = int(fave_tropes.get(kind, 0)) + 1


## The fave tropes heard tonight, one line: "Fave tropes heard: MBTI 2 · royal titles 1 · age 0 · doubled words 3".
func fave_tropes_text() -> String:
	var names := {"mbti": "MBTI", "royal": "royal titles", "age": "age", "doubled": "doubled words"}
	var parts := PackedStringArray()
	for kind in FaveTropes.KINDS:
		parts.append("%s %d" % [names[kind], int(fave_tropes.get(kind, 0))])
	return "Fave tropes heard: " + " · ".join(parts)


## How many pin clicks came from a speech bubble rather than the transcript (chasing pins, 5 Dec): " · 2 clicks from a bubble".
func bubble_pins_text() -> String:
	return (" · %d click%s from a bubble" % [pins_from_bubbles, "" if pins_from_bubbles == 1 else "s"]) if pins_from_bubbles > 0 else " · none from a bubble"


## The pins paying off (rules/pin_cut.gd), one line: their bumps on the minute line, how
## tonight went out at 3am and what it added, and the clips' views.
func pins_paid_text() -> String:
	var worth := pin_bumps.filter(func(r): return r != "ordinary").size()
	var bumps := "bumps %d (%d worth keeping, %d ordinary)" % [pin_bumps.size(), worth, pin_bumps.size() - worth] if not pin_bumps.is_empty() else "no bumps"
	var cut := "no cut picked (closed before 3am)"
	if not night_cut.is_empty():
		var how := str({"click": "clicked", "time": "the choice ran out", "crew": "the crew's pick", "none": "no pins"}.get(str(night_cut.get("how", "")), str(night_cut.get("how", ""))))
		cut = "%s +%.1f (%s; %d of %d pins worth keeping, yours would be +%.1f, the writers' +%.1f)" % ["your cut" if str(night_cut.get("by", "")) == "pd" else "the writers' cut",
			float(night_cut.get("points", 0.0)), how, int(night_cut.get("worth_keeping", 0)), int(night_cut.get("pins", 0)), float(night_cut.get("yours_would_be", 0.0)), float(night_cut.get("writers", 0.0))]
	var listed := ", ".join(PackedStringArray(clips.map(func(c): return "%s %d views%s" % [str(c["speaker"]), int(c["views"]), " (most watched)" if bool(c["best"]) else ""])))
	return "Pins paying off: %s · tonight's cut: %s · clips: %s" % [bumps, cut, listed if listed != "" else "none"]


## What the PD used in the edit suite (EditSuite.used): "ticked from the strip 2, the list 1 ·
## filters pin 1 · post 1" ("filters none").
static func edit_use_text(used: Dictionary) -> String:
	var filters: Dictionary = used.get("filters", {})
	return "ticked from the strip %d, the list %d · filters %s" % [int(used.get("strip", 0)), int(used.get("list", 0)), counts_text(filters) if not filters.is_empty() else "none"]


## "soju 5 · somaek 2", most first. limit: how many (0: all).
static func counts_text(counts: Dictionary, limit: int = 0) -> String:
	var keys := counts.keys()
	keys.sort_custom(func(a, b): return int(counts[a]) > int(counts[b]) or (int(counts[a]) == int(counts[b]) and str(a) < str(b)))
	if limit > 0 and keys.size() > limit:
		keys = keys.slice(0, limit)
	return " · ".join(PackedStringArray(keys.map(func(k): return "%s %d" % [k, int(counts[k])])))


## "somaek 1/2 · pour 0/1 · food ×3": hints taken up out of given. A kind with no tell-tale
## words to look for (Talk.HINT_TELLS) can't be judged, so it just says how many were given.
## The hints given and taken up. tropes: only the pocha's own (table games, double-takes: see
## POCHA LIFE on the panel), or (false) everything else.
func hints_text(tropes := false) -> String:
	var keys := hints_given.keys().filter(func(k): return _is_trope(str(k)) == tropes)
	keys.sort()
	return " · ".join(PackedStringArray(keys.map(func(k): return ("%s %d/%d" % [k, int(hints_taken.get(k, 0)), int(hints_given[k])]) if Talk.HINT_TELLS.has(k) else ("%s ×%d" % [k, int(hints_given[k])]))))


static func _is_trope(kind: String) -> bool:
	return kind.begins_with("game_") or kind.begins_with("plant_") or kind == "stunned" or kind == "camera" or kind == "crew_sound"  # (in their own sections)


## A write-in card played: what the PD wrote, and who for (the replies come in record_written_line).
func record_written(card: String, text: String, for_who: String, what: String, tells: Array) -> void:
	written.append({"card": card, "text": text, "who": for_who, "what": what, "lines": []})
	written_tells[card] = tells


## A line said (speaker: who; among: everyone in that conversation): kept for any write-in
## that's about one of them, until it has its replies.
func record_written_line(speaker: String, among: Array, line: String) -> void:
	for entry in written:
		if (entry["lines"] as Array).size() < WRITTEN_LINES and among.has(entry["who"]):
			entry["lines"].append("%s: %s" % [speaker, line])


## A line of the owner's conversations or the chats: whether it was on camera (the person the
## PD's camera was following was in it).
## A spell of talk steered to a topic (Talk.pick_owner_topic, pick_chat_topic). chat: customers
## chatting, rather than the owner's conversation.
## Two people coming in together, and what they are to each other.
func record_group(kind: String) -> void:
	groups[kind] = int(groups.get(kind, 0)) + 1


## How a pair who came in together paid: "one_pays", "fight" or "split".
func record_group_bill(how: String) -> void:
	groups["paid_" + how] = int(groups.get("paid_" + how, 0)) + 1


## A pair welcomed in with one welcome ("two of you?"), and one who ordered for both.
func record_group_welcome() -> void:
	groups["welcomed_together"] = int(groups.get("welcomed_together", 0)) + 1


func record_group_order() -> void:
	groups["ordered_together"] = int(groups.get("ordered_together", 0)) + 1


## Three who peeked in, with no room for three, and walked on.
func record_group_walked_on() -> void:
	groups["three_walked_on"] = int(groups.get("three_walked_on", 0)) + 1


const GROUP_TALLIES := ["welcomed_together", "ordered_together", "three_walked_on"]


func groups_text() -> String:
	var kinds := " · ".join(PackedStringArray(groups.keys().filter(func(k): return not str(k).begins_with("paid_") and not GROUP_TALLIES.has(str(k))).map(func(k): return "%s %d" % [k, int(groups[k])])))
	return "Came in together: %s · threes walked on (no room) %d · welcomed together %d, one ordered for all %d · paid: one for both %d, a bill fight %d, split %d" % [kinds if kinds != "" else "nobody",
		int(groups.get("three_walked_on", 0)), int(groups.get("welcomed_together", 0)), int(groups.get("ordered_together", 0)),
		int(groups.get("paid_one_pays", 0)), int(groups.get("paid_fight", 0)), int(groups.get("paid_split", 0))]


## A thing that sticks learned about a regular (key: job, family...), and who heard it said.
func record_fact(key: String, known_by: Array) -> void:
	facts_learned[key] = int(facts_learned.get(key, 0)) + 1
	var heard := "only them" if known_by.is_empty() else ("the owner" if known_by.has("owner") else "in a chat")
	facts_heard[heard] = int(facts_heard.get(heard, 0)) + 1


## What's remembered: the bonds by how close, facts learned (and who heard them), threads.
func memory_text() -> String:
	var levels := " · ".join(PackedStringArray(["acquaintance", "friendly", "close", "old friend"].filter(func(l): return bonds.has(l)).map(func(l): return "%s %d" % [l, int(bonds[l])])))
	var learned := " · ".join(PackedStringArray(facts_learned.keys().map(func(k): return "%s %d" % [k, int(facts_learned[k])])))
	var heard := " · ".join(PackedStringArray(facts_heard.keys().map(func(k): return "%s %d" % [k, int(facts_heard[k])])))
	return "Bonds: %s · lines told who they know here %d · regulars remembered each other %d%s · facts learned: %s%s · things coming up: opened %d (and %d to another regular), asked about %d, heard how it went %d, dropped %d, turned down %d · contradictions caught %d · %s" % [
		levels if levels != "" else "none", who_you_know, int(pair_memories.get("saved", 0)), (" (failed %d)" % int(pair_memories["failed"])) if pair_memories.has("failed") else "",
		learned if learned != "" else "none", ((" (heard by %s)" % heard) if heard != "" else "") + ((", %d of them the same fact reworded" % facts_reworded) if facts_reworded > 0 else ""),
		int(threads.get("opened", 0)), int(threads.get("between", 0)), int(threads.get("asked", 0)), int(threads.get("closed", 0)), int(threads.get("dropped", 0)), int(threads.get("turned_down", 0)),
		int(rejections.get("contradicts what they've said", 0)), moments_text()]


## The memory books tonight: "Moments: kept 4, offered 6 (by meaning 6), called back 2 (1 on camera, 1 by the owner)".
func moments_text() -> String:
	return "Moments: kept %d, offered %d (by meaning %d), called back %d (%d on camera, %d by the owner)%s" % [int(moment_counts.get("kept", 0)), int(moment_counts.get("offered", 0)),
		int(moment_counts.get("by_meaning", 0)), int(moment_counts.get("called_back", 0)), int(moment_counts.get("on_camera", 0)), int(moment_counts.get("by_owner", 0)),
		(" · embeddings failed %d" % int(moment_counts["embed_failed"])) if moment_counts.has("embed_failed") else ""] + callbacks_by_meaning_text() + alike_text()


## The callbacks checked by meaning (Moments.by_meaning), when any were: " · callbacks by meaning 3, turned down 2".
func callbacks_by_meaning_text() -> String:
	var yes := int(moment_counts.get("callback_by_meaning", 0))
	var no := int(moment_counts.get("not_by_meaning", 0))
	return "" if yes + no == 0 else " · callbacks by meaning %d, turned down %d" % [yes, no]


## Moments the same as one kept, and ones left out of tonight's picks as the same story, when any were: " · the same again 2, too alike to offer 3".
func alike_text() -> String:
	var again := int(moment_counts.get("again", 0))
	var too := int(moment_counts.get("too_alike", 0))
	return "" if again + too == 0 else " · the same again %d, too alike to offer %d" % [again, too]


## A moment counted (one of moments' keys), by how many.
func count_moment(key: String, by: int = 1) -> void:
	moment_counts[key] = int(moment_counts.get(key, 0)) + by


## The owner went over to someone's stool, and why.
func record_owner_trip(why: String) -> void:
	owner_trips[why] = int(owner_trips.get(why, 0)) + 1


## Where the owner was: at the stove or out front, and their trips over.
func owner_moves_text() -> String:
	var trips := " · ".join(PackedStringArray(["pour", "serve", "carry", "settle", "moment", "talk"].filter(func(w): return owner_trips.has(w)).map(func(w): return "%s %d" % [w, int(owner_trips[w])])))
	return "The owner: at the stove %d%% · out front %d%% · trips over: %s · talked from the stove %d" % [percent(owner_stove_seconds, owner_stove_seconds + owner_front_seconds),
		percent(owner_front_seconds, owner_stove_seconds + owner_front_seconds), trips if trips != "" else "none", from_the_stove]


## Closing up early: how many were at the counter when Close the bar was pressed...
func record_closing_up(seated: int) -> void:
	closing_up = {"seated": seated}


## ...and how long (real seconds) until the tent was empty and the night ended.
func record_closed_up(seconds: float) -> void:
	closing_up["seconds"] = seconds


## The closing-up line for the panel: "" if the bar wasn't closed early.
## Tonight's hours (story["hours"], visit.gd _record_hours: "open", "close", "by" ("bar", "run",
## "pd"), "usual" (the bar's usual hours?), "bar_usual"): "Hours: 9pm to midnight (the crew's
## run's; the bar's usual 6pm to 3am)", or "" before the night's opened.
func hours_text() -> String:
	var hours: Dictionary = story.get("hours", {})
	if hours.is_empty():
		return ""
	var whose := str({"run": "the crew's run's", "pd": "the PD's"}.get(str(hours.get("by", "")), "the bar's usual"))
	var usual := "" if bool(hours.get("usual", true)) or str(hours.get("by", "")) == "bar" else "; the bar's usual %s" % str(hours.get("bar_usual", ""))
	return "Hours: %s to %s (%s%s)" % [str(hours["open"]), str(hours["close"]), whose, usual]


func closing_up_text() -> String:
	if closing_up.is_empty():
		return ""
	var empty := "empty after %ds" % roundi(float(closing_up["seconds"])) if closing_up.has("seconds") else "still finishing up"
	return "Closed early: %d still in, %s" % [int(closing_up.get("seated", 0)), empty]


## The Esc menu opened.
func record_esc_menu() -> void:
	esc_menu += 1


## Quitting with the bar open: "asked" (the dialog came up), then what was chosen.
func record_quit(what: String) -> void:
	quit_asked[what] = int(quit_asked.get(what, 0)) + 1


## The menu's line for the panel: how often it was opened, and quitting asked about (if it was).
## The top bar's hover cards opened ("moment": the middle line's, "graph": the minute line's, "ratings": the ratings';
## "crew_badge": the crew's badge, "crew_row": the menu's crew row, 3 Dec).
func top_bar_hovered(what: String) -> void:
	top_bar[what] = int(top_bar.get(what, 0)) + 1


## The desk's height, as it's checked (PdDesk.note_fit): the most it's needed, and whether it fit.
func desk_fit(needs: float, room: float) -> void:
	desk["needs"] = maxf(float(desk.get("needs", 0.0)), needs)
	desk["room"] = room
	if needs > room:
		desk["over"] = int(desk.get("over", 0)) + 1


## A hover card opened on the desk (what: "card", "played", "pin", "bgm", "sfx").
func desk_hovered(what: String) -> void:
	var hovers: Dictionary = desk.get("hovers", {})
	hovers[what] = int(hovers.get(what, 0)) + 1
	desk["hovers"] = hovers


## THE PD's line for the desk: "Desk: fits (the most it needed 488px of 499px) · hovers opened:
## cards 3 · played 0 · pins 1 · BGM 2 · soundboard 0 · camera 1".
func desk_text() -> String:
	var hovers: Dictionary = desk.get("hovers", {})
	var fits := "not measured"
	if desk.has("room"):
		fits = "%s (the most it needed %dpx of %dpx)" % ["fits" if int(desk.get("over", 0)) == 0 else "DIDN'T FIT %d times" % int(desk["over"]), roundi(float(desk["needs"])), roundi(float(desk["room"]))]
	return "Desk: %s · hovers opened: cards %d · played %d · pins %d · BGM %d · soundboard %d · camera %d" % [fits, int(hovers.get("card", 0)), int(hovers.get("played", 0)),
		int(hovers.get("pin", 0)), int(hovers.get("bgm", 0)), int(hovers.get("sfx", 0)), int(hovers.get("vfx", 0))]


## A weather icon shown on the middle line (the icon -> the weather's words).
func top_bar_icon(icon: String, weather: String) -> void:
	var icons: Dictionary = top_bar.get("icons", {})
	icons[icon] = weather
	top_bar["icons"] = icons


## THE PD's line for the top bar: "Top bar: hovers opened: the night's 2 · the minute line's 5 · the ratings' 1 · weather ☂ (light drizzle)".
func top_bar_text() -> String:
	var icons: Dictionary = top_bar.get("icons", {})
	return "Top bar: hovers opened: the night's %d · the minute line's %d · the ratings' %d · the crew's %d (their menu row %d) · The show opened from it %d · weather %s" % [int(top_bar.get("moment", 0)), int(top_bar.get("graph", 0)), int(top_bar.get("ratings", 0)),
		int(top_bar.get("crew_badge", 0)), int(top_bar.get("crew_row", 0)), int(top_bar.get("opened_the_show", 0)),
		", ".join(PackedStringArray(icons.keys().map(func(icon): return "%s (%s)" % [icon, icons[icon]]))) if not icons.is_empty() else "none shown"]


func esc_menu_text() -> String:
	var quit := ""
	if not quit_asked.is_empty():
		quit = " · quitting with the bar open: asked %d (closed up first %d, quit after the crew's night %d, quit now %d, kept playing %d)" % [int(quit_asked.get("asked", 0)),
			int(quit_asked.get("close_up_first", 0)), int(quit_asked.get("quit_after_tonight", 0)), int(quit_asked.get("quit_now", 0)), int(quit_asked.get("kept_playing", 0))]
	return "Esc menu opened %d%s%s" % [esc_menu, quit, settings_text(settings)]


## The Options changed tonight, for the Esc menu's line: " · options changed: Bubbles 1, Sound volume 2"
## ("" for none).
static func settings_text(changed: Dictionary) -> String:
	if changed.is_empty():
		return ""
	var names := changed.keys()
	names.sort()
	return " · options changed: " + ", ".join(PackedStringArray(names.map(func(each): return "%s %d" % [each, int(changed[each])])))


## Someone a card had just happened to, turned to first.
## Something about tonight's hand, counted (one of the hand's number keys: "written_ahead"…).
func record_hand(what: String) -> void:
	hand[what] = int(hand.get(what, 0)) + 1


## A card dealt after the opening (minutes: when), and why, for one from what's happening ("" if not).
func record_dealt(card: String, minutes: float, reason: String) -> void:
	if reason != "":
		hand["situations"].append([card, reason])
	else:
		hand["later"].append([card, int(minutes)])


## "4 at opening · 5 later (rain 8:45pm, …) · 1 from what's happening (blind_date) · …"
func hand_text() -> String:
	var later: Array = hand["later"]
	var situations: Array = hand["situations"]
	return "%d at opening · %d later%s · %d from what's happening%s · skipped %d (hand full), %d (pack empty) · written ahead %d (rewritten %d), played as written %d · blind dates %d/%d turned up" % [
		hand["opening"].size(), later.size(), (" (" + ", ".join(PackedStringArray(later.map(func(l): return "%s %s" % [l[0], NightRules.clock_text(int(l[1]))]))) + ")") if not later.is_empty() else "",
		situations.size(), (" (" + ", ".join(PackedStringArray(situations.map(func(l): return str(l[0])))) + ")") if not situations.is_empty() else "",
		int(hand["full"]), int(hand["empty"]), int(hand["written_ahead"]), int(hand["rewritten"]), int(hand["played_ahead"]), int(hand["dates_met"]), int(hand["dates_sent"])]


## A card's moment (or what lingers after it) had to wait behind another's, rather than wiping it out.
func record_card_waited(card: String) -> void:
	cards_waited[card] = int(cards_waited.get(card, 0)) + 1


## A card that never came up: whoever it was for left first, or too many were waiting.
func record_card_lost(card: String) -> void:
	cards_lost[card] = int(cards_lost.get(card, 0)) + 1


func record_card_turn() -> void:
	card_turns += 1


## The owner stayed with someone a card had just happened to, for this many exchanges.
func record_card_stay(exchanges: int) -> void:
	card_stays.append(exchanges)


## A prompt given tonight so far.
func record_so_far_prompt() -> void:
	so_far_prompts += 1


## THE PD's line for the minute-by-minute ratings: "Minute ratings: peak 11:42pm, Ji-ho's big
## moment (+0.6 to the score) · bumps 5: moment 2, card 3 · on camera 1 · the line's highest 6.2".
func minute_ratings_text() -> String:
	if minute_ratings.is_empty():
		return "Minute ratings: (rated at closing)"
	var kinds: Dictionary = minute_ratings.get("bumps", {})
	var total := 0
	for kind in kinds:
		total += int(kinds[kind])
	return "Minute ratings: %s · bumps %d%s · on camera %d · the line's highest %.1f" % [
		("%s (+%.1f to the score)" % [str(minute_ratings.get("peak_words", "")).trim_prefix("the "), float(minute_ratings.get("points", 0.0))]) if str(minute_ratings.get("peak_words", "")) != "" else "nothing aired over the level",
		total, (": " + counts_text(kinds)) if total > 0 else "", int(minute_ratings.get("on_camera", 0)), float(minute_ratings.get("highest", 0.0))]


## The owner asked about someone's card later on; taken: the line brought it up (by its words).
func record_recall(card: String, taken: bool) -> void:
	var counts: Array = recalls.get(card, [0, 0])
	recalls[card] = [int(counts[0]) + 1, int(counts[1]) + (1 if taken else 0)]


func record_card_goodbye() -> void:
	card_goodbyes += 1


func record_dark_line() -> void:
	dark_lines += 1


## "tonight so far in 40 prompts · stayed 2 (3, 2 exchanges) · asked later 1/2 (ex_walks_past 1/1, …) · goodbyes 1 · in the dark 3 lines"
func remembering_text() -> String:
	var asked := 0
	var brought := 0
	for card in recalls:
		asked += int(recalls[card][0])
		brought += int(recalls[card][1])
	return "tonight so far in %d prompts · the owner stayed %d%s · asked later %d/%d%s · goodbyes told %d · lines in the dark %d" % [
		so_far_prompts, card_stays.size(), (" (" + ", ".join(PackedStringArray(card_stays.map(func(e): return str(e)))) + " exchanges)") if not card_stays.is_empty() else "",
		brought, asked, (" (" + " · ".join(PackedStringArray(recalls.keys().map(func(c): return "%s %d/%d" % [c, int(recalls[c][1]), int(recalls[c][0])]))) + ")") if not recalls.is_empty() else "",
		card_goodbyes, dark_lines]


func record_topic(topic: String, chat: bool) -> void:
	if topic == "":
		return
	var key := "%s: %s" % ["chat" if chat else "owner", topic]
	topics[key] = int(topics.get(key, 0)) + 1


## The transcript's toolbar used (transcript_view.gd's used: what, and its detail).
func note_transcript(what: String, detail: String) -> void:
	match what:
		"search":
			transcript_use["searches"] = int(transcript_use.get("searches", 0)) + 1
		"jump":
			transcript_use["jumps"] = int(transcript_use.get("jumps", 0)) + 1
		"filter":
			transcript_use[detail] = int(transcript_use.get(detail, 0)) + 1
		"catch_up":
			transcript_use["catch_ups"] = int(transcript_use.get("catch_ups", 0)) + 1
			transcript_use["caught"] = int(transcript_use.get("caught", 0)) + int(detail)
		"size":
			transcript_use["size"] = int(detail)
		"compact":
			transcript_use["compact"] = detail == "on"


## How many spells were steered somewhere light (teasing, food fights, silly stories), and
## how many to the heavy topics (see Talk.LIGHT_TOPICS): [light, deep].
func topic_mix() -> Array:
	var light := 0
	var deep := 0
	for key in topics:
		var topic := str(key).get_slice(": ", 1)
		if topic in Talk.LIGHT_TOPICS:
			light += int(topics[key])
		elif topic in Talk.DEEP_TOPICS:
			deep += int(topics[key])
	return [light, deep]


func record_camera_line(on: bool) -> void:
	camera_lines += 1
	if on:
		camera_lines_on += 1


## The PD's camera tonight: who it followed, in order, and for how long (game minutes):
## [{"name", "minutes"}], and the noticing moments: [given, taken up].
func camera_follows() -> Array:
	var follows: Array = []
	var current := {}
	for event in events:
		var kind := str(event.get("kind", ""))
		if kind == "camera_on" or kind == "camera_off":
			if not current.is_empty():
				current["minutes"] = int(event.get("at", 0)) - int(current["from"])
				follows.append({"name": current["name"], "minutes": current["minutes"]})
				current = {}
			if kind == "camera_on":
				current = {"name": str(event.get("name", "")), "from": int(event.get("at", 0))}
	if not current.is_empty():
		follows.append({"name": current["name"], "minutes": -1})  # (still on them at the end)
	return follows


## The PD's plant cards tonight: {card: [played, lines given it, lines that took it up, lines
## (anyone's) that brought it up after it was played: the next PLANT_WATCH_LINES, or for a
## card played for someone, as long as they're here, times it waited its turn behind another
## card, times it never came up (see CardSlots), lines bringing it up an hour on (TonightSoFar.LATER_MINUTES)]}.
func plants() -> Dictionary:
	var found := {}
	for event in events:
		if str(event.get("kind", "")) == "plant_played":
			var card := str(event.get("card", ""))
			found[card] = [int(found.get(card, [0])[0]) + 1, int(hints_given.get("plant_" + card, 0)), int(hints_taken.get("plant_" + card, 0)),
				int(plant_mentions.get(card, 0)), int(cards_waited.get(card, 0)), int(cards_lost.get(card, 0)), int(plant_later.get(card, 0))]
	return found


## The PD's booked guest (visit.gd _plan_booking), in a line: "a star, Bang Ok-sun (…), by the PD;
## due 9pm, in at 9:10pm, found out at 9:45pm".
static func booked_text(booked: Dictionary) -> String:
	var said := "%s, by %s; due %s" % [booked.get("who", "?"), "the autopilot" if str(booked.get("by", "")) == "autopilot" else "the PD", booked.get("due", "?")]
	said += (", in at %s" % booked["came"]) if str(booked.get("came", "")) != "" else ", never came in"
	if str(booked.get("kind", "")) == "star":
		said += (", found out at %s" % booked["revealed"]) if str(booked.get("revealed", "")) != "" else ", never found out"
	return said


## ", waited 2, lost 1" for a card in plants() (or "" if it did neither).
static func _waited_lost(card: Array) -> String:
	var said := ""
	if int(card[4]) > 0:
		said += ", waited %d" % int(card[4])
	if int(card[5]) > 0:
		said += ", lost %d" % int(card[5])
	return said


## The table games: {game: [offered, taken up]}, a chat each (a game's in the air for a few
## lines of a chat: the lines are in hints_given/hints_taken).
func table_games() -> Dictionary:
	var games := {}
	for event in events:
		var kind := str(event.get("kind", ""))
		if kind == "table_game_offered" or kind == "table_game":
			var game := str(event.get("game", ""))
			var counts: Array = games.get(game, [0, 0])
			counts[0 if kind == "table_game_offered" else 1] += 1
			games[game] = counts
	return games


## A call to the AI got its turn after waiting this many real seconds behind the others (urgent:
## a newcomer's way in, ahead of the rest: ai.gd _turn).
func record_queue(seconds: float, urgent: bool) -> void:
	(queue_urgent if urgent else queue_rest).append(seconds)


## The AI's queue, for the stats panel: how long a newcomer's calls waited for their turn, and the rest.
func queue_text() -> String:
	return "The AI's queue: a newcomer's calls waited %.1fs on average (longest %.1f, %d calls) · the rest %.1fs (longest %.1f, %d calls)" % [
		average(queue_urgent), longest(queue_urgent), queue_urgent.size(), average(queue_rest), longest(queue_rest), queue_rest.size()]


func record_ai(seconds: float, problems: Array, ok: bool, purpose: String = "") -> void:
	ai_calls += 1
	ai_seconds.append(seconds)
	var what := purpose if purpose != "" else "other"
	calls_by[what] = int(calls_by.get(what, 0)) + 1
	rejected += problems.size()
	for problem in problems:
		var kind := Text.problem_kind(str(problem))
		rejections[kind] = int(rejections.get(kind, 0)) + 1
		var reasons: Dictionary = rejection_reasons.get(kind, {})
		var reason := "%s: %s" % [purpose, problem] if purpose != "" else str(problem)
		if reasons.has(reason) or reasons.size() < REASONS_PER_KIND:
			reasons[reason] = int(reasons.get(reason, 0)) + 1
		rejection_reasons[kind] = reasons
	if not ok:
		gave_up += 1
		var asked := purpose if purpose != "" else "other"
		gave_up_by[asked] = int(gave_up_by.get(asked, 0)) + 1


## A frame's gone by (visit.gd, every frame): its length, and the memory in use. A hitch (a frame
## over HITCH_SECONDS) is noted then and there, with what the game was doing. ram_mb, vram_mb:
## what's in use now (tests give their own; -1: look).
func record_frame(delta: float, ram_mb: float = -1.0, vram_mb: float = -1.0) -> void:
	ran["frames"] = int(ran["frames"]) + 1
	ran["seconds"] = float(ran["seconds"]) + delta
	var ms := delta * 1000.0
	if ms > SLOW_FRAME_MS:
		ran["slow"] = int(ran["slow"]) + 1
	ran["worst_ms"] = maxf(float(ran["worst_ms"]), ms)
	if delta >= HITCH_SECONDS:
		ran["hitches"] = int(ran["hitches"]) + 1
		DebugLog.say("Hitch", "a frame took %.1fs (%s)" % [delta, DebugLog.doing_text()])
	if int(ran["frames"]) % 30 == 1 or ram_mb >= 0.0:  # (memory looked at every half a second or so)
		var ram := ram_mb if ram_mb >= 0.0 else Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0
		var vram := vram_mb if vram_mb >= 0.0 else Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0
		ran["peak_ram_mb"] = maxf(float(ran["peak_ram_mb"]), snappedf(ram, 0.1))
		ran["peak_vram_mb"] = maxf(float(ran["peak_vram_mb"]), snappedf(vram, 0.1))


## What's alive right now, from Godot's monitors (the leak, 6 Dec: memory climbed about 4.5 MB a
## night and video memory 9.5, every batch; each night's a new scene, so whatever grows from one
## night's opening to the next is held from outside it). when: "open" or "close". alive: tests give
## their own.
func count_alive(when: String, alive: Dictionary = {}) -> void:
	if alive.is_empty():
		alive = {"objects": int(Performance.get_monitor(Performance.OBJECT_COUNT)),
			"resources": int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)),
			"nodes": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
			"orphan_nodes": int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)),
			"ram_mb": snappedf(Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0, 0.1),
			"vram_mb": snappedf(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0, 0.1),
			"texture_mb": snappedf(Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0, 0.1),
			"buffer_mb": snappedf(Performance.get_monitor(Performance.RENDER_BUFFER_MEM_USED) / 1048576.0, 0.1),
			"people_pictures": PeopleArt.pictures_kept()}
	ran["counts"][when] = alive


## A count_alive line for HOW IT RAN.
static func alive_text(alive: Dictionary) -> String:
	return "objects %d, resources %d, nodes %d (orphans %d), memory %.0f MB, video %.0f MB (textures %.0f, buffers %.0f), people's pictures kept %d" % [
		int(alive.get("objects", 0)), int(alive.get("resources", 0)), int(alive.get("nodes", 0)), int(alive.get("orphan_nodes", 0)),
		float(alive.get("ram_mb", 0.0)), float(alive.get("vram_mb", 0.0)), float(alive.get("texture_mb", 0.0)), float(alive.get("buffer_mb", 0.0)),
		int(alive.get("people_pictures", 0))]


func average_fps() -> float:
	return snappedf(int(ran["frames"]) / float(ran["seconds"]), 0.1) if float(ran["seconds"]) > 0.0 else 0.0


## The HOW IT RAN section's lines.
func ran_lines() -> PackedStringArray:
	var lines := PackedStringArray()
	lines.append("Frames %d · avg %.0f fps · over %d ms %d · worst %.0f ms · hitches (over %.0fs) %d" % [int(ran["frames"]), average_fps(), int(SLOW_FRAME_MS), int(ran["slow"]), float(ran["worst_ms"]), HITCH_SECONDS, int(ran["hitches"])])
	lines.append("Memory at most %.0f MB · video memory %.0f MB" % [float(ran["peak_ram_mb"]), float(ran["peak_vram_mb"])])
	for when in ["open", "close"]:
		if ran["counts"].has(when):
			lines.append("Alive as the night %s: %s" % ["opened" if when == "open" else "ended", alive_text(ran["counts"][when])])
	lines.append("Freezes (still for %.0fs or more) %d%s" % [Watchdog.FROZEN_SECONDS, int(ran["freezes"]), (", longest %.0fs" % float(ran["longest_freeze"])) if int(ran["freezes"]) > 0 else ""])
	var errors: Dictionary = ran.get("errors", {})
	lines.append("Errors %d%s" % [int(errors.get("count", 0)), (": " + " · ".join(PackedStringArray(errors.get("kept", []).slice(0, 3)))) if not errors.get("kept", []).is_empty() else ""])
	var saves: Dictionary = ran.get("saves", {})
	lines.append("Saves %d%s · longest %d ms" % [int(saves.get("ok", 0)), (" · FAILED %d" % int(saves.get("failed", 0))) if int(saves.get("failed", 0)) > 0 else "", int(saves.get("longest_ms", 0))])
	return lines


## A rejected reply, kept (the first few of each kind, cut short if long) for the logs; one that's
## someone's line (who: whoever'd have said it, at: the clock) kept for the NG reel too.
func record_rejected(purpose: String, problem: String, reply: String, speaker: String = "", at: float = 0.0) -> void:
	var take := Outtakes.take(purpose, problem, reply, speaker, at)
	var kept_takes: Array = outtakes.get("kept", [])
	if not take.is_empty() and kept_takes.size() < Outtakes.KEEP:
		kept_takes.append(take)
		outtakes["kept"] = kept_takes
	var kind := Text.problem_kind(problem)
	var kept: Array = rejected_replies.get(kind, [])
	if kept.size() >= REPLIES_PER_KIND:
		return
	kept.append({"for": purpose if purpose != "" else "other", "problem": problem, "reply": reply.left(REPLY_MOST)})
	rejected_replies[kind] = kept


static func average(values: Array) -> float:
	if values.is_empty():
		return 0.0
	var total := 0.0
	for v in values:
		total += float(v)
	return total / values.size()


static func longest(values: Array) -> float:
	var most := 0.0
	for v in values:
		most = maxf(most, float(v))
	return most


static func shortest(values: Array) -> float:
	if values.is_empty():
		return 0.0
	var least := float(values[0])
	for v in values:
		least = minf(least, float(v))
	return least


static func percent(part: float, whole: float) -> int:
	return roundi(100.0 * part / whole) if whole > 0.0 else 0


## How many were at the counter, on average over the night so far.
func average_seated() -> float:
	return seated_seconds / real_seconds if real_seconds > 0.0 else 0.0


## The rejection kinds, most common first, as "same name 3, food that wasn't ordered 2".
func rejection_text() -> String:
	var kinds := rejections.keys()
	kinds.sort_custom(func(a, b): return rejections[a] > rejections[b])
	var parts := PackedStringArray()
	for kind in kinds:
		parts.append("%s %d" % [kind, rejections[kind]])
	return ", ".join(parts)


## The stats panel's text. seated and cooking are how things stand right now.
func captions_total() -> int:
	var total := 0
	for kind in captions:
		total += int(captions[kind])
	return total


## "full_house 2 · regular_back 3"
func caption_counts() -> String:
	var parts := PackedStringArray()
	for kind in captions:
		parts.append("%s %d" % [kind, int(captions[kind])])
	return " · ".join(parts)


## Tonight's special moments, in order, from the night's timeline: "9:58pm  hwaiting chorus".
## The rare things worth finding in the transcript (by their time): a cliffhanger come true,
## table games, the chorus, big moments, the cat's crimes, new regulars, the first snow...
func highlights() -> Array:
	var found: Array = []
	var full := false
	for i in events.size():
		var event: Dictionary = events[i]
		var kind := str(event.get("kind", ""))
		var what := ""
		match kind:
			"guest_revealed":
				what = "STAR FOUND OUT: %s" % event.get("name", "")
			"cliffhanger_answered":
				var named := str(event.get("name", ""))
				what = "CLIFFHANGER CAME TRUE (%s%s)" % [event.get("cliffhanger", ""), (", " + named) if named != "" else ""]
			"table_game_offered":
				var taken := false  # (played after this offer, before the next offer of it)
				for later in events.slice(i + 1):
					if str(later.get("game", "")) == str(event.get("game", "")):
						if str(later.get("kind", "")) == "table_game_offered":
							break
						if str(later.get("kind", "")) == "table_game":
							taken = true
							break
				what = "table game offered: %s (%s)" % [event.get("game", ""), "taken up!" if taken else "not taken up"]
			"table_game":
				what = "TABLE GAME: %s" % event.get("game", "")
			"cheered_on":
				what = "hwaiting chorus"
			"first_snow":
				what = "the first snow of winter"
			"cat_stole":
				what = "the cat stole a fish cake (from %s)" % event.get("name", "someone")
			"cat_kept":
				what = "%s couldn't leave: the cat asleep on their lap" % event.get("name", "someone")
			"cat_fed":
				what = "%s slipped the cat some %s" % [event.get("name", "someone"), event.get("dish", "food")]
			"big_moment":
				what = "big moment, %s (%s): \"%s\"" % [event.get("mood", ""), event.get("who", ""), event.get("caption", "")]
			"became_regular":
				what = "a new regular: %s" % event.get("name", "")
			"friendlier":
				what = "%s and %s got friendlier (%s)" % [event.get("a", ""), event.get("b", ""), event.get("term", "")]
			"closed_early":
				what = "closed up early"
			"menu_changed":
				what = "menu change: %s off, %s on" % [event.get("out", ""), event.get("in", "")]
			"camera_on":
				what = "the camera follows %s" % event.get("name", "")
			"plant_played":
				what = "plant: %s%s%s%s" % [event.get("card", ""), (" (%s)" % event["name"]) if str(event.get("name", "")) != "" else "",
					(": %s" % event["what"]) if str(event.get("what", "")) != "" else "", (" «%s»" % event["text"]) if str(event.get("text", "")) != "" else ""]
			"sat_down":
				if not full and int(event.get("seated", 0)) >= NightRules.SEATS:
					full = true
					what = "full house"
		if what != "":
			found.append("%s  %s" % [NightRules.clock_text(int(event.get("at", 0))), what])
	return found


## The bar's signature dishes on tonight's menu, and how many of each were ordered: {name: count}.
func signature_orders() -> Dictionary:
	var found := {}
	for item in Menu.items():
		if bool(item.get("signature", false)):
			found[str(item["name"])] = int(ordered.get(str(item["id"]), 0))
	return found


## The panel's tabs: each section's short name (the panel shows one section at a time).
const TAB_NAMES := {"HIGHLIGHTS": "Highlights", "TONIGHT": "Tonight", "PEOPLE": "People", "TALK": "Talk",
	"POCHA LIFE": "Pocha life", "THE PD": "PD", "REGULARS": "Regulars", "THE STORY": "Story", "RATINGS": "Ratings", "TV CAPTIONS": "TV",
	"FOOD AND THE MENU": "Menu", "AI": "AI", "HOW IT RAN": "Running", "EVERYTHING THAT HAPPENED": "Everything"}


## The panel's text cut into its sections, in order: [{"title", "tab", "text"}], for the tabs.
## (Highlights' tab shows how many there are: "Highlights 5".)
func sections(seated: int, cooking: int) -> Array:
	var found: Array = []
	for line in panel_text(seated, cooking).split("\n"):
		if line.begins_with("[b]") and line.ends_with("[/b]") and TAB_NAMES.has(line.trim_prefix("[b]").trim_suffix("[/b]")):
			var title := line.trim_prefix("[b]").trim_suffix("[/b]")
			found.append({"title": title, "tab": str(TAB_NAMES[title]), "text": ""})
		elif not found.is_empty():
			found[-1]["text"] += line + "\n"
	for section in found:
		section["text"] = str(section["text"]).strip_edges()
		if section["title"] == "HIGHLIGHTS":
			var count := highlights().size()
			section["tab"] = "Highlights %d" % count if count > 0 else "Highlights"
	return found


## The RATINGS section (시청률): tonight's (final at 3am, or so far), where it comes from, the
## last nights', and how much busier that makes tonight.
func ratings_lines() -> PackedStringArray:
	var lines := PackedStringArray(["[b]RATINGS[/b]"])
	if story.has("ratings_text"):
		lines.append("Tonight: %s%s" % [str(story["ratings_text"]), (" · " + str(story["ratings_banner"])) if story.has("ratings_banner") else ""])
		if story.has("ratings_shown"):  # (in its rung's units: rules/ladder.gd)
			lines.append("Shown as: %s" % story["ratings_shown"])
	elif not ratings_so_far.is_empty():
		lines.append("So far: %.1f%% (%s), before luck: the final rating's at closing" % [float(ratings_so_far["rating"]), ratings_so_far.get("band", "")])
		for part in ratings_so_far.get("parts", []):
			if not is_zero_approx(float(part[1])):
				lines.append("  %s%.1f %s" % ["+" if float(part[1]) >= 0.0 else "", float(part[1]), part[0]])
	else:
		lines.append("Tonight: at closing")
	if not ratings_before.is_empty():
		var best := 0.0
		for each in ratings_before:
			best = maxf(best, float(each))
		lines.append("Last nights: %s · best %.1f%%" % [", ".join(PackedStringArray(ratings_before.slice(-5).map(func(r): return "%.1f%%" % float(r)))), best])
	var busier := float(story.get("busier", 1.0))
	lines.append("Tonight %s from the last nights' ratings" % ("as busy as usual" if is_equal_approx(busier, 1.0) else "%d%% %s" % [roundi(absf(busier - 1.0) * 100.0), "busier" if busier > 1.0 else "quieter"]))
	return lines


func panel_text(seated: int, cooking: int) -> String:
	var lines := PackedStringArray()
	lines.append("[b]HIGHLIGHTS[/b]")
	var moments := highlights()
	lines.append_array(PackedStringArray(moments) if not moments.is_empty() else PackedStringArray(["(nothing special yet)"]))
	lines.append("")
	if story.has("date"):
		lines.append("[b]TONIGHT[/b]")
		lines.append("%s, %s · %s" % [story["date"], story.get("season", ""), story.get("weather", "")])
		if story.get("weather_turn", {}) is Dictionary and not (story.get("weather_turn", {}) as Dictionary).is_empty():  # (bar/weather_turns.gd)
			lines.append(weather_turn_text(story["weather_turn"]))
		if hours_text() != "":
			lines.append(hours_text())
		lines.append("")
	lines.append("[b]PEOPLE[/b]")
	lines.append("Arrived %d · served %d · walked past %d" % [arrived, served, walked_past])
	if closing_up_text() != "":
		lines.append(closing_up_text())
	lines.append("At the counter %d (most tonight %d, avg %.1f)" % [seated, peak_seated, average_seated()])
	lines.append("Two or more in: %d%% of the night" % percent(together_seconds, real_seconds))
	if not who.is_empty():
		lines.append("Who: %s · ages %s" % [counts_text(who), counts_text(ages)])
		lines.append("Company: %s · tipsy %d" % [counts_text(company_mix), tipsy])
	if not street.is_empty():
		lines.append("Street: %s" % counts_text(street))
	lines.append("Greetings: %d proper, %d quick" % [proper_greetings, quick_greetings])
	lines.append("Name tags lifted clear of a neighbour's: %d" % tags_lifted)
	lines.append("Invented ahead: %d (%d came in, %d too old or name taken)" % [prepared, prepared_used, prepared_stale])
	lines.append("Wait for the owner: avg %d min, longest %d · greeted alongside a chat %d" % [roundi(average(greet_waits)), roundi(longest(greet_waits)), greeted_alongside])
	lines.append("Wait for first drinks: avg %d min, longest %d" % [roundi(average(serve_waits)), roundi(longest(serve_waits))])
	if not queue_urgent.is_empty() or not queue_rest.is_empty():
		lines.append(queue_text())
	if owner_lines_each.is_empty():
		lines.append("Lines with the owner each: (nobody's left yet)")
	else:
		lines.append("Lines with the owner each: avg %.1f (%d to %d)" % [average(owner_lines_each), roundi(shortest(owner_lines_each)), roundi(longest(owner_lines_each))])
	lines.append("")
	lines.append("[b]TALK[/b]")
	lines.append("Owner conversations: %d lines" % owner_lines)
	lines.append("Customer chats: %d started (%d drawing in someone quiet), %d lines (%d%% of all lines)" % [chats_started, chats_drawn_in, chat_lines, percent(chat_lines, owner_lines + chat_lines)])
	lines.append("Joined in: owner %d, another customer %d" % [owner_joins, customer_joins])
	lines.append("Chat chances: %d · taken %d (%d new, %d carried on)" % [chat_chances, chats_started + chats_continued, chats_started, chats_continued])
	lines.append("Owner free: %d times (a chat possible in %d)" % [free_turns, chat_chances])
	var mix := topic_mix()
	lines.append("Talk turned to: light %d · deep %d%s" % [mix[0], mix[1], (" · " + counts_text(topics, 8)) if not topics.is_empty() else ""])
	lines.append(fave_tropes_text())
	lines.append("Teasing that crossed the line (dropped): %d" % int(rejections.get("teasing that crossed the line", 0)))
	var worn := worn_out()
	lines.append("Said too often (%d+ lines, asked for another way; %d lines sent back for it, %d let through on a third try): %s" % [WORN_OUT, int(rejections.get("said too often", 0)), worn_let_through, " · ".join(PackedStringArray(worn.map(func(p): return "\"%s\" %d" % [p, int(phrases[p])]))) if not worn.is_empty() else "(nothing yet)"])
	var ordinary := hints_text()
	lines.append("Hints taken up: %s" % (ordinary if ordinary != "" else "(none given yet)"))
	lines.append("Korean words said: %s" % (counts_text(korean_words, 10) if not korean_words.is_empty() else "(none yet)"))
	lines.append("Commonest start: orders %s · owner's openers %s · situations given: orders %d, openers %d" % [opening_text("order"), opening_text("owner"), order_situations, opener_situations])
	lines.append("")
	lines.append("[b]POCHA LIFE[/b]")
	lines.append("Rituals: %s" % (counts_text(rituals) if not rituals.is_empty() else "none yet"))
	var games := table_games()
	var offered := 0
	var taken := 0
	for game in games:
		offered += int(games[game][0])
		taken += int(games[game][1])
	lines.append("Table games: offered %d, taken up %d%s" % [offered, taken, (" · " + " · ".join(PackedStringArray(games.keys().map(func(g): return "%s %d/%d" % [g, int(games[g][1]), int(games[g][0])])))) if not games.is_empty() else ""])
	lines.append("Double-takes: offered %d, taken up %d · hwaiting chorus %d · first snow %s" % [int(hints_given.get("stunned", 0)), int(hints_taken.get("stunned", 0)),
		int(event_counts.get("cheered_on", 0)), "yes" if int(event_counts.get("first_snow", 0)) > 0 else "no"])
	if event_counts.keys().any(func(kind): return str(kind).begins_with("cat_")):
		lines.append("The cat: moved %d · kept someone on their lap %d · fed from a plate %d · answered to its name %d, ignored it %d · stole %d" % [int(event_counts.get("cat_moved", 0)),
			int(event_counts.get("cat_kept", 0)), int(event_counts.get("cat_fed", 0)), int(event_counts.get("cat_answered", 0)), int(event_counts.get("cat_ignored", 0)), int(event_counts.get("cat_stole", 0))])
	lines.append("")
	lines.append("[b]THE PD[/b]")
	lines.append(esc_menu_text())
	lines.append(top_bar_text())
	lines.append(desk_text())
	if transcript_use.has("size"):
		var t := transcript_use
		lines.append("Transcript: searched %d (went through matches %d) · showed Talk %d, Events %d, All %d · caught up %d (%d new lines) · text %d%s" % [int(t.get("searches", 0)), int(t.get("jumps", 0)),
			int(t.get("talk", 0)), int(t.get("events", 0)), int(t.get("all", 0)), int(t.get("catch_ups", 0)), int(t.get("caught", 0)), int(t["size"]), " · compact" if bool(t.get("compact", false)) else ""])
	if not crew_run.is_empty():
		lines.append("The crew ran it (from %s): %s%s%s%s" % [str(crew_run.get("from", "?")), str(crew_run.get("night", "")),
			(" · took over at %s" % crew_run["took_over"]) if crew_run.has("took_over") else "",
			(" · stopped: %s" % crew_run["stopped"]) if crew_run.has("stopped") else "",
			(" · handed back %s" % (("at " + str(crew_run["handed_back"])) if not str(crew_run["handed_back"]).begins_with("after") else str(crew_run["handed_back"]))) if crew_run.has("handed_back") else ""])
	if not autopilot.is_empty():
		lines.append("Autopilot PD (an autoplay batch): cards played %d · camera moves %d · BGM picks %d · sound effects %d · menu read %d · pinned %d · spins picked %d · stepped in: %s%s" % [int(autopilot.get("cards", 0)),
			int(autopilot.get("camera", 0)), int(autopilot.get("music", 0)), int(autopilot.get("sfx", 0)), int(autopilot.get("menu", 0)), int(autopilot.get("pins", 0)), int(autopilot.get("spins", 0)), str(autopilot.get("stepped_in", "")) if str(autopilot.get("stepped_in", "")) != "" else "no",
			(" · booked: %s" % (str(autopilot["booked"]) if str(autopilot["booked"]) != "" else "nobody")) if autopilot.has("booked") else ""])
	lines.append(bgm_text(sound.get("music", {})))
	lines.append(soundboard_text(sound.get("soundboard", {}), [int(hints_given.get("crew_sound", 0)), int(hints_taken.get("crew_sound", 0))]))
	lines.append(minute_ratings_text())
	var follows := camera_follows()
	lines.append("Leads: %s · Requests: asked %d · followed %d · let go %d (%d as they went) · words: the AI's %d, the game's %d (%d turned down)" % [" · ".join(PackedStringArray(Leads.KINDS.keys().map(func(k): return "%s %d" % [k, int(leads.get(k, 0))]))) + " · clicked %d (requests %d)" % [int(leads.get("clicked", 0)), int(leads.get("request_clicked", 0))],
		int(requests.get("made", 0)), int(requests.get("followed", 0)), int(requests.get("let_go", 0)), int(requests.get("gone", 0)),
		int(requests.get("words_ai", 0)), int(requests.get("words_game", 0)), int(requests.get("ai_turned_down", 0))])
	lines.append("Big moments shot: on camera %d · wide %d · on the B-cam %d" % [int(moment_shots.get("camera", 0)), int(moment_shots.get("wide", 0)), int(moment_shots.get("b_cam", 0))])
	lines.append("Camera: %s" % ("followed %d · %s" % [follows.size(), " · ".join(PackedStringArray(follows.map(func(f): return "%s %s" % [f["name"], ("%d min" % int(f["minutes"])) if int(f["minutes"]) >= 0 else "(still on)"])))] if not follows.is_empty() else "not used tonight"))
	lines.append("Lines on camera %d of %d (%d%%) · noticed the camera %d/%d" % [camera_lines_on, camera_lines, percent(camera_lines_on, camera_lines),
		int(hints_taken.get("camera", 0)), int(hints_given.get("camera", 0))])
	if events.any(func(e): return str(e.get("kind", "")) == "camera_on" and bool(e.get("owner", false))):
		lines.append("On the owner: noticed %s · showed a little more of themselves %d · customers' chats half as often" % [
			"yes" if int(event_counts.get("owner_noticed_camera", 0)) > 0 else "not yet", int(event_counts.get("owner_on_camera", 0))])
	var played := plants()
	for entry in written:
		lines.append("Written (%s, for %s): «%s» · replies kept %d" % [entry["card"], entry["who"], entry["text"], (entry["lines"] as Array).size()])
	var cut: Dictionary = story.get("edit", {})
	lines.append("Last night's episode: %s" % (("cut by the PD (stepped in %s) · title %s · cliffhanger %s%s · \"%s\"" % [
		{"loading": "while loading", "recap": "mid-recap", "night": "early in the night"}.get(str(cut.get("stepped_in", "")), "?"),
		"the PD's" if str(cut.get("title_by", "")) == "pd" else "the writers'", "the PD's" if str(cut.get("cliffhanger_by", "")) == "pd" else "the writers'",
		" (their own words)" if bool(cut.get("own_teaser", false)) else "", cut.get("title", "")]) + ((" · scenes the PD's (%d, rewritten in %ss, kept %s%s)" % [
		int(cut["rewrite"].get("scenes", 0)), cut["rewrite"].get("seconds", 0), cut["rewrite"].get("kept", "?"),
		(", online: %s" % cut["rewrite"]["online"]) if str(cut["rewrite"].get("online", "")) != "" else ""]) if not cut.get("rewrite", {}).is_empty() else " · scenes the writers'")
		+ ((" · scenes with faces %d/%d" % [int(cut["scene_faces"][0]), int(cut["scene_faces"][1])]) if cut.has("scene_faces") else "")
		+ ((" · " + edit_use_text(cut["used"])) if cut.has("used") else "")
		if not cut.is_empty() and not bool(cut.get("left_to_writers", false))
		else ("stepped in, then left it to the writers" if not cut.is_empty() else "the writers' cut")))
	lines.append("Pinned: %d%s%s · kept %d%s%s" % [pins_made, (" (%d dropped, a fourth pushing out the oldest)" % pins_dropped) if pins_dropped > 0 else "", bubble_pins_text(), pinned.size(),
		(": " + " · ".join(PackedStringArray(pinned.map(func(p): return "%s «%s»" % [p["speaker"], Text.shorten(str(p["text"]), 40)])))) if not pinned.is_empty() else "",
		(" · last time's in the recap: %s" % story["recap_pins"]) if story.has("recap_pins") else ""])
	lines.append(pins_paid_text())
	lines.append(teaser_text())
	var edited := 0
	for change in edits_made:
		edited += int(edits_made[change])
	lines.append("The edit: offered %d · you picked a spin %d%s · time ran out %d" % [edits_offered, edited, (" (" + counts_text(edits_made) + ")") if edited > 0 else "", edits_missed])
	if written_refused > 0:
		lines.append("Write-ins sent back by the checks: %d" % written_refused)
	lines.append("Plants: %s" % (("played %d · turned to first %d · " % [played.size(), card_turns]) + " · ".join(PackedStringArray(played.keys().map(func(c): return "%s taken up %d/%d, came up in %d lines after, %d an hour on%s" % [c, int(played[c][2]), int(played[c][1]), int(played[c][3]), int(played[c][6]), _waited_lost(played[c])]))) if not played.is_empty() else "none played tonight"))
	lines.append("Remembering the cards: %s" % remembering_text())
	lines.append("The hand: %s" % hand_text())
	lines.append("")
	lines.append("[b]REGULARS[/b]")
	lines.append("On the books %d (%d founding) · average pull %.2f" % [regular_pulls.size(), founding_regulars, average(regular_pulls.values())])
	lines.append("In tonight %d (%d%% of those served) · new regulars %d · faded away %d" % [regulars_in, percent(regulars_in, served), became_regulars, faded_regulars])
	lines.append("Friendlier terms tonight: %d" % friendlier_moments)
	lines.append(memory_text())
	lines.append(groups_text())
	lines.append("Closeness: sat by a friend %d · waved over %d · the owner saved them something %d · close friends coming in together %d" % [int(closeness.get("sat_by_a_friend", 0)),
		int(closeness.get("waved_over", 0)), int(closeness.get("saved_for_them", 0)), int(closeness.get("together", 0))])
	lines.append("Visits: loved %d · enjoyed %d · fine %d · didn't enjoy %d%s" % [int(verdicts.get("loved", 0)), int(verdicts.get("enjoyed", 0)), int(verdicts.get("fine", 0)), int(verdicts.get("didnt", 0)), (" · memories failed %d" % memories_failed) if memories_failed > 0 else ""])
	lines.append("")
	lines.append("[b]THE STORY[/b]")
	lines.append("Opening: %s · recap %s" % [("loading %ds%s" % [int(story["loading_seconds"]), (" (tent: %s)" % story["loading_tent"]) if story.has("loading_tent") else ""]) if story.has("loading_seconds") else "no loading screen",
		("%s (%s)" % [story["recap_style"], story.get("recap_by", "?")]) if story.has("recap_style") else "none"]
		+ ((" · faces beside the beats %d, on the card %d (of %d kept)" % [story["recap_faces"].get("beats", []).size(), story["recap_faces"].get("card", []).size(), int(story["recap_faces"].get("kept", 0))]) + (" (the owner's own face)" if bool(story["recap_faces"].get("own", false)) else "") if story.has("recap_faces") else "")
		+ ((" · cut to the internet: %s" % story["recap_online"]) if str(story.get("recap_online", "")) != "" else "")
		+ opening_sound_text(story)
		+ ((" · model warmed up at the title: %s" % warm_up_text(story["warm_up"])) if story.get("warm_up", {}) is Dictionary and not story.get("warm_up", {}).is_empty() else ""))
	if story.get("opening_steps", {}) is Dictionary and not (story.get("opening_steps", {}) as Dictionary).is_empty():  # (a new bar: how long each step of making it took, visit.gd _step_done)
		lines.append("Making the bar: %s · %s" % [span_text(total_seconds(story["opening_steps"])), opening_steps_text(story["opening_steps"])])
	if story.get("cast_board", {}) is Dictionary and not (story.get("cast_board", {}) as Dictionary).is_empty():  # (a new bar's casting reveals, ui/cast_board.gd)
		lines.append("The cast board: " + cast_board_text(story["cast_board"]))
	if not art.is_empty():
		lines.append("Art: images %d · drawn in code %d · lit by the hour %d%s · words in pixels %d · poses %d · glasses raised %d · mouthfuls %d · the owner: poured %d, carried %d, stirred %d, waved %d%s" % [art.get("images", []).size(), art.get("drawn", []).size(), int(art.get("lit", 0)),
			(" (a bulb's pool +%.1f steps over the counter's end)" % float(art["pools"])) if art.has("pools") else "", int(art.get("pixel_words", 0)), poses, int(gestures.get("drink", 0)), int(gestures.get("eat", 0)),
			int(gestures.get("pour", 0)), int(gestures.get("carry", 0)), int(gestures.get("cook", 0)), int(gestures.get("wave", 0)),
			(" · BROKEN %s" % ", ".join(PackedStringArray(art["broken"]))) if not art.get("broken", []).is_empty() else ""])
	if not portraits.is_empty():
		lines.append(portraits_text())
	if not stings.is_empty():
		lines.append(stings_text())
	lines.append(sound_text())
	if not clipart.is_empty():
		lines.append(clipart_text())
	if not keepsakes.is_empty():
		lines.append(keepsakes_text())
	if not socials.is_empty():
		lines.append(socials_text())
	if not recorder.is_empty():
		lines.append(recorder_text())
	if not replays.is_empty():
		lines.append(replays_text())
	if not outtakes.is_empty():
		lines.append(outtakes_text())
	if not films.is_empty():
		lines.append(films_text())
	if not shared.is_empty():
		lines.append(shared_text())
	if art.get("street", {}) is Dictionary and not art.get("street", {}).is_empty():
		var tonights: Dictionary = art["street"]
		lines.append("Street: lamps %d · stars %d · moon %s · road %s" % [int(tonights.get("lamps", 0)), int(tonights.get("stars", 0)), str(tonights.get("moon", "?")), str(tonights.get("road", "?"))])
	lines.append("Diary: %s" % (("stamp %s (%s)" % [story.get("diary_stamp", "?"), story.get("diary_by", "?")]) if story.has("diary_by") else "not yet"))
	if story.get("titles", {}) is Dictionary and not story.get("titles", {}).is_empty():  # (next time's titles to choose from, drafted at 3am)
		var drafted: Dictionary = story["titles"]
		lines.append("Titles: %s (by the %s)%s" % [" | ".join(PackedStringArray(drafted.get("titles", []))), drafted.get("by", "?"),
			(" · Korean dropped, not words the game knows: %s" % ", ".join(PackedStringArray(drafted["dropped_hangul"]))) if not drafted.get("dropped_hangul", []).is_empty() else ""])
	if story.get("show", {}) is Dictionary and not story.get("show", {}).is_empty():  # the show's seasons (rules/show_seasons.gd)
		var on_air: Dictionary = story["show"]
		lines.append("Season: %s%s%s%s%s" % [on_air.get("place", "?"), (" · on " + str(on_air["rung"])) if on_air.has("rung") else "", (" · " + str(on_air["moved"])) if on_air.has("moved") else "", (" · the season before tonight: %s" % on_air["so_far"]) if str(on_air.get("so_far", "")) != "" else "",
			(" · %s%s" % [on_air["verdict"], (", looked back on (%d episodes)" % int(on_air["looked_back"])) if on_air.has("looked_back") else ""]) if on_air.has("verdict") else (" · the verdict at closing" if bool(on_air.get("finale", false)) else "")])
	if story.get("show", {}) is Dictionary and story.get("show", {}).has("on_air"):  # (where it goes out, and who films it: rules/channels.gd)
		var crew := str(story["show"].get("crew", "?"))
		if crew.begins_with("The "):  # (mid-sentence: "filmed by the channel's camera")
			crew = "the " + crew.substr(4)
		lines.append("On air: %s · filmed by %s%s%s" % [story["show"]["on_air"], crew,
			(" · cast tonight: %s, the owner's %s (@%s, by the %s)" % [story["relative"]["name"], story["relative"]["relation"], story["relative"]["handle"], story["relative"]["by"]]) if story.get("relative", {}) is Dictionary and not story.get("relative", {}).is_empty() else "",
			(" · booked tonight: %s (by the %s)" % [story["booked"]["channel"], story["booked"]["by"]]) if story.get("booked", {}) is Dictionary and not story.get("booked", {}).is_empty() else ""])
	if story.get("setup", {}) is Dictionary and not story.get("setup", {}).is_empty():  # (a new bar: the PD, or the crew, set the show up: rules/setup_choices.gd)
		var setup: Dictionary = story["setup"]
		lines.append("Setup: the show starts on %s (the %s's)%s" % [setup.get("rung", "?"), "crew" if str(setup.get("by", "pd")) == "crew" else "PD",
			(" · " + str(setup["changes"])) if str(setup.get("changes", "")) != "" else " · the game's picks otherwise"])
	if story.get("season_setup", {}) is Dictionary and not story.get("season_setup", {}).is_empty():  # (3am after a finale: this season set up)
		var season_setup: Dictionary = story["season_setup"]
		lines.append("Season set up (by the %s, after the finale): %s" % ["crew" if str(season_setup.get("by", "pd")) == "crew" else "PD", season_setup.get("words", "?")])
	if story.get("faces", {}) is Dictionary and not story.get("faces", {}).is_empty():  # (a new bar: faces of their own, ai/portrait_maker.gd)
		lines.append(faces_text(story["faces"]))
	if story.get("faces_recast", {}) is Dictionary and not story.get("faces_recast", {}).is_empty():  # (the PD, before tonight)
		lines.append(recast_text(story["faces_recast"]))
	if story.get("faces_after", {}) is Dictionary and not story.get("faces_after", {}).is_empty():  # (after closing: the regulars without one)
		lines.append("Faces of their own after closing: " + after_closing_text(story["faces_after"]) + comfy_text(story["faces_after"]) + shoot_text(story["faces_after"]) + put_off_text(story["faces_after"]))
	if story.has("cliffhanger"):
		lines.append("Cliffhanger: %s · %s" % [story["cliffhanger"], "came true!" if bool(story.get("cliffhanger_answered", false)) else "not yet"])
	if story.has("guest"):
		lines.append("Booked guest: " + booked_text(story["guest"]))
	lines.append("")
	lines.append_array(ratings_lines())
	lines.append("")
	lines.append("[b]TV CAPTIONS[/b]")
	lines.append("Shown %d%s%s" % [captions_total(), (" · " + caption_counts()) if not captions.is_empty() else "", (" · held back %d" % captions_held_back) if captions_held_back > 0 else ""])
	lines.append("Captions' words: the AI's %d written ahead (%d turned down) · shown in the AI's %d, the game's %d" % [int(caption_words.get("written", 0)),
		int(caption_words.get("turned_down", 0)), int(caption_words.get("shown_ai", 0)), int(caption_words.get("shown_game", 0))])
	var shown_reactions := 0
	for mood in reactions_shown:
		shown_reactions += int(reactions_shown[mood])
	lines.append("Reactions: asked %d · shown %d%s · none %d · dropped %d · put off (busy) %d, never asked %d" % [reactions_asked, shown_reactions,
		(" (" + ", ".join(PackedStringArray(reactions_shown.keys().map(func(k): return "%s %d" % [k, int(reactions_shown[k])]))) + ")") if not reactions_shown.is_empty() else "",
		reactions_none, reactions_dropped, reactions_put_off, reactions_skipped])
	lines.append("Moment sizes (a caption at %d+): %s" % [Captions.REACTION_MIN_SIZE, " · ".join(PackedStringArray(["1", "2", "3", "4", "5"].map(func(k): return "%s: %d" % [k, int(reaction_sizes.get(k, 0))]))) if not reaction_sizes.is_empty() else "(none asked yet)"])
	lines.append("Big moments from: %s" % (" · ".join(PackedStringArray(["light", "deep", "other"].filter(func(k): return moments_from.has(k)).map(func(k): return "%s talk (%s)" % [k, counts_text(moments_from[k])]))) if not moments_from.is_empty() else "(none yet)"))
	lines.append("")
	lines.append("[b]FOOD AND THE MENU[/b]")
	if story.has("menu_by"):
		lines.append("Menu: chosen by the %s · its own: %s" % [story["menu_by"], ", ".join(PackedStringArray(story.get("menu_own", [])))])
	if story.has("menu_change"):
		var change: Dictionary = story["menu_change"]
		lines.append("Menu change: %s off, %s on (by the %s)" % [change.get("out", ""), change.get("in", ""), change.get("by", "")])
	var house := signature_orders()
	if not house.is_empty() or story.has("signatures_by"):
		lines.append("Signature dishes: %s%s" % [" · ".join(PackedStringArray(house.keys().map(func(d): return "%s %d ordered" % [d, int(house[d])]))) if not house.is_empty() else "none",
			(" (new tonight, by the %s)" % story["signatures_by"]) if story.has("signatures_by") else ""])
	lines.append("Menu board opened: %d" % menu_opened)
	lines.append("Drinking too much: dozed off on the counter %d, rang an ex %d, piggybacked home %d" % [dozed_off, drunk_calls, piggybacks])
	lines.append("Orders %d first, %d more%s · %s" % [first_orders, extra_orders, ((" · sides added %d" % sides_added) if sides_added > 0 else "") + ((" · unsaid dropped %d" % unsaid_dropped) if unsaid_dropped > 0 else "") + ((" · wished for, then ordered %d" % wishes_ordered) if wishes_ordered > 0 else ""), counts_text(ordered) if not ordered.is_empty() else "nothing yet"])
	if not specials.is_empty():
		lines.append("Specials: %s · cravings given %d" % [" · ".join(PackedStringArray(specials.map(func(id): return "%s %d ordered" % [id, int(ordered.get(id, 0))]))), cravings])
	if not sold_out.is_empty():
		lines.append("Sold out: %s · asked for anyway %d" % [", ".join(PackedStringArray(sold_out)), int(rejections.get("sold out", 0))])
	lines.append("Dishes cooked %d · on the stove now %d" % [dishes_cooked, cooking])
	lines.append("Wait for food: avg %d min, longest %d" % [roundi(average(food_waits)), roundi(longest(food_waits))])
	lines.append(owner_moves_text())
	lines.append("")
	lines.append("[b]AI[/b]")
	lines.append("Calls %d · avg %.1fs, longest %.1fs" % [ai_calls, average(ai_seconds), longest(ai_seconds)])
	var setting_up: Array = ["menu", "signatures", "menu_change", "recap", "bar_name", "bar_look", "cat_name", "owner", "founding_regular", "hangul"].filter(func(p): return calls_by.has(p))
	if not setting_up.is_empty():
		lines.append("Getting ready: %s" % " · ".join(PackedStringArray(setting_up.map(func(p): return "%s %d" % [p, int(calls_by[p])]))))
	lines.append("Voice busy %d%% · someone waiting for it %d%%" % [percent(voice_busy_seconds, real_seconds), percent(waiting_on_voice_seconds, real_seconds)])
	lines.append("Rejected replies %d%s" % [rejected, (": " + rejection_text()) if rejected > 0 else ""])
	lines.append("Gave up %d%s · out-of-date lines redone %d" % [gave_up,
		(" (" + ", ".join(PackedStringArray(gave_up_by.keys().map(func(k): return "%s %d" % [k, int(gave_up_by[k])]))) + ")") if not gave_up_by.is_empty() else "", stale_redone])
	lines.append("")
	lines.append("[b]HOW IT RAN[/b]")
	lines.append_array(ran_lines())
	lines.append("")
	lines.append("[b]EVERYTHING THAT HAPPENED[/b]")
	lines.append(counts_text(event_counts) if not event_counts.is_empty() else "(nothing yet)")
	lines.append("")
	lines.append("Real time tonight: %d:%02d" % [floori(real_seconds / 60.0), int(real_seconds) % 60])
	return "\n".join(lines)


## Portraits tonight: whose were their own, the nearest there was, or none, and hovers seen.
func portraits_text() -> String:
	var cat := ""
	if portraits.has("cat_face"):
		cat = " · the cat's face, seen %d" % int(portraits.get("cat_seen", 0))
	elif portraits.has("cat_none"):
		cat = " · the cat: NO FACE"
	return "Portraits: %smatched %d · fallback %d%s · seen in a hover %d%s" % [("their own %d · " % int(portraits["own"])) if int(portraits.get("own", 0)) > 0 else "", int(portraits.get("matched", 0)), int(portraits.get("fallback", 0)),
		(" · NONE %d" % int(portraits["none"])) if int(portraits.get("none", 0)) > 0 else "", int(portraits.get("seen", 0)), cat] + people_cards_text()


## The people's hover cards opened tonight (29 Nov: a card beside the face), whose: " · cards
## opened: customers 3, the owner 1, the cat 0" ("" for none).
func people_cards_text() -> String:
	var opened := 0
	for kind in PEOPLE_CARDS:
		opened += int(portraits.get("card_" + kind, 0))
	if opened == 0:
		return ""
	return " · cards opened: " + ", ".join(PackedStringArray(PEOPLE_CARDS.map(func(kind): return "%s %d" % [PEOPLE_CARDS_SAID[kind], int(portraits.get("card_" + kind, 0))])))


## A person's hover card opened (visit.gd: a customer's, the owner's or the cat's).
func person_card_opened(kind: String) -> void:
	portraits["card_" + kind] = int(portraits.get("card_" + kind, 0)) + 1


const PEOPLE_CARDS := ["customer", "owner", "cat"]
const PEOPLE_CARDS_SAID := {"customer": "customers", "owner": "the owner", "cat": "the cat"}


## Faces of their own made as the bar opened (visit.gd _cast_owner_face): the owner's, or why they
## keep the library's; the pictures made and failed, the casting rounds, ComfyUI and how long.
## A new bar's steps and how long each took, in order: "owner 12s · sign 4s · faces 2m08s", then
## what was shown once it was made, not part of making it: "· then the series opener shown 19s".
## Tonight's weather turning: "The weather turned at 1:20am: snow starting to fall on the tarp".
static func weather_turn_text(turn: Dictionary) -> String:
	return "The weather turned at %s: %s" % [NightRules.clock_text(int(turn.get("at", 0))), str(turn.get("to", ""))]


## A new bar's cast board, as it went (ui/cast_board.gd counts): "7 cards revealed, 5 shown again
## (meeting the cast), 2 hovered, 3 waiting at once at most".
static func cast_board_text(c: Dictionary) -> String:
	return "%d cards revealed, %d shown again (meeting the cast), %d hovered, %d waiting at once at most" % [int(c.get("revealed", 0)), int(c.get("again", 0)),
		int(c.get("hovered", 0)), int(c.get("queued_most", 0))]


static func opening_steps_text(steps: Dictionary) -> String:
	var parts: Array = []
	var shown: Array = []
	for step in steps:
		if SHOWN_STEPS.has(step):
			shown.append("then %s %s" % [SHOWN_STEPS[step], span_text(float(steps[step]))])
		else:
			parts.append("%s %s" % [step, span_text(float(steps[step]))])
	return " · ".join(PackedStringArray(parts + shown))


## The steps timed with the rest that are the bar being shown, not made (the loading screen's gone
## by then): left out of the total. The series opener plays for about 19s, the same every time
## (18.82s on both new bars on the 26th), and was counted as making the bar.
const SHOWN_STEPS := {"recap": "the series opener shown"}


## The steps' seconds added up: how long the bar took to make (what's shown after it left out).
static func total_seconds(steps: Dictionary) -> float:
	var total := 0.0
	for step in steps:
		if not SHOWN_STEPS.has(step):
			total += float(steps[step])
	return total


## Seconds as "45s", or "3m27s" from a minute.
static func span_text(seconds: float) -> String:
	var whole := roundi(seconds)
	if whole < 60:
		return "%ds" % whole
	@warning_ignore("integer_division")
	return "%dm%02ds" % [whole / 60, whole % 60]


## The title screen's warm-up of the model (Game.warm_up_ai), for "Opening:": "loaded in 8s",
## "still going" (the bar opened before it was done) or "failed (why)".
static func warm_up_text(warm: Dictionary) -> String:
	if bool(warm.get("going", false)):
		return "still going"
	if bool(warm.get("ok", false)):
		return "loaded in %ds" % int(warm.get("seconds", 0.0))
	return "failed (%s)" % str(warm.get("why", "?"))


static func faces_text(faces: Dictionary) -> String:
	var rounds := (" · %d rounds" % int(faces["rounds"])) if int(faces.get("rounds", 1)) > 1 else ""
	var regulars := (" · " + regulars_faces_text(faces["regulars"])) if faces.get("regulars", {}) is Dictionary and not (faces.get("regulars", {}) as Dictionary).is_empty() else ""
	if str(faces.get("owner", "")) == "own":
		return "Faces of their own: the owner's (picked by the %s, score %.3f)%s%s" % ["PD" if str(faces.get("by", "")) == "pd" else "game", float(faces.get("score", 0.0)), comfy_text(faces, rounds), regulars]
	return "Faces of their own: the owner keeps the library's (%s)%s%s" % [faces.get("why", "?"), comfy_text(faces), regulars]


## The regulars' faces made in a gap (visit.gd _cast_regulars): their own, the library's (none
## clean enough, or none made), and still to do; or why none were tried.
static func regulars_faces_text(regulars: Dictionary) -> String:
	if regulars.has("why"):
		return "the regulars keep the library's faces for now (%s, %d waiting)" % [regulars["why"], int(regulars.get("waiting", 0))]
	var left := (", %d still to do" % int(regulars["left"])) if int(regulars.get("left", 0)) > 0 else ""
	var again := (", %d again next night (no photos came out)" % int(regulars["again"])) if int(regulars.get("again", 0)) > 0 else ""  # (visit.gd FACE_NIGHTS)
	var best: Array = regulars.get("best", [])  # (each one's cleanest casting photo, in order: over PortraitRules.CLEAN_ENOUGH is the library's)
	var scores := (" · their best photos %s" % ", ".join(PackedStringArray(best.map(func(v): return "%.3f" % float(v))))) if not best.is_empty() else ""
	return "the regulars' own %d, the library's %d%s%s (%s)%s" % [int(regulars.get("own", 0)), int(regulars.get("library", 0)), again, left, ", ".join(PackedStringArray(regulars.get("names", []))), scores]


## After closing (visit.gd _faces_after_closing): the regulars' new faces (if any were to do), and
## the TV moods of faces of their own (_make_moods), or why neither was made.
static func after_closing_text(after: Dictionary) -> String:
	var parts: Array = []
	if after.has("why"):
		parts.append(regulars_faces_text(after))
		if int(after.get("moods_waiting", 0)) > 0:
			parts.append("%d faces of their own still the calm face in every mood" % int(after["moods_waiting"]))
		return " · ".join(PackedStringArray(parts))
	if after.has("owner"):  # (an owner who'd never had one: bar/faces.gd cast_owner_after)
		parts.append("the owner's: their own" if str(after["owner"]) == "own" else "the owner's: none came out, tried again next time")
	if after.has("own") or after.has("library"):
		parts.append(regulars_faces_text(after))
	if after.get("moods", {}) is Dictionary and not (after.get("moods", {}) as Dictionary).is_empty():
		parts.append(moods_text(after["moods"]))
	return " · ".join(PackedStringArray(parts))


## The pictures shown on the summary page as they were made after closing (visit.gd _show_shoot),
## "" for none: " · 7 shown on the summary page as they came out".
static func shoot_text(after: Dictionary) -> String:
	var shown := int(after.get("shown", 0))
	return (" · %d shown on the summary page as %s came out" % [shown, "it" if shown == 1 else "they"]) if shown > 0 else ""


## The PD's "Do it another time" (visit.gd _put_off_faces), "" if it wasn't pressed: " · put off by
## the PD after 4 pictures (the rest next time)".
static func put_off_text(after: Dictionary) -> String:
	if not after.has("put_off"):
		return ""
	var done := int(after["put_off"])
	return " · put off by the PD after %d %s (the rest next time)" % [done, "picture" if done == 1 else "pictures"]


## Faces of their own's TV moods made tonight: kept, the calm face's, who's still to do.
static func moods_text(moods: Dictionary) -> String:
	var left := (", %d still to do" % int(moods["left"])) if int(moods.get("left", 0)) > 0 else ""
	if int(moods.get("given_up", 0)) > 0:  # (tried visit.gd MOOD_NIGHTS nights, scoring badly: the calm face's for good)
		left = ", %d given up for good" % int(moods["given_up"]) + left
	return "their moods: %d kept, %d the calm face's%s (%s)" % [int(moods.get("kept", 0)), int(moods.get("stood_in", 0)), left, ", ".join(PackedStringArray(moods.get("names", [])))]


## What the PD did recasting regulars' faces before tonight (visit.gd _open_recast).
static func recast_text(recast: Dictionary) -> String:
	var picked: Array = recast.get("picked", [])
	return "Faces recast by the PD before tonight: %d %s of photos, %s%s" % [int(recast.get("shot", 0)), "round" if int(recast.get("shot", 0)) == 1 else "rounds",
		("new faces for " + ", ".join(PackedStringArray(picked))) if not picked.is_empty() else "none picked (they kept theirs)", comfy_text(recast)]


## The pictures made and failed, ComfyUI (started and stopped by the game, or already running)
## and how long, for a gap's faces (rounds: the owner's casting rounds, after the pictures).
static func comfy_text(faces: Dictionary, rounds: String = "") -> String:
	var made := " · %d made, %d failed" % [int(faces.get("made", 0)), int(faces.get("failed", 0))] if faces.has("made") else ""
	if made != "" and int(faces.get("retries", 0)) > 0:  # (a mood's second seed, its first scoring badly: portrait_maker.gd redraw)
		made += " (%d a mood's second try)" % int(faces["retries"])
	if made != "" and int(faces.get("cancelled", 0)) > 0:  # (given up on after PICTURE_SECONDS and taken off ComfyUI's queue: a slow GPU, 26 Nov)
		made += " (%d given up on)" % int(faces["cancelled"])
	if made != "" and faces.has("planned") and int(faces.get("made", 0)) < int(faces["planned"]):  # (visit.gd _note_fewer says why)
		made += " of about %d planned" % int(faces["planned"])
	var broke := ""  # (portrait_maker.gd: a picture stuck or ComfyUI gone, restarted once, then the shoot ended: 30 Nov)
	if int(faces.get("stuck", 0)) > 0:
		broke += " · ComfyUI STUCK %d %s" % [int(faces["stuck"]), "time" if int(faces["stuck"]) == 1 else "times"]
	if int(faces.get("gone", 0)) > 0:
		broke += " · ComfyUI GONE (crashed or not answering) %d %s" % [int(faces["gone"]), "time" if int(faces["gone"]) == 1 else "times"]
	if int(faces.get("restarts", 0)) > 0:
		broke += " · restarted once"
	if str(faces.get("ended", "")) != "":
		broke += " · the SHOOT ENDED EARLY"
	if faces.has("ram_free_gb"):  # (the PC's memory as ComfyUI started: portrait_maker.gd _note_memory)
		broke += " · PC RAM %.1f GB free%s" % [float(faces["ram_free_gb"]), " (LOW)" if float(faces["ram_free_gb"]) < PortraitMaker.MEMORY_LOW_GB else ""]
	if faces.has("commit_free_gb"):
		broke += ", commit %.1f GB free%s" % [float(faces["commit_free_gb"]), " (LOW)" if float(faces["commit_free_gb"]) < PortraitMaker.MEMORY_LOW_GB else ""]
	if faces.has("pagefile_gb"):
		broke += ", pagefile %.1f GB" % float(faces["pagefile_gb"])
	var comfy := ""
	if bool(faces.get("fake", false)):
		comfy = " · the test's pictures"
	elif bool(faces.get("already", false)):
		comfy = " · ComfyUI was already running%s" % ("" if not faces.has("unloaded") else (" (its models unloaded after)" if bool(faces["unloaded"]) else " (its models NOT UNLOADED)"))
	elif bool(faces.get("started", false)):
		comfy = " · ComfyUI started and %s" % ("stopped" if bool(faces.get("stopped", false)) else "NOT STOPPED")
	var start := (" in %.1fs" % (int(faces["start_ms"]) / 1000.0)) if faces.has("start_ms") and comfy.begins_with(" · ComfyUI started") else ""  # (process started to answering)
	if start != "":
		comfy = comfy.replace(" · ComfyUI started", " · ComfyUI started" + start)
	if faces.has("switches") and comfy.begins_with(" · ComfyUI started"):  # (its memory switches: portrait_maker.gd MEMORY_SWITCHES)
		comfy += " (memory switches %s)" % ("on" if str(faces["switches"]) == "on" else ("some REFUSED: " + str(faces.get("refused", "?"))) if str(faces["switches"]) == "some" else "REFUSED: started without them")
	if faces.has("te_file"):  # (which text encoder file it was given: portrait_maker.gd text_encoder_in, the 8-bit copy when it's there)
		comfy += " · the 8-bit text encoder file" if str(faces["te_file"]) == "8-bit" else " · the FULL-SIZE text encoder file (no 8-bit copy: tools/make_small_text_encoder.bat)"
	if faces.has("te_mb"):  # (what ComfyUI's log says it loaded: portrait_maker.gd loaded_models; full size is the 8-bit switch ignored, 29 Nov)
		comfy += " · text encoder %.1f GB%s" % [int(faces["te_mb"]) / 1024.0, " (FULL SIZE)" if int(faces["te_mb"]) > PortraitMaker.TEXT_ENCODER_MAX_MB and not str(faces.get("te_dtype", "")).begins_with("float8") else (" (at %s)" % faces["te_dtype"]) if faces.has("te_dtype") else ""]
	if faces.has("te_device") and not bool(faces.get("fake", false)):  # (where it ran: portrait_maker.gd text_encoder_device, the CPU when it won't fit beside the image model, 1 Dec; not for the test's pictures)
		comfy += (" · text encoder on the CPU" if str(faces["te_device"]) == "cpu" else " · text encoder on the card") + {"auto": " (auto)", "cpu": " (set to CPU)", "card": " (set to card)"}.get(str(faces.get("te_setting", "")), "")
	if faces.has("encoded") or faces.has("reused"):  # (each picture's prompt, from its history: reused from ComfyUI's cache, --cache-lru, Stage 3b)
		comfy += " · %d %s encoded, %d reused" % [int(faces.get("encoded", 0)), "prompt" if int(faces.get("encoded", 0)) == 1 else "prompts", int(faces.get("reused", 0))]
	if faces.has("comfy_ram_peak_gb"):  # (ComfyUI's own RAM after each picture: whether the cache makes it climb)
		comfy += " · ComfyUI's RAM " + PortraitMaker.ram_text(faces)
	if bool(faces.get("dynamic", false)):  # (off for both files since 29 Nov, night 23: on, the GPU down to 1.4 GB free and a picture 42s)
		comfy += " · its DYNAMIC VRAM loader ON"
	if faces.has("gpu_low_gb"):  # (the least free on the GPU while making: under GPU_LOW_GB spills into the PC's RAM)
		comfy += " · GPU lowest free %.1f GB%s" % [float(faces["gpu_low_gb"]), " (SPILLING into the PC's RAM)" if float(faces["gpu_low_gb"]) < PortraitMaker.GPU_LOW_GB else ""]
	if faces.has("ollama_gone"):  # (Ollama asked to let go of the GPU first: ai.gd let_go)
		comfy += " · Ollama %s" % (("let go in %.1fs" % (int(faces.get("ollama_ms", 0)) / 1000.0)) if bool(faces["ollama_gone"]) else "STILL LOADED after %.0fs" % (int(faces.get("ollama_ms", 0)) / 1000.0))
	if faces.has("titles_ms"):  # (the AI's episode titles waited for before Ollama let go: visit.gd _let_ai_go, 1 Dec)
		comfy += " · waited %.1fs for the AI's titles first" % (int(faces["titles_ms"]) / 1000.0)
	if bool(faces.get("early", false)):  # (started while the bar was made: portrait_maker.gd launch)
		comfy += " · started early, %.1fs waited for it" % (int(faces.get("waited_ms", 0)) / 1000.0)
	var took := (" · %ds" % int(faces["seconds"])) if faces.has("seconds") else ""
	var gpu := (" · on the GPU %.1fs" % (int(faces["gpu_ms"]) / 1000.0)) if faces.has("gpu_ms") else ""  # (ComfyUI's own time making them)
	if gpu != "" and faces.has("first_ms"):
		gpu += " (first picture %.1fs: the model loading)" % (int(faces["first_ms"]) / 1000.0)
	var split := (" · split in %.1fs" % (int(faces["split_ms"]) / 1000.0)) if int(faces.get("split_ms", 0)) > 0 else ""  # (portrait_maker.gd: the splits' time, on the CPU, alongside the next picture)
	return made + rounds + comfy + broke + took + gpu + split


## Faces on the captions tonight: beside them and zooms, and which faces.
func stings_text() -> String:
	return "Faces on captions: beside %d · zooms %d · in the mood %d · calm %d · calm standing in %d · the cat's %d%s" % [int(stings.get("beside", 0)), int(stings.get("zoom", 0)),
		int(stings.get("mood", 0)), int(stings.get("calm", 0)), int(stings.get("stood_in", 0)), int(stings.get("cat", 0)), (" · NONE %d" % int(stings["none"])) if int(stings.get("none", 0)) > 0 else ""]


## Tonight's sound: the cues by sound (the tent's and the Effects'), how many weren't heard, the
## mixing (ducked, cut off, waited, dropped and why), and what happened with no sound yet.
func sound_text() -> String:
	var played: Dictionary = sound.get("played", {})
	var total := 0
	var tent := 0
	for each in played:
		total += int(played[each])
		if not Ambience.STINGS.has(str(each)):
			tent += int(played[each])
	var by_sound := played.keys()
	by_sound.sort_custom(func(a, b): return int(played[a]) > int(played[b]) or (int(played[a]) == int(played[b]) and str(a) < str(b)))
	var dropped: Dictionary = sound.get("dropped", {})
	var dropped_all := 0
	for why in dropped:
		dropped_all += int(dropped[why])
	var silent: Array = []
	for kind in event_counts:
		if SoundCues.EVENTS.get(kind, []).is_empty():
			silent.append(kind)
	silent.sort_custom(func(a, b): return int(event_counts[a]) > int(event_counts[b]) or (int(event_counts[a]) == int(event_counts[b]) and str(a) < str(b)))
	var silent_all := 0
	for kind in silent:
		silent_all += int(event_counts[kind])
	var said := "Sound: cues %d (the tent %d · effects %d)%s%s · ducked %d · cut off %d · waited for a gap %d · dropped %d%s · events with no sound %d%s" % [total, tent, total - tent,
		(": " + ", ".join(PackedStringArray(by_sound.map(func(each): return "%s %d" % [each, int(played[each])])))) if total > 0 else "",
		(" · not heard %d" % int(sound["muted"])) if int(sound.get("muted", 0)) > 0 else "",
		int(sound.get("ducked", 0)), int(sound.get("cut", 0)), int(sound.get("delayed", 0)), dropped_all,
		(" (%s)" % ", ".join(PackedStringArray(dropped.keys().map(func(why): return "%s %d" % [{"busy": "a bigger one playing", "repeat": "the same again", "gap": "too many at once"}.get(why, why), int(dropped[why])])))) if dropped_all > 0 else "",
		silent_all, (" (%s)" % ", ".join(PackedStringArray(silent.slice(0, 6).map(func(kind): return "%s %d" % [kind, int(event_counts[kind])])))) if silent_all > 0 else ""] + ((" · power cuts in silence %d" % int(sound["power_cut"])) if int(sound.get("power_cut", 0)) > 0 else "")
	return said + sound_files_text(sound.get("files", {})) + card_sounds_text(sound) + voices_text(sound.get("voices", {})) + spoken_text(sound.get("spoken", {})) + music_text(sound.get("music", {})) + background_text(sound.get("background", {}))


## The Sound line's part on the voices (sound/babble.gd's counts), "" for none: " · voices: 12
## people, 140 lines babbled (on camera 30, the wide shot 20, murmured 90), 1,900 syllables, 8 cut short".
static func voices_text(voices: Dictionary) -> String:
	if int(voices.get("lines", 0)) == 0:
		return ""
	return " · voices: %d people, %d lines babbled (on camera %d, the wide shot %d, murmured %d), %d syllables, %d cut short" % [int(voices.get("voices", 0)),
		int(voices["lines"]), int(voices.get("on camera", 0)), int(voices.get("the wide shot", 0)), int(voices.get("murmured", 0)), int(voices.get("syllables", 0)), int(voices.get("cut", 0))]


## The Sound line's part on the AI voices (sound/spoken.gd's counts), "" when they weren't
## wanted: " · AI voices: 40 lines said (on camera 12, the wide shot 8, off camera 20), 180s of
## speech, made in 2.8s a line on average... (0.4s a line waited for, 2 too late: babbled)", or
## " · AI voices: none (why)".
static func spoken_text(spoken: Dictionary) -> String:
	if spoken.has("off") and int(spoken.get("voiced", 0)) == 0:
		return " · AI voices: none (%s)" % str(spoken["off"])
	if int(spoken.get("voiced", 0)) == 0 and int(spoken.get("late", 0)) == 0:
		return ""
	var made := maxi(int(spoken.get("made", 0)), 1)
	return " · AI voices: %d lines said (on camera %d, the wide shot %d, off camera %d), %.0fs of speech, %.1fs to make a line on average%s%s%s%s%s%s%s" % [
		int(spoken.get("voiced", 0)), int(spoken.get("on camera", 0)), int(spoken.get("the wide shot", 0)), int(spoken.get("off camera", 0)),
		float(spoken.get("seconds", 0.0)), int(spoken.get("made_ms", 0)) / 1000.0 / made,
		(", its first sound in %.1fs" % (int(spoken["first_ms"]) / 1000.0 / made)) if spoken.has("first_ms") else "",
		(", at %sx" % String.num(float(spoken["speed"]), 2)) if spoken.has("speed") else "",
		(", %d waited for (%.1fs each)" % [int(spoken["waited"]), int(spoken.get("waited_ms", 0)) / 1000.0 / int(spoken["waited"])]) if int(spoken.get("waited", 0)) > 0 else "",
		(", %d too late (babbled)" % int(spoken["late"])) if int(spoken.get("late", 0)) > 0 else "",
		(", %d paused mid-line%s" % [int(spoken["stalled"]), (" (%.2fs each)" % (int(spoken["stalled_ms"]) / 1000.0 / int(spoken["stalled"]))) if spoken.has("stalled_ms") else ""]) if int(spoken.get("stalled", 0)) > 0 else "",
		(", %d failed" % int(spoken["failed"])) if int(spoken.get("failed", 0)) > 0 else "",
		(", MOSS started in %.1fs" % (int(spoken["start_ms"]) / 1000.0)) if spoken.has("start_ms") else ""]


## The Sound line's part on the game going quiet while its window was behind another (Game's
## quiet_counts: sound/background_quiet.gd), "" for never: " · quiet in the background 2 times, 305s in all".
static func background_text(background: Dictionary) -> String:
	var times := int(background.get("times", 0))
	if times == 0:
		return ""
	return " · quiet in the background %d %s, %.0fs in all" % [times, "time" if times == 1 else "times", float(background.get("seconds", 0.0))]


## The Sound line's part on the sounds' files (sound/sound_files.gd counts): " · sounds from files 120 (0.4s), made in code 0".
static func sound_files_text(files: Dictionary) -> String:
	if files.is_empty():
		return ""
	var missing: Array = files.get("missing", [])
	return " · sounds from files %d (%.1fs), made in code %d%s" % [int(files.get("files", 0)), int(files.get("ms", 0)) / 1000.0, int(files.get("made", 0)),
		(" (%s)" % ", ".join(PackedStringArray(missing.slice(0, 6)))) if not missing.is_empty() else ""]


## The cards that play for more than a moment (sound/ambience.gd ring_phone, noraebang_doors),
## "" for neither: " · the phone: 2 calls, 5 rings, answered 1, rang out 1 · the noraebang's door 1".
static func card_sounds_text(counts: Dictionary) -> String:
	var said := ""
	var phone: Dictionary = counts.get("phone", {})
	if int(phone.get("calls", 0)) > 0:
		said += " · the phone: %d calls, %d rings, answered %d, rang out %d" % [int(phone["calls"]), int(phone.get("rings", 0)), int(phone.get("answered", 0)), int(phone.get("rang_out", 0))]
	if int(counts.get("noraebang", 0)) > 0:
		said += " · the noraebang's door %d" % int(counts["noraebang"])
	return said


## The tunes over the night's music tonight (songs as reactions), "" for none: " · music: over
## the night 2 (can_can 1, happy_birthday 1) · cut short 1 · not heard 2".
static func music_text(music: Dictionary) -> String:
	var over: Dictionary = music.get("over", {})
	var total := 0
	for tune in over:
		total += int(over[tune])
	if total == 0 and int(music.get("unknown", 0)) == 0:
		return ""
	var tunes := over.keys()
	tunes.sort_custom(func(a, b): return int(over[a]) > int(over[b]) or (int(over[a]) == int(over[b]) and str(a) < str(b)))
	return " · music: over the night %d%s%s%s%s" % [total,
		(" (%s)" % ", ".join(PackedStringArray(tunes.map(func(tune): return "%s %d" % [tune, int(over[tune])])))) if total > 0 else "",
		(" · cut short %d" % int(music["cut_short"])) if int(music.get("cut_short", 0)) > 0 else "",
		(" · not heard %d" % int(music["not_heard"])) if int(music.get("not_heard", 0)) > 0 else "",
		(" · no such tune %d" % int(music["unknown"])) if int(music.get("unknown", 0)) > 0 else ""] + music_moods_text(music.get("moods", {}))


## THE PD's line for the desk's BGM 선곡 (bar/bgm_desk.gd: Music's counts' "picks"): "BGM
## picks: 3 (the PD's 2, the crew's 1) · sad 2, warm 1 · stopped early 1 · not ready yet 1",
## or "BGM picks: none tonight".
static func bgm_text(music: Dictionary) -> String:
	var picks: Dictionary = music.get("picks", {})
	var by: Dictionary = picks.get("by", {})
	var total := int(by.get("pd", 0)) + int(by.get("crew", 0))
	var extra := ((" · stopped early %d" % int(picks["stopped"])) if int(picks.get("stopped", 0)) > 0 else "") + ((" · not ready yet %d" % int(picks["not_ready"])) if int(picks.get("not_ready", 0)) > 0 else "")
	if total == 0:
		return "BGM picks: none tonight" + extra
	var whose := PackedStringArray()
	for key in ["pd", "crew"]:
		if int(by.get(key, 0)) > 0:
			whose.append("%s %d" % ["the PD's" if key == "pd" else "the crew's", int(by[key])])
	return "BGM picks: %d (%s) ·%s%s" % [total, ", ".join(whose), music_moods_text(picks.get("moods", {})).trim_prefix(" · moods:"), extra]


## The PD's line for the desk's soundboard (bar/soundboard.gd: the sound counts' "soundboard"):
## "Soundboard: 3 (the PD's 2, the crew's 1) · boing 2, ding 1 · dropped by the mix 1 · heard at
## the counter 2 (said 2, taken up 1, gone stale 0)", or "Soundboard: none tonight". heard: the
## crew_sound hints [given, taken up] (a BGM pick heard counts too).
static func soundboard_text(board: Dictionary, heard: Array = [0, 0]) -> String:
	var by: Dictionary = board.get("by", {})
	var total := int(by.get("pd", 0)) + int(by.get("crew", 0))
	var said := "Soundboard: "
	if total == 0:
		said += "none tonight"
	else:
		var whose := PackedStringArray()
		for key in ["pd", "crew"]:
			if int(by.get(key, 0)) > 0:
				whose.append("%s %d" % ["the PD's" if key == "pd" else "the crew's", int(by[key])])
		var sounds: Dictionary = board.get("sounds", {})
		var names := sounds.keys()
		names.sort_custom(func(a, b): return int(sounds[a]) > int(sounds[b]) or (int(sounds[a]) == int(sounds[b]) and str(a) < str(b)))
		said += "%d (%s) · %s" % [total, ", ".join(whose), ", ".join(PackedStringArray(names.map(func(n): return "%s %d" % [n, int(sounds[n])])))]
	if int(board.get("keys", 0)) > 0:
		said += " · by key %d" % int(board["keys"])
	if int(board.get("dropped", 0)) > 0:
		said += " · dropped by the mix %d" % int(board["dropped"])
	if int(board.get("heard", 0)) > 0 or int(board.get("stale", 0)) > 0:
		said += " · heard at the counter %d (said %d, taken up %d, gone stale %d)" % [int(board.get("heard", 0)), int(heard[0]), int(heard[1]), int(board.get("stale", 0))]
	return said


## The tunes' moods tonight, the most first: " · moods: chaos 2, birthday 1" ("" for none).
static func music_moods_text(moods: Dictionary) -> String:
	if moods.is_empty():
		return ""
	var names := moods.keys()
	names.sort_custom(func(a, b): return int(moods[a]) > int(moods[b]) or (int(moods[a]) == int(moods[b]) and str(a) < str(b)))
	return " · moods: " + ", ".join(PackedStringArray(names.map(func(mood): return "%s %d" % [mood, int(moods[mood])])))


## The opening in sound (Ambience.open_up, visit.gd _end_loading), the show's theme and the
## music under the recap: " · in sound: a new bar, 12 sounds, crew captions 2 · theme: theme
## (Previously on…'s title card) · music under the recap: canon (melodrama)".
static func opening_sound_text(the_story: Dictionary) -> String:
	var said := ""
	var heard: Dictionary = the_story.get("opening_sounds", {}) if the_story.get("opening_sounds", {}) is Dictionary else {}
	if not heard.is_empty():
		said += " · in sound: %s, %d sounds%s, crew captions %d" % [heard.get("scene", "?"), int(heard.get("played", 0)), " (cut short)" if bool(heard.get("stopped", false)) else "", int(heard.get("captions", 0))]
	if the_story.get("theme", []) is Array and not (the_story.get("theme", []) as Array).is_empty():
		said += " · theme: " + ", ".join(PackedStringArray(the_story["theme"]))
	if str(the_story.get("recap_music", "")) != "":
		said += " · music under the recap: %s" % the_story["recap_music"]
	return said


## 3am's keepsakes: the end card (or why not), the diary's polaroids, the faces kept.
func keepsakes_text() -> String:
	return "Keepsakes: end card %s · polaroids %d · faces kept with the entry %d" % [str(keepsakes["end_card"]) if keepsakes.has("end_card") else ("NO FACE" if keepsakes.has("end_card_faceless") else "none"),
		int(keepsakes.get("polaroids", 0)), int(keepsakes.get("faces_kept", 0))]


## 3am's posts and comments: "Socials: posts 2 (words: AI 2, game 0) · pictures 1 (drawn 1) · viewer comments 3 (words: AI 2, game 1) · snapshots 3 of 4".
func socials_text() -> String:
	var snaps: Dictionary = socials.get("snapshots", {})
	var why := PackedStringArray()
	for count in [["failed", "FAILED"], ["over", "over the limit"], ["no_screen", "no screen"]]:
		if int(snaps.get(count[0], 0)) > 0:
			why.append("%s %d" % [count[1], int(snaps[count[0]])])
	return "Socials: posts %d (words: AI %d, game %d%s%s) · pictures %d (drawn %d, words alone %d) · viewer comments %s · snapshots %d of %d%s%s" % [int(socials.get("posts", 0)),
		int(socials.get("words_ai", 0)), int(socials.get("words_game", 0)), (", AI's TURNED DOWN %d" % int(socials["ai_turned_down"])) if int(socials.get("ai_turned_down", 0)) > 0 else "",
		(", hashtags out of the words %d" % int(socials["tags_from_words"])) if int(socials.get("tags_from_words", 0)) > 0 else "",
		int(socials.get("pictures", 0)), int(socials.get("drawn", 0)), int(socials.get("text", 0)), viewers_text(),
		int(snaps.get("taken", 0)), int(snaps.get("asked", 0)), (" (%s)" % ", ".join(why)) if not why.is_empty() else "",
		(" · NOT POSTED %d" % int(socials["dropped"])) if int(socials.get("dropped", 0)) > 0 else ""]


## The recorder, for the summary: "Recorder: 1,240 frames of 624x127 at 12 a second (async), read back
## 0.05 ms each (most 0.30), 30.4 MB held at most", or why it didn't.
func recorder_text() -> String:
	if int(recorder.get("no_screen", 0)) > 0:
		return "Recorder: off (no screen)"
	var taken := int(recorder.get("frames", 0))
	return "Recorder: %d frames of %s at %d a second (%s), read back %.2f ms each (most %.2f), %.1f MB held at most%s%s" % [taken, str(recorder.get("size", "?")),
		int(recorder.get("fps", 0)), str(recorder.get("readback", "?")), float(recorder.get("readback_us", 0)) / maxf(taken, 1.0) / 1000.0,
		float(recorder.get("most_readback_us", 0)) / 1000.0, float(recorder.get("held_bytes", 0)) / 1048576.0,
		(" · FAILED %d" % int(recorder["failed"])) if int(recorder.get("failed", 0)) > 0 else "", " · the bench ran" if recorder.has("bench") else ""] + heard_text()


## The recorder's sound (bar/sound_recorder.gd): how much was heard, and how often its count was set by the clock again.
func heard_text() -> String:
	if not recorder.has("heard_seconds"):
		return ""
	return " · its sound: %.0f s heard%s, timed afresh %d times" % [float(recorder["heard_seconds"]),
		(" (the front pair of %d)" % int(recorder["pairs"])) if int(recorder.get("pairs", 1)) > 1 else "", int(recorder.get("anchored", 0))]


## The replays, for the summary: "Replays: 3 (by itself 2, the PD's 1, the crew's 0; triple 1, skipped 0),
## the night held 19 s · none: no frames 0, too many 1, too soon 0, the desk waiting 2, no face 0, no listener 0 · by key 1".
func replays_text() -> String:
	var r := replays
	var played := int(r.get("auto", 0)) + int(r.get("desk", 0)) + int(r.get("crew", 0))
	return "Replays: %d (by itself %d, the PD's %d, the crew's %d; triple %d, skipped %d), the night held %.0f s · none: no frames %d, too many %d, too soon %d, the desk waiting %d, no face %d, no listener %d · by key %d" % [played,
		int(r.get("auto", 0)), int(r.get("desk", 0)), int(r.get("crew", 0)), int(r.get("triple", 0)), int(r.get("skipped", 0)), int(r.get("held_ms", 0)) / 1000.0,
		int(r.get("no_frames", 0)), int(r.get("too_many", 0)), int(r.get("too_soon", 0)), int(r.get("waiting", 0)), int(r.get("desk_no_face", 0)), int(r.get("desk_no_listener", 0)),
		int(r.get("keys", 0))] + tropes_text()


## The NG outtakes, for the summary: "Outtakes: 2 shown at 3am of 5 bloopers kept (skipped)", or "none".
## The videos: "Films: 41 cut, 6 kept with the bar, 6 with its sound (2 let go, 0 no frames)"; after a finale, how
## many of the season's were let go.
## Share ▸: "Shared: 2 (1 replay, 1 clip), 4 files saved".
func shared_text() -> String:
	var problems := []
	for what in ["no_picture", "no_film", "failed"]:
		if int(shared.get(what, 0)) > 0:
			problems.append("%d %s" % [int(shared[what]), {"no_picture": "not drawn (no screen)", "no_film": "no film", "failed": "not saved"}[what]])
	var moments := ""  # (the Moments tab: kept to share later, watched again, shared from it)
	if int(shared.get("kept", 0)) + int(shared.get("watched", 0)) + int(shared.get("moments", 0)) > 0:
		moments = " · Moments: %d kept, %d watched again, %d shared from it" % [int(shared.get("kept", 0)), int(shared.get("watched", 0)), int(shared.get("moments", 0))]
	return "Shared: %d (%d replay, %d clip), %d files saved%s%s" % [int(shared.get("replay", 0)) + int(shared.get("clip", 0)), int(shared.get("replay", 0)),
		int(shared.get("clip", 0)), int(shared.get("files", 0)), (" · " + ", ".join(PackedStringArray(problems))) if not problems.is_empty() else "", moments]


func films_text() -> String:
	return "Films: %d cut, %d kept with the bar, %d with its sound (%d let go, %d no frames%s)" % [int(films.get("cut", 0)), int(films.get("kept", 0)), int(films.get("kept_sound", 0)),
		int(films.get("let_go", 0)), int(films.get("no_frames", 0)), ((", %d not saved" % int(films["kept_failed"])) if int(films.get("kept_failed", 0)) > 0 else "")
		+ ((", %d sounds not saved" % int(films["kept_sound_failed"])) if int(films.get("kept_sound_failed", 0)) > 0 else "")
		+ ((", the season's thinned: %d let go" % int(films["thinned"])) if films.has("thinned") else "")]


func outtakes_text() -> String:
	var kept := (outtakes.get("kept", []) as Array).size()
	if int(outtakes.get("shown", 0)) == 0:
		return "Outtakes: none at 3am (%d bloopers kept)" % kept
	return "Outtakes: %d shown at 3am of %d bloopers kept%s" % [int(outtakes["shown"]), kept, " (skipped)" if int(outtakes.get("skipped", 0)) > 0 else ""]


## The camera's tropes in the replays (bar/replays.gd, Stage 3): " · tropes: the first bite 1 (its
## triple 0), freeze 1, reaction box 2, rewind 0, CCTV 1 · none: within the minute 1, first bites
## past two 0...", or "" when there were none and none turned down.
func tropes_text() -> String:
	var r := replays
	var kinds := [["first_bite", "the first bite"], ["bite_triple", "its triple"], ["freeze", "freeze"], ["reaction", "reaction box"], ["rewind", "rewind"], ["cctv", "CCTV"], ["pupil", "pupil earthquake"], ["cookie", "the cookie"], ["break", "after the break"], ["bleeped", "bleeps"]]
	var parts := PackedStringArray()
	var any := 0
	for kind in kinds:
		parts.append("%s %d" % [kind[1], int(r.get(kind[0], 0))])
		any += int(r.get(kind[0], 0))
	var refused := int(r.get("too_close", 0))
	var past_two := PackedStringArray()
	for kind in ["first_bite", "freeze", "cctv", "pupil"]:
		refused += int(r.get(kind + "_too_close", 0))
		if int(r.get(kind + "_too_many", 0)) > 0:
			past_two.append("%s %d" % [kind.replace("_", " "), int(r[kind + "_too_many"])])
	if any == 0 and refused == 0 and past_two.is_empty():
		return ""
	return " · tropes: %s · none: within the minute %d%s" % [", ".join(parts), refused, (", past two a night " + ", ".join(past_two)) if not past_two.is_empty() else ""]


## The viewers' comments, for socials_text: "3 (words: AI 2, game 1, AI's TURNED DOWN 1, NOT SHOWN 1)", or "0".
func viewers_text() -> String:
	var shown := int(socials.get("viewer_comments", 0))
	var turned_down := int(socials.get("viewer_ai_turned_down", 0))
	var dropped := int(socials.get("viewer_dropped", 0))
	if shown == 0 and turned_down == 0 and dropped == 0:
		return "0"
	return "%d (words: AI %d, game %d%s%s)" % [shown, int(socials.get("viewer_words_ai", 0)), int(socials.get("viewer_words_game", 0)),
		(", AI's TURNED DOWN %d" % turned_down) if turned_down > 0 else "", (", NOT SHOWN %d" % dropped) if dropped > 0 else ""]


## The clipart on stage tonight, most used first.
func clipart_text() -> String:
	var shown := clipart.keys().filter(func(clip): return clip != "missing")
	shown.sort_custom(func(a, b): return int(clipart[a]) > int(clipart[b]) or (int(clipart[a]) == int(clipart[b]) and str(a) < str(b)))
	return "Clipart on stage: %s%s" % [", ".join(PackedStringArray(shown.map(func(clip): return "%s %d" % [clip, int(clipart[clip])]))) if not shown.is_empty() else "none",
		(" · MISSING %d" % int(clipart["missing"])) if int(clipart.get("missing", 0)) > 0 else ""]


## Everything, for the log file. context: which bar and night, AI settings and so on.
func summary(context: Dictionary) -> Dictionary:
	return {
		"context": context,
		"events": events.duplicate(true),  # the night's timeline, event by event
		"event_counts": event_counts.duplicate(),
		"street": street.duplicate(),
		"story": story.duplicate(),
		"art": art.duplicate(true),
		"poses": poses,
		"portraits": portraits.duplicate(),
		"stings": stings.duplicate(),
		"sound": sound.duplicate(true),
		"clipart": clipart.duplicate(),
		"keepsakes": keepsakes.duplicate(),
		"socials": socials.duplicate(true),
		"recorder": recorder.duplicate(true),
		"replays": replays.duplicate(),
		"films": films.duplicate(),
		"shared": shared.duplicate(),
		"outtakes": {"kept": (outtakes.get("kept", []) as Array).size(), "shown": int(outtakes.get("shown", 0)), "skipped": int(outtakes.get("skipped", 0))},
		"gestures": gestures.duplicate(),
		"highlights": highlights(),
		"tonight": {"date": story.get("date", ""), "season": story.get("season", ""), "weather": story.get("weather", ""), "hours": story.get("hours", {}).duplicate()},
		"pocha_life": {"rituals": rituals.duplicate(), "table_games": table_games(), "double_takes": [int(hints_given.get("stunned", 0)), int(hints_taken.get("stunned", 0))],
			"hwaiting_chorus": int(event_counts.get("cheered_on", 0)), "first_snow": int(event_counts.get("first_snow", 0)) > 0},
		"pd": {"edit": story.get("edit", {}).duplicate(), "pins": {"made": pins_made, "dropped": pins_dropped, "from_bubbles": pins_from_bubbles, "kept": pinned.duplicate(true), "bumps": pin_bumps.duplicate(), "cut": night_cut.duplicate(), "clips": clips.duplicate(true)}, "next_time": next_time.duplicate(true), "teaser_paid": teaser_paid.duplicate(), "edits": {"offered": edits_offered, "made": edits_made.duplicate(), "missed": edits_missed, "log": edit_log.duplicate(true)}, "minute": minute_ratings.duplicate(true), "camera": camera_follows(), "moment_shots": moment_shots.duplicate(), "leads": leads.duplicate(), "requests": requests.duplicate(), "lines_on_camera": [camera_lines_on, camera_lines], "plants": plants(), "card_turns": card_turns, "remembering": {"so_far_prompts": so_far_prompts, "stays": card_stays.duplicate(), "recalls": recalls.duplicate(true), "goodbyes": card_goodbyes, "dark_lines": dark_lines}, "written": written.duplicate(true), "written_refused": written_refused, "hand": hand.duplicate(true), "autopilot": autopilot.duplicate(true), "crew": crew_run.duplicate(true), "transcript": transcript_use.duplicate(), "top_bar": top_bar.duplicate(true), "esc_menu": {"opened": esc_menu, "quit": quit_asked.duplicate(), "settings": settings.duplicate()},
			"noticed_camera": [int(hints_given.get("camera", 0)), int(hints_taken.get("camera", 0))]},
		"menu": {"chosen_by": story.get("menu_by", ""), "its_own": story.get("menu_own", []), "board_opened": menu_opened, "dozed_off": dozed_off, "drunk_calls": drunk_calls, "piggybacks": piggybacks,
			"signatures": signature_orders(), "signatures_by": story.get("signatures_by", ""), "change": story.get("menu_change", {})},
		"who": {"genders": who.duplicate(), "ages": ages.duplicate(), "company": company_mix.duplicate(), "tipsy": tipsy},
		"people": {
			"arrived": arrived, "served": served, "walked_past": walked_past, "peak_seated": peak_seated, "closing_up": closing_up.duplicate(),
			"average_seated": average_seated(), "two_or_more_percent": percent(together_seconds, real_seconds),
			"quick_greetings": quick_greetings, "proper_greetings": proper_greetings, "tags_lifted": tags_lifted,
			"invented_ahead": {"invented": prepared, "came_in": prepared_used, "thrown_away": prepared_stale},
			"greet_wait_minutes": {"average": average(greet_waits), "longest": longest(greet_waits)}, "greeted_alongside": greeted_alongside,
			"first_drinks_wait_minutes": {"average": average(serve_waits), "longest": longest(serve_waits)},
			"ai_queue_seconds": {"urgent": {"calls": queue_urgent.size(), "average": average(queue_urgent), "longest": longest(queue_urgent)},
				"rest": {"calls": queue_rest.size(), "average": average(queue_rest), "longest": longest(queue_rest)}},
			"owner_lines_each": {"average": average(owner_lines_each), "fewest": shortest(owner_lines_each), "most": longest(owner_lines_each)},
		},
		"talk": {
			"owner_lines": owner_lines, "chat_lines": chat_lines, "chats_started": chats_started, "chats_drawn_in": chats_drawn_in,
			"owner_joins": owner_joins, "customer_joins": customer_joins,
			"chat_chances": chat_chances, "chats_continued": chats_continued, "free_turns": free_turns,
			"chat_percent": percent(chat_lines, owner_lines + chat_lines),
			"worn_out": worn_out(10).map(func(p): return [p, int(phrases[p])]), "worn_let_through": worn_let_through,
			"topics": topics.duplicate(), "fave_tropes": fave_tropes.duplicate(), "topic_mix": topic_mix(), "crossed_the_line": int(rejections.get("teasing that crossed the line", 0)),
			"hints_given": hints_given.duplicate(), "hints_taken": hints_taken.duplicate(), "korean_words": korean_words.duplicate(),
			"openings": openings.duplicate(true), "order_situations": order_situations, "opener_situations": opener_situations,
		},
		"regulars": {
			"on_the_books": regular_pulls.size(), "founding": founding_regulars, "in_tonight": regulars_in,
			"became": became_regulars, "faded": faded_regulars, "pulls": regular_pulls.duplicate(),
			"verdicts": verdicts.duplicate(), "memories_failed": memories_failed, "friendlier_moments": friendlier_moments,
			"threads": threads.duplicate(), "moments": moment_counts.duplicate(), "callback_scores": callback_scores.duplicate(true), "pair_memories": pair_memories.duplicate(), "who_you_know": who_you_know, "closeness": closeness.duplicate(), "groups": groups.duplicate(), "facts_learned": facts_learned.duplicate(), "facts_heard": facts_heard.duplicate(), "facts_reworded": facts_reworded, "bonds": bonds.duplicate(),
		},
		"captions": {"shown": captions.duplicate(), "held_back": captions_held_back, "words": caption_words.duplicate(),
			"reactions": {"asked": reactions_asked, "shown": reactions_shown.duplicate(), "from": moments_from.duplicate(true), "sizes": reaction_sizes.duplicate(), "none": reactions_none, "dropped": reactions_dropped, "put_off": reactions_put_off, "skipped": reactions_skipped}},
		"food": {
			"ordered": ordered.duplicate(), "first_orders": first_orders, "extra_orders": extra_orders,
			"specials": specials.duplicate(), "sold_out": sold_out.duplicate(), "cravings": cravings, "sides_added": sides_added, "wishes_ordered": wishes_ordered, "unsaid_dropped": unsaid_dropped,
			"dishes_cooked": dishes_cooked,
			"food_wait_minutes": {"average": average(food_waits), "longest": longest(food_waits)},
		},
		"ai": {
			"calls": ai_calls, "average_seconds": average(ai_seconds), "longest_seconds": longest(ai_seconds),
			"rejected": rejected, "rejections": rejections.duplicate(), "gave_up": gave_up, "gave_up_by": gave_up_by.duplicate(),
			"rejection_reasons": rejection_reasons.duplicate(true), "rejected_replies": rejected_replies.duplicate(true), "stale_redone": stale_redone, "calls_by": calls_by.duplicate(),
		},
		"ran": ran.duplicate(true).merged({"average_fps": average_fps()}),
		"time": {
			"real_seconds": real_seconds,
			"voice_busy_percent": percent(voice_busy_seconds, real_seconds),
			"owner_at_stove_percent": percent(owner_stove_seconds, owner_stove_seconds + owner_front_seconds),
			"owner_trips": owner_trips.duplicate(), "from_the_stove": from_the_stove,
			"waiting_on_voice_percent": percent(waiting_on_voice_seconds, real_seconds),
		},
	}


## Writes the night's log: stats/<date>_<bar>_night<N>.json. Returns the file's path, or ""
## if it couldn't be written.
func save(context: Dictionary, bar_id: String, night: int) -> String:
	var where := logs_folder()
	DirAccess.make_dir_recursive_absolute(where)
	var stamp := Time.get_datetime_string_from_system(false, true).replace(":", "").replace(" ", "_").left(15)
	var path := where.path_join("%s_%s_night%d.json" % [stamp, bar_id, night])
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return ""
	file.store_string(JSON.stringify(summary(context), "\t"))
	file.close()
	return path
