extends RefCounted
## Tonight at the tent: what the tent's parts share, in one place. The scene keeps it, and
## hands it to each part; a part reads it and changes it, rather than keeping its own copy.
## Grew a field at a time, as the parts that needed them moved out of visit.gd (see
## DEVLOG.md, 16 November 2026).

const NightStats = preload("res://scripts/bar/night_stats.gd")
const NightEvents = preload("res://scripts/bar/night_events.gd")
const Ai = preload("res://scripts/ai/ai.gd")

var weather_kind := ""  # tonight's weather, as NightRules.weather_kind says it ("rain", "snow"...)
var stats := NightStats.new()  # tonight's debug stats (a new one each night)
var held := false  # the night held while a replay plays on TV (bar/replays.gd): the clock and the talk wait
var owner_stunned := ""  # a Talk.stunned_moment for the owner's next line (used once)
var owner_cat_moment := ""  # the cat's up to something the owner has to deal with (used once)
var crew_sound_moment := ""  # the crew's sound effect or music, heard at the counter: for the next line in the tent (used once: bar/soundboard.gd)
var crew_sound_until := 0  # ... still "just played" until then (Time.get_ticks_msec)
var owner_plant_moment := ""  # a PD's card has just happened to the whole tent: for the owner's next line (used once)
var owner_plant_card := ""  # ... which card (for the stats)
var owner_plant_queue: Array = []  # ... and any more for the tent, waiting their turn: {"moment", "card"} (see CardSlots)

# Tonight's facts, for the parts that tell its story (bar/three_am.gd).
var ai: Ai  # the AI (the bar's: the same each night)
var events: NightEvents  # tonight's timeline of what happened (a new one each night)
var number := 0  # the episode: the bar's nights so far, tonight's included
var day := ""  # tonight's day of the week ("Friday")
var weather := ""  # tonight's weather, in words
var show_place := {}  # tonight's place in the show's seasons (ShowSeasons.tonight)
var season_ended := {}  # after a finale: the season just ended (ShowSeasons.verdict), for the season page
var owner := {}  # the owner: name, gender, how they talk...
var said: Array = []  # the lines said, as said: {"id", "speaker", "text", "at", "night"}
var card_lines: Array = []  # tonight's lines that took up a PD's card ({"who", "text"})
var faces_kept := {}  # name -> {"key", "look"}: everyone's portrait as given, kept after they've gone
var voices_tonight := {}  # name -> who they are, as the game made them (Socials.voice): their posts' voice at 3am
var requests_followed: Array = []  # tonight's viewer requests followed (the 3am comments' cheer)
var baited_last := false  # last night's teaser was bait: the viewers call it out at 3am
var cliffhanger := {}  # last time's cliffhanger, watched for tonight: {"kind", "who", "teaser", "answered"} ({}: none)
var caption_bank := {}  # tonight's TV captions in the AI's words, kind -> [[hangul, english]] (rules/caption_bank.gd: bar/caption_words.gd)
var rush_shown := false  # tonight's after-work rush has been and gone (its caption: once a night)
var is_open := false  # the night's open (the tent's up and the clock running; false while it's being got ready and after 3am)
var before_night := {}  # what happened while the night was got ready (the loading screen, the recap, the edit): for its stats once it opens
var pd_hours := {}  # the PD's hours for tonight, from the edit suite before the night opens ({}: none)
var booking := {}  # the PD's booking for the coming night (the edit suite's, or the meeting's: Guests), until the night opens
