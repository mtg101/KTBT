extends RefCounted
## The batch's rollup (autoplay.gd's summary): each night's stats boiled down as it ends
## (numbers), then the whole batch added up by what the long run's checks read (lines), each
## beside the baseline PLAN gives it, so a run of many nights reads from one file instead of a
## stats file a night. Ratings (Stage 6), the AI's lines thrown away (Stage 4), the owner as the
## bottleneck (Stage 7), the regulars who remember (callbacks, the scores near the meaning line,
## moments, facts, threads), and how it ran over hours (memory night by night, the AI's speed,
## hitches, freezes). Pure: made-up nights test it.

const NightStats = preload("res://scripts/bar/night_stats.gd")

## Stage 6's aims (PLAN): the average rating, and a hit (10%+) about one night in seven to ten.
const RATING_AIM := "6 to 6.5%"
const HIT := 10.0
## Stage 4's baseline: the 30 Nov batch (46 nights, 14,439 calls).
const REJECTED_BEFORE := {"percent": 6.7, "rejected": 963, "calls": 14439, "gave_up": 39}
const REASONS_BEFORE := {"said too often": 214, "food that wasn't ordered": 148, "Korean phrases": 138, "food already served": 80}
const REASONS_SHOWN := 12  # the commonest reasons listed
## Stage 7's baseline: the 30 Nov batch (game minutes; percent of the night).
const WAITS_BEFORE := {"greet": [6.8, 32], "drinks": [11.0, 35], "waiting_on_voice": 41}
## The callbacks: scores this near the meaning line listed one by one, to move the line on.
const NEAR := 0.06
const NEAR_SHOWN := 40
const BAND := 0.05  # the scores' spread, in bands this wide


## One night's numbers, from its stats as it ends (and the season it ended, if it did; the
## callbacks' meaning line tonight, Moments.callback_meaning: -1.0 with no embeddings).
static func numbers(stats: NightStats, season_end: String = "", meaning_line: float = -1.0) -> Dictionary:
	var seconds: Array = stats.ai_seconds
	return {"ai_calls": stats.ai_calls, "rejected": stats.rejected, "gave_up": stats.gave_up, "rejections": stats.rejections.duplicate(),
		"ai_average": NightStats.average(seconds), "ai_slow": percentile(seconds, 0.95), "ai_slowest": NightStats.longest(seconds),
		"greet_waits": stats.greet_waits.duplicate(), "serve_waits": stats.serve_waits.duplicate(), "greeted_alongside": stats.greeted_alongside,
		"queue_urgent": stats.queue_urgent.duplicate(), "queue_rest": stats.queue_rest.duplicate(),
		"prepared": stats.prepared, "prepared_used": stats.prepared_used, "prepared_stale": stats.prepared_stale,
		"waiting_on_voice": stats.waiting_on_voice_seconds, "real_seconds": stats.real_seconds, "arrived": stats.arrived,
		"moments": stats.moment_counts.duplicate(), "facts_reworded": stats.facts_reworded, "threads": stats.threads.duplicate(),
		"callback_scores": stats.callback_scores.duplicate(true),
		"alive_open": stats.ran.get("counts", {}).get("open", {}).duplicate(),
		"peak_ram_mb": float(stats.ran.get("peak_ram_mb", 0.0)), "peak_vram_mb": float(stats.ran.get("peak_vram_mb", 0.0)),
		"hitches": int(stats.ran.get("hitches", 0)), "slow_frames": int(stats.ran.get("slow", 0)), "frames": int(stats.ran.get("frames", 0)),
		"freezes": int(stats.ran.get("freezes", 0)), "longest_freeze": float(stats.ran.get("longest_freeze", 0.0)), "season_end": season_end, "meaning_line": meaning_line}


## The value this share of the way up the sorted values (0.95: the slowest 5% start there); 0.0 for none.
static func percentile(values: Array, share: float) -> float:
	if values.is_empty():
		return 0.0
	var sorted := values.duplicate()
	sorted.sort()
	return float(sorted[clampi(int(ceil(share * sorted.size())) - 1, 0, sorted.size() - 1)])


## The rollup's lines, for the nights played (autoplay's played: "night", "ratings", "numbers").
static func lines(nights: Array) -> Array:
	var with_numbers := nights.filter(func(n): return not (n.get("numbers", {}) as Dictionary).is_empty())
	if with_numbers.is_empty():
		return []
	var meaning_line := float(with_numbers[-1]["numbers"].get("meaning_line", -1.0))
	var out := ["", "THE BATCH, ADDED UP (for the long run's checks; the baselines from PLAN)"]
	out.append_array(_ratings(nights))
	out.append_array(_rejections(with_numbers))
	out.append_array(_owner(with_numbers))
	out.append_array(_remembering(with_numbers, meaning_line))
	out.append_array(_how_it_ran(with_numbers))
	return out


