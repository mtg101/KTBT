extends RefCounted
## What's happened in the tent tonight, so nobody forgets it (PLAN.md's "Events getting
## forgotten"): the PD's cards played so far, from tonight's events (night_events.gd timeline,
## "plant_played" with its "happened" words and "at", the clock in game minutes). Pure rules:
## the tent's scene puts the text in every line's prompt (Prompts.describe_moment's "so_far"),
## asks about someone's own card once, half an hour to an hour on (the recall), and lets their
## goodbye mention it. Faded by game time, not by lines: nothing can wipe it out.

const Text = preload("res://scripts/rules/text.gd")

const FADE_MINUTES := 60  # a card's in "tonight so far" for this long (game minutes)
const MOST := 3  # the newest this many
const RECALL_FROM := 30  # the owner asks about someone's card once, this long after it...
const RECALL_TO := 60  # ... and before this (a time picked between them as it's played)
const LATER_MINUTES := 45  # a line bringing a card up this long after it was played: "an hour on" (the stats)
## Cards that are the show's own business, not something the tent saw (the PD's call, the
## sponsor's product, a cue card, the interview): never in "tonight so far".
const BACKSTAGE := ["regular_in", "ppl", "cue_card", "interview"]
## Someone's own cards the owner asks about later (not a round, a quiz, the sponsor or the PD's).
const RECALLED := ["phone", "text", "ex_walks_past", "small_world", "text_from", "chaebol", "gossip", "hidden_camera", "blind_date"]


## Tonight's cards still on everyone's minds at `now`: [{"card", "happened", "ago" (minutes)}],
## oldest first, the newest MOST of those played in the last FADE_MINUTES. since: only those
## played from then on (someone who came in later didn't see what came before); -1 for all.
static func recent(timeline: Array, now: float, since: float = -1.0) -> Array:
	var found: Array = []
	for event in timeline:
		if str(event.get("kind", "")) != "plant_played" or str(event.get("happened", "")) == "" or BACKSTAGE.has(str(event.get("card", ""))):
			continue
		var at := float(event.get("at", 0))
		if now - at > FADE_MINUTES or at > now or (since >= 0.0 and at < since):
			continue
		found.append({"card": str(event.get("card", "")), "happened": str(event["happened"]), "ago": int(now - at)})
	return found.slice(maxi(0, found.size() - MOST))


## "just now", "about 10 minutes ago", "about half an hour ago", "about an hour ago".
static func ago_words(minutes: int) -> String:
	if minutes < 3:
		return "just now"
	if minutes >= 50:
		return "about an hour ago"
	if minutes >= 25 and minutes <= 35:
		return "about half an hour ago"
	@warning_ignore("integer_division")
	var rounded := maxi(5, (minutes + 2) / 5 * 5)
	return "about %d minutes ago" % rounded


## The prompt's block (in TONIGHT, after the weather), or "" when nothing's on their minds.
static func text(timeline: Array, now: float, since: float = -1.0) -> String:
	var found := recent(timeline, now, since)
	if found.is_empty():
		return ""
	var lines := PackedStringArray()
	for item in found:
		lines.append("- %s: %s" % [_capital(ago_words(int(item["ago"]))), item["happened"]])
	return "TONIGHT SO FAR (in the tent, seen by everyone here, and still on their minds; it can come up again, as it would):\n" + "\n".join(lines)


## Whether the owner asks about this card later, once.
static func recalled(card: String) -> bool:
	return RECALLED.has(card)


## When the owner will ask about someone's card (game minutes), picked as it's played. roll: 0 to 1.
static func recall_at(played_at: float, roll: float) -> float:
	return played_at + RECALL_FROM + roll * (RECALL_TO - RECALL_FROM)


## The owner's direction for asking about it, once, later on.
static func recall_note(happened: String, minutes_ago: int) -> String:
	return "%s: %s The owner hasn't forgotten: they bring it up once, lightly and in their own words, as you'd ask a friend (\"so... about earlier?\"), and let them say as much or as little as they like." % [
		_capital(ago_words(minutes_ago)), Text.unquote(happened)]


## Their goodbye's note about their own cards tonight (happened words, oldest first), or "".
static func goodbye_note(happened: Array) -> String:
	if happened.is_empty():
		return ""
	return "Earlier tonight: %s It can come up as they go, if it fits (a word, not a speech)." % " ".join(PackedStringArray(happened.slice(-2).map(func(h): return Text.unquote(str(h)))))


static func _capital(words: String) -> String:
	return words.substr(0, 1).to_upper() + words.substr(1)
