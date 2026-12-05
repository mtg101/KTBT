extends RefCounted
## 3am at the tent, worked out: tonight's ratings in the show's rung's units, the rows and faces
## the cut's choice and the teaser are shown with (and the lines a short teaser is topped up from),
## the faces kept with the diary entry, and which posts and viewers' comments go up, with whose
## words. The tent's scene asks the AI (the teaser's line, the diary, the posts' and comments'
## words), shows the pages, counts, saves and narrates; this works it out. The rules themselves
## are in scripts/rules/ (ratings, ladder, pin_cut, next_time, keepsakes, socials, viewers).
## (Part 9 of splitting visit.gd: see DEVLOG.md, 5 December 2026.)

const Ratings = preload("res://scripts/rules/ratings.gd")
const Ladder = preload("res://scripts/rules/ladder.gd")
const Glossary = preload("res://scripts/rules/glossary.gd")
const Keepsakes = preload("res://scripts/rules/keepsakes.gd")
const Socials = preload("res://scripts/rules/socials.gd")
const Viewers = preload("res://scripts/rules/viewers.gd")
const NextTime = preload("res://scripts/rules/next_time.gd")
const DebugLog = preload("res://scripts/debug_log.gd")

const TEASER_FILL_LINES := 30  # the night's last lines a short teaser can be topped up from
const TEASER_FILL_WORDS := 4  # ... each this many words at least
const CUT_ROWS := 3  # the writers' cut, as the PD's offered it: its biggest moments


## Tonight's ratings (Ratings.score, from the night's timeline and inputs, as it takes them;
## roll: the night's own dice), in the show's rung's units: its band, any banner (a new best, a
## hit), whether it's a record (against inputs' "recent"), how it went out (cut_by), and the
## channel's subscribers after it where the rung counts them (subscribers: before tonight).
static func rated(timeline: Array, inputs: Dictionary, roll: float, rung: String, subscribers: int, cut_by: String) -> Dictionary:
	var ratings := Ratings.score(timeline, inputs, roll)
	var rating := float(ratings["rating"])
	var before: Array = inputs.get("recent", [])
	ratings["rung"] = rung  # (shown in its rung's units, wherever it's shown later)
	if Ladder.counts_subscribers(rung):  # (the online video channel: won and lost, episode by episode)
		ratings["subscribers"] = Ladder.subscribers_after(subscribers, rating, rung)
	ratings["band"] = Ladder.band(rating, rung)
	ratings["banner"] = Ladder.banner(rating, before, rung)
	ratings["record"] = Ratings.is_record(rating, before)
	ratings["cut"] = cut_by  # (how it went out: the diary page says so under the rating)
	return ratings


## Tonight's ratings for the night's story (the stats panel's): the figure, its log text, as
## shown ("… on <the rung>"), and any banner in words (the panel has no hovers).
static func ratings_story(ratings: Dictionary) -> Dictionary:
	var rating := float(ratings["rating"])
	var rung := str(ratings["rung"])
	var story := {"ratings": rating, "ratings_text": Ratings.log_text(ratings),
		"ratings_shown": "%s on %s" % [Ladder.text(rating, rung, int(ratings.get("subscribers", -1))), Ladder.rung(rung)["name"]]}
	if str(ratings.get("banner", "")) != "":
		story["ratings_banner"] = Glossary.hangul_tip(str(ratings["banner"]))
	return story


## The cards taken up tonight (the stats' plants: [.., .., times taken up]).
static func taken_cards(plants: Dictionary) -> Array:
	return plants.keys().filter(func(card): return int(plants[card][2]) > 0)


## Pins or clips, each a copy with its speaker's face (face: a name to a texture, or null).
static func with_faces(clips: Array, face: Callable) -> Array:
	var shown: Array = []
	for clip in clips:
		var with: Dictionary = clip.duplicate()
		with["face"] = face.call(str(clip["speaker"]))
		shown.append(with)
	return shown


## The writers' cut as the PD's offered it beside their pins: its biggest moments, each "Who:
## caption" with its mood (name_of: whom a moment's about, as the screen names them).
static func writers_rows(moments: Array, name_of: Callable) -> Array:
	var writers: Array = moments.duplicate()
	writers.sort_custom(func(a, b): return int(a.get("size", 0)) > int(b.get("size", 0)))
	var rows: Array = []
	for moment in writers.slice(0, CUT_ROWS):
		var who := str(name_of.call(str(moment.get("who", ""))))
		rows.append({"text": "%s: %s" % ["The owner" if who == "the owner" else who, str(moment.get("caption", ""))], "mood": str(moment.get("mood", ""))})
	return rows


## What a writers' cut with few moments said is topped up from: first (the pins and the night's
## quote), then the night's last lines said with words enough, the latest first.
static func teaser_fill(first: Array, said: Array) -> Array:
	var fill: Array = first.duplicate()
	for k in range(said.size() - 1, maxi(said.size() - TEASER_FILL_LINES, 0) - 1, -1):
		if str(said[k]["text"]).split(" ", false).size() >= TEASER_FILL_WORDS:
			fill.append(said[k])
	return fill