static func _ratings(nights: Array) -> Array:
	var rated := nights.filter(func(n): return float(n.get("ratings", -1.0)) >= 0.0)
	var out := ["", "Ratings (Stage 6; aim: an average of %s, a hit of %.0f%%+ about one night in 7 to 10):" % [RATING_AIM, HIT]]
	if rated.is_empty():
		return out + ["  none rated"]
	var values: Array = rated.map(func(n): return float(n["ratings"]))
	var hits := values.filter(func(v): return v >= HIT).size()
	out.append("  %s" % ", ".join(PackedStringArray(values.map(func(v): return "%.1f" % v))))
	out.append("  average %.1f%% over %d nights; hits %d (one night in %s)" % [NightStats.average(values), values.size(), hits,
		("%.1f" % (values.size() / float(hits))) if hits > 0 else "none"])
	for night in nights:
		var ended := str((night.get("numbers", {}) as Dictionary).get("season_end", ""))
		if ended != "":
			out.append("  season ended after night %d: %s" % [int(night["night"]), ended])
	return out


static func _rejections(nights: Array) -> Array:
	var calls := 0
	var rejected := 0
	var gave_up := 0
	var reasons := {}
	for night in nights:
		var n: Dictionary = night["numbers"]
		calls += int(n["ai_calls"])
		rejected += int(n["rejected"])
		gave_up += int(n["gave_up"])
		for kind in n["rejections"]:
			reasons[kind] = int(reasons.get(kind, 0)) + int(n["rejections"][kind])
	var out := ["", "The AI's lines thrown away (Stage 4; 30 Nov: %.1f%%, %d of %d calls, %d given up on):" % [REJECTED_BEFORE["percent"],
		REJECTED_BEFORE["rejected"], REJECTED_BEFORE["calls"], REJECTED_BEFORE["gave_up"]]]
	out.append("  %.1f%%, %d of %d calls; %d given up on" % [100.0 * rejected / maxf(calls, 1.0), rejected, calls, gave_up])
	var kinds := reasons.keys()
	kinds.sort_custom(func(a, b): return int(reasons[a]) > int(reasons[b]))
	for kind in kinds.slice(0, REASONS_SHOWN):
		var before := ""
		if REASONS_BEFORE.has(kind):
			before = " (30 Nov %d, %.1f%% of calls; now %.1f%%)" % [REASONS_BEFORE[kind], 100.0 * REASONS_BEFORE[kind] / REJECTED_BEFORE["calls"],
				100.0 * reasons[kind] / maxf(calls, 1.0)]
		out.append("  %s %d%s" % [kind, reasons[kind], before])
	return out


static func _owner(nights: Array) -> Array:
	var greet: Array = []
	var drinks: Array = []
	var voice := 0.0
	var seconds := 0.0
	var alongside := 0
	var arrived := 0
	var urgent: Array = []
	var rest: Array = []
	var ahead := [0, 0, 0]  # invented ahead, came in, thrown away
	for night in nights:
		var n: Dictionary = night["numbers"]
		urgent.append_array(n.get("queue_urgent", []))  # (nights from before 6 Dec have none)
		rest.append_array(n.get("queue_rest", []))
		ahead[0] += int(n.get("prepared", 0))
		ahead[1] += int(n.get("prepared_used", 0))
		ahead[2] += int(n.get("prepared_stale", 0))
		greet.append_array(n["greet_waits"])
		drinks.append_array(n["serve_waits"])
		voice += float(n["waiting_on_voice"])
		seconds += float(n["real_seconds"])
		alongside += int(n["greeted_alongside"])
		arrived += int(n["arrived"])
	return ["", "The owner as the bottleneck (Stage 7; 30 Nov: greeted after %.1f min on average, longest %d; first drinks %.1f, longest %d; someone waiting on the owner's voice %d%% of the night):" % [
			WAITS_BEFORE["greet"][0], WAITS_BEFORE["greet"][1], WAITS_BEFORE["drinks"][0], WAITS_BEFORE["drinks"][1], WAITS_BEFORE["waiting_on_voice"]],
		"  greeted after %.1f min on average, longest %d; first drinks %.1f, longest %d (game minutes, %d customers)" % [NightStats.average(greet),
			roundi(NightStats.longest(greet)), NightStats.average(drinks), roundi(NightStats.longest(drinks)), arrived],
		"  someone waiting on the owner's voice %d%% of the night; greeted alongside a chat %d" % [NightStats.percent(voice, seconds), alongside],
		"  the AI's queue: a newcomer's calls waited %.1fs for their turn on average (longest %.1f), the rest %.1fs (longest %.1f); invented ahead %d, came in %d, thrown away %d" % [
			NightStats.average(urgent), NightStats.longest(urgent), NightStats.average(rest), NightStats.longest(rest), ahead[0], ahead[1], ahead[2]]]


