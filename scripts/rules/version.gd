extends RefCounted
## KTBT's version: its number (project.godot's application/config/version, which the export
## writes into KTBT.exe too), how far along it is, the day it was released, and where its release
## notes are (GitHub's release for its tag, the same notes as CHANGELOG.md's entry). A new version:
## the number in project.godot, RELEASED and STAGE here, and its entry at the top of CHANGELOG.md
## (test_version.gd checks the three agree).
## (Part of the game's rules: pure functions and the tables they use. See ARCHITECTURE.md.)

const Text = preload("res://scripts/rules/text.gd")

const RELEASED := "2026-12-08"
const STAGE := "early access"
const NOTES := "https://github.com/mtg101/KTBT/releases/tag/v%s"
const MONTHS := ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]


## The number, as "0.1.0".
static func number() -> String:
	return str(ProjectSettings.get_setting("application/config/version", "0.0.0"))


## As shown: "v0.1.0 · early access".
static func label() -> String:
	return "v%s · %s" % [number(), STAGE]


## Its release notes on GitHub.
static func notes_link() -> String:
	return NOTES % number()


## The day it was released, in words: "8 December 2026".
static func released_words(day: String = RELEASED) -> String:
	var parts := day.split("-")
	if parts.size() != 3:
		return day
	return "%d %s %s" % [int(parts[2]), MONTHS[clampi(int(parts[1]) - 1, 0, 11)], parts[0]]


## Its hover card (ui/hover_card.gd): when it was released, and where its notes are (a click opens them).
static func card() -> Dictionary:
	return {"title": "KTBT v%s" % number(), "subtitle": STAGE.capitalize(), "stripe": "mint",
		"rows": [["Released", released_words()], ["Notes", notes_link().trim_prefix("https://")]],
		"note": "Click for the release notes, on GitHub."}


## The card in plain words (its tooltip_text).
static func hover() -> String:
	return Text.tip(Text.card_text(card()))
