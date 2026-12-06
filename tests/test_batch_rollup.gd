extends GdUnitTestSuite
## Tests for the batch's rollup (rules/batch_rollup.gd, in autoplay.gd's summary): a night's
## stats boiled down as it ends, then made-up nights added up by check, each beside PLAN's
## baseline: ratings and hits, the AI's lines thrown away by reason, the owner's waits, the
## regulars who remember (the callbacks' scores in bands and those near the line), and how it
## ran night by night (memory climbing, the AI's speed).

const BatchRollup = preload("res://scripts/rules/batch_rollup.gd")
const NightStats = preload("res://scripts/bar/night_stats.gd")
const Autoplay = preload("res://scripts/autoplay.gd")


func _stats(ram: float, rejected: int) -> NightStats:
	var stats := NightStats.new()
	stats.ai_calls = 100
	stats.rejected = rejected
	stats.gave_up = 1
	stats.rejections = {"said too often": rejected - 1, "same name": 1}
	stats.ai_seconds = [1.0, 2.0, 3.0, 10.0]
	stats.greet_waits = [2.0, 8.0]
	stats.serve_waits = [5.0, 15.0]
	stats.greeted_alongside = 1
	stats.record_queue(1.0, true)
	stats.record_queue(3.0, true)
	stats.record_queue(4.0, false)
	stats.prepared = 3
	stats.prepared_used = 2
	stats.prepared_stale = 1
	stats.waiting_on_voice_seconds = 30.0
	stats.real_seconds = 100.0
	stats.arrived = 2
	stats.count_moment("called_back", 2)
	stats.count_moment("callback_by_meaning", 1)
	stats.count_moment("not_by_meaning", 1)
	stats.threads = {"opened": 2, "turned_down": 1}
	stats.facts_reworded = 1
	stats.callback_scores = [{"score": 0.36, "kept": false, "moment": "his exam worries", "line": "how did the exam go?"},
		{"score": 0.61, "kept": true, "moment": "her sister's wedding", "line": "the wedding speech!"}]
	stats.ran["peak_ram_mb"] = ram
	stats.ran["peak_vram_mb"] = 900.0
	stats.ran["frames"] = 1000
	stats.ran["slow"] = 10
	stats.ran["hitches"] = 2
	return stats


func _alive(objects: int, textures: float) -> Dictionary:
	return {"objects": objects, "resources": 50, "nodes": 30, "orphan_nodes": 0, "ram_mb": 360.0, "vram_mb": 180.0, "texture_mb": textures, "buffer_mb": 20.0}


func _nights() -> Array:
	return [{"night": 1, "ratings": 6.0, "numbers": BatchRollup.numbers(_stats(400.0, 5), "", 0.38)},
		{"night": 2, "ratings": 11.0, "numbers": BatchRollup.numbers(_stats(460.0, 9), "S1 ended: renewed", 0.38)}]


func test_a_nights_numbers() -> void:
	var numbers := BatchRollup.numbers(_stats(400.0, 5), "", 0.38)
	assert_float(float(numbers["ai_average"])).is_equal(4.0)
	assert_float(float(numbers["ai_slow"])).is_equal(10.0)  # (the slowest 5% of four calls: the slowest)
	assert_float(BatchRollup.percentile([1.0, 2.0, 3.0, 4.0, 5.0, 6.0, 7.0, 8.0, 9.0, 10.0], 0.5)).is_equal(5.0)
	assert_float(BatchRollup.percentile([], 0.95)).is_equal(0.0)
	assert_int((numbers["callback_scores"] as Array).size()).is_equal(2)
	assert_float(float(numbers["peak_ram_mb"])).is_equal(400.0)


func test_the_batch_added_up_by_check() -> void:
	var text := "\n".join(PackedStringArray(BatchRollup.lines(_nights())))
	# Ratings: the average, the hits, the season's end.
	assert_str(text).contains("average 8.5% over 2 nights; hits 1 (one night in 2.0)").contains("season ended after night 2: S1 ended: renewed")
	# The AI's lines thrown away: the share of calls, by reason, beside 30 Nov's.
	assert_str(text).contains("7.0%, 14 of 200 calls; 2 given up on").contains("said too often 12 (30 Nov 214, 1.5% of calls; now 6.0%)")
	# The owner's waits.
	assert_str(text).contains("greeted after 5.0 min on average, longest 8; first drinks 10.0, longest 15").contains("waiting on the owner's voice 30%")
	# ...and the AI's queue (Stage 7, 6 Dec): a newcomer's calls ahead of the rest; inventing ahead.
	assert_str(text).contains("a newcomer's calls waited 2.0s for their turn on average (longest 3.0), the rest 4.0s (longest 4.0); invented ahead 6, came in 4, thrown away 2")
	# A night from before the queue was counted still adds up.
	var old_night := {"night": 3, "ratings": 6.0, "numbers": BatchRollup.numbers(_stats(400.0, 5), "", 0.38)}
	for key in ["queue_urgent", "queue_rest", "prepared", "prepared_used", "prepared_stale"]:
		old_night["numbers"].erase(key)
	assert_str("
".join(PackedStringArray(BatchRollup.lines([old_night])))).contains("invented ahead 0, came in 0, thrown away 0")
	# The regulars: callbacks, the scores in bands, and those near the line one by one.
	assert_str(text).contains("callbacks 4 (by meaning 2, turned down by meaning 2)").contains("threads opened 4, turned_down 2")
	assert_str(text).contains("0.35-0.40: 0 / 2").contains("0.60-0.65: 2 / 0")
	assert_str(text).contains("0.36 turned down (night 1): \"his exam worries\" / \"how did the exam go?\"")
	assert_str(text).not_contains("0.61 kept")  # (far from the line: only in its band)
	# How it ran: memory night by night, the climb.
	# ...and what's alive as each night opens, count by count (the leak, 6 Dec); with fewer than two
	# nights that have it (nights from before), no lines.
	assert_str(text).not_contains("alive as each night opens")
	var nights := _nights()
	nights[0]["numbers"]["alive_open"] = _alive(1000, 120.0)
	nights[1]["numbers"]["alive_open"] = _alive(1250, 129.5)
	var alive := "
".join(PackedStringArray(BatchRollup.lines(nights)))
	assert_str(alive).contains("objects: 1000, 1250 (first to last +250)").contains("texture_mb: 120, 130 (first to last +10)").contains("resources: 50, 50 (first to last +0)")
	assert_str(text).contains("peak RAM MB: 400, 460 (first to last +60)").contains("slow frames 20 of 2000 (1%), hitches 4")


func test_in_the_batchs_summary() -> void:
	var batch := Autoplay.new(2)
	assert_str(batch.summary_text("Test Pocha")).not_contains("ADDED UP")  # (no nights yet)
	batch.night_done(1, 2, false, 5, 1, 6.0, "S1 · EP 1/8", BatchRollup.numbers(_stats(400.0, 5), "", 0.38))
	assert_str(batch.summary_text("Test Pocha")).contains("THE BATCH, ADDED UP").contains("peak RAM MB: 400")
	# No embeddings: no scores against a line.
	var nights := [{"night": 1, "ratings": 6.0, "numbers": BatchRollup.numbers(_stats(400.0, 5))}]
	assert_str("\n".join(PackedStringArray(BatchRollup.lines(nights)))).not_contains("bands of")