static func _remembering(nights: Array, meaning_line: float) -> Array:
	var moments := {}
	var threads := {}
	var reworded := 0
	var scores: Array = []
	for night in nights:
		var n: Dictionary = night["numbers"]
		for key in n["moments"]:
			moments[key] = int(moments.get(key, 0)) + int(n["moments"][key])
		for key in n["threads"]:
			if typeof(n["threads"][key]) in [TYPE_INT, TYPE_FLOAT]:
				threads[key] = int(threads.get(key, 0)) + int(n["threads"][key])
		reworded += int(n["facts_reworded"])
		for score in n["callback_scores"]:
			scores.append(score.merged({"night": int(night["night"])}))
	var out := ["", "Regulars who remember:"]
	out.append("  moments offered %d, kept %d, the same again %d, too alike to offer %d; callbacks %d (by meaning %d, turned down by meaning %d)" % [
		int(moments.get("offered", 0)), int(moments.get("kept", 0)), int(moments.get("again", 0)), int(moments.get("too_alike", 0)),
		int(moments.get("called_back", 0)), int(moments.get("callback_by_meaning", 0)), int(moments.get("not_by_meaning", 0))])
	out.append("  facts the same fact reworded %d; threads %s" % [reworded, ", ".join(PackedStringArray(threads.keys().map(func(k): return "%s %d" % [k, threads[k]])))
		if not threads.is_empty() else "none"])
	if scores.is_empty():
		return out
	if meaning_line < 0.0:
		return out
	out.append("  the callbacks' scores by meaning (the line %.2f), kept / turned down, in bands of %.2f:" % [meaning_line, BAND])
	var bands := {}
	for score in scores:
		var band := floorf(float(score["score"]) / BAND) * BAND
		var pair: Array = bands.get(band, [0, 0])
		pair[0 if bool(score["kept"]) else 1] += 1
		bands[band] = pair
	var keys := bands.keys()
	keys.sort()
	for band in keys:
		out.append("    %.2f-%.2f: %d / %d" % [band, band + BAND, bands[band][0], bands[band][1]])
	var near := scores.filter(func(s): return absf(float(s["score"]) - meaning_line) <= NEAR)
	near.sort_custom(func(a, b): return float(a["score"]) < float(b["score"]))
	out.append("  those within %.2f of the line (%d), to read and move it on:" % [NEAR, near.size()])
	for score in near.slice(0, NEAR_SHOWN):
		out.append("    %.2f %s (night %d): \"%s\" / \"%s\"" % [float(score["score"]), "kept" if bool(score["kept"]) else "turned down", int(score["night"]),
			str(score.get("moment", "")), str(score.get("line", ""))])
	return out


static func _how_it_ran(nights: Array) -> Array:
	var ram: Array = []
	var vram: Array = []
	var ai: Array = []
	var hitches := 0
	var slow := 0
	var frames := 0
	var freezes := 0
	var longest_freeze := 0.0
	var slowest := 0.0
	for night in nights:
		var n: Dictionary = night["numbers"]
		ram.append(roundi(float(n["peak_ram_mb"])))
		vram.append(roundi(float(n["peak_vram_mb"])))
		ai.append("%.1f/%.1f" % [float(n["ai_average"]), float(n["ai_slow"])])
		hitches += int(n["hitches"])
		slow += int(n["slow_frames"])
		frames += int(n["frames"])
		freezes += int(n["freezes"])
		longest_freeze = maxf(longest_freeze, float(n["longest_freeze"]))
		slowest = maxf(slowest, float(n["ai_slowest"]))
	return ["", "How it ran, night by night (a climb in memory is a leak; the AI slowing shows in its seconds):",
		"  peak RAM MB: %s (first to last %+d)" % [", ".join(PackedStringArray(ram.map(func(v): return str(v)))), int(ram[-1]) - int(ram[0])],
		"  peak VRAM MB: %s (first to last %+d)" % [", ".join(PackedStringArray(vram.map(func(v): return str(v)))), int(vram[-1]) - int(vram[0])],
		"  the AI's seconds a call, average/slowest 5%%: %s; the slowest call %.1f" % [", ".join(PackedStringArray(ai)), slowest],
		"  slow frames %d of %d (%d%%), hitches %d, freezes %d (longest %.1f s)" % [slow, frames, NightStats.percent(slow, frames), hitches, freezes, longest_freeze]] + _alive(nights)


## What's alive as each night opens (NightStats.count_alive), each count night by night with its
## climb first to last: whichever climbs with the memory is what leaks. None from before 6 Dec.
const ALIVE_KEYS := ["objects", "resources", "nodes", "orphan_nodes", "ram_mb", "texture_mb", "buffer_mb", "people_pictures"]


static func _alive(nights: Array) -> Array:
	var opens: Array = nights.map(func(night): return night["numbers"].get("alive_open", {})).filter(func(a): return not a.is_empty())
	if opens.size() < 2:
		return []
	var out := ["  alive as each night opens (a count that climbs with the memory is what leaks):"]
	for key in ALIVE_KEYS:
		var values: Array = opens.map(func(a): return roundi(float(a.get(key, 0))))
		out.append("    %s: %s (first to last %+d)" % [key, ", ".join(PackedStringArray(values.map(func(v): return str(v)))), int(values[-1]) - int(values[0])])
	return out