## The diary entry's faces: everyone here tonight (the owner, and whoever sat down) whose face was
## kept (faces_kept: a name to {"key", "look"}), and the polaroids (Keepsakes.polaroids) from them.
## {"faces": name to a copy of theirs, "photos": [{"name", "mood", "key", "look"}]}.
static func kept_faces(timeline: Array, faces_kept: Dictionary, clock: int, owner_name: String) -> Dictionary:
	var here: Array = [owner_name]
	for event in timeline:
		if str(event.get("kind", "")) == "sat_down":
			here.append(str(event.get("name", "")))
	var faces := {}
	for person_name in here:
		if faces_kept.has(person_name):
			faces[person_name] = (faces_kept[person_name] as Dictionary).duplicate(true)
	var photos: Array = []
	for photo in Keepsakes.polaroids(timeline, faces, clock, owner_name):
		var kept: Dictionary = faces[photo["name"]]
		photos.append({"name": photo["name"], "mood": photo["mood"], "key": kept["key"], "look": kept["look"].duplicate(true)})
	return {"faces": faces, "photos": photos}


## Whoever's not settled up yet, and what's on their table (guests: the tent's, on stools).
static func still_in(guests: Array) -> Dictionary:
	var tables := {}
	for guest in guests:
		tables[str(guest.customer["name"])] = guest.served.duplicate()
	return tables


## Who could post tonight: whoever's face was kept, then anyone else who sat down.
static func posters(faces: Dictionary, timeline: Array) -> Array:
	var who_posts: Array = faces.keys()
	for event in timeline:
		var who := str(event.get("name", ""))
		if str(event.get("kind", "")) == "sat_down" and not who_posts.has(who):
			who_posts.append(who)
	return who_posts


## The posts' words put in: the AI's where it wrote them (words: by handle, {"text", "tags"}; by:
## "ai", or "game" when offline), the game's own elsewhere. Counted (counts' "words_ai", "words_game").
static func put_words(posts: Array, words: Dictionary, by: String, counts: Dictionary) -> void:
	for post in posts:
		var written: Dictionary = words.get(str(post["handle"]), {})
		if not written.is_empty():
			post["text"] = str(written["text"])
			post["tags"] = (written["tags"] as Array).duplicate()
		post["by"] = by if not written.is_empty() else "game"
		counts["words_ai" if post["by"] == "ai" else "words_game"] += 1


## The posts that go up: each checked again (Socials.check: one that fails isn't posted); its
## snapshot kept (keep_picture: the post and how many are kept so far, to its file, or "");
## a picture that wasn't taken is drawn, or it's words only. Counted (counts' "dropped",
## "pictures", "drawn", "text", "posts") and logged.
static func kept_posts(posts: Array, facts: Dictionary, counts: Dictionary, keep_picture: Callable) -> Array:
	var kept: Array = []
	for post in posts:
		var problem := Socials.check(post, facts)
		if problem != "":
			counts["dropped"] += 1
			DebugLog.say("Socials", "not posted (%s): %s" % [problem, Socials.log_text(post)])
			continue
		var file := str(keep_picture.call(post, kept.size()))
		if file != "":
			post["picture"] = file
		if str(post["picture"]) != "":
			counts["pictures"] += 1
		elif Socials.PICTURED.has(str(post["shot"])):
			counts["drawn"] += 1
		else:
			counts["text"] += 1
		post.erase("snap")
		post.erase("what")
		kept.append(post)
		DebugLog.say("Socials", "posted: %s" % Socials.log_text(post))
	counts["posts"] = kept.size()
	return kept


## The viewers' comments that are shown: each with the AI's words where it wrote them (words: by
## viewer; by: "ai", or "game" offline), checked again (Viewers.check: one that fails isn't
## shown); after last night's bait teaser (baited), someone calls it out, second from the top
## (roll: the night's dice). Counted (counts' "dropped", "words_ai", "words_game") and logged.
static func kept_comments(board: Dictionary, words: Dictionary, by: String, facts: Dictionary, counts: Dictionary, baited: bool, roll: float) -> Array:
	var kept: Array = []
	for comment in board["comments"]:
		if words.has(str(comment["viewer"])):
			comment["text"] = str(words[str(comment["viewer"])])
			comment["by"] = by
		var problem := Viewers.check(comment, facts)
		if problem != "":
			counts["dropped"] += 1
			DebugLog.say("Viewers", "not shown (%s): %s" % [problem, Viewers.log_text(board, comment)])
			continue
		comment.erase("said")
		counts["words_ai" if comment["by"] == "ai" else "words_game"] += 1
		kept.append(comment)
		DebugLog.say("Viewers", "%s: %s" % [board["place"], Viewers.log_text(board, comment)])
	if baited and not kept.is_empty():
		var called := {"viewer": "fished_again", "about": "bait", "who": "", "mood": "", "dish": "", "by": "game", "likes": int(int(kept[0].get("likes", 0)) * 0.9),
			"text": NextTime.bait_comment(roll)}
		kept.insert(1, called)
		counts["words_game"] += 1
		DebugLog.say("Viewers", "%s: %s (last night's bait teaser)" % [board["place"], Viewers.log_text(board, called)])
	return kept
