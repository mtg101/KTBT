extends RefCounted
## The watchdog: a thread of its own that notes when the game's main thread hasn't moved for
## FROZEN_SECONDS (a freeze: on 30 Nov the game froze when ComfyUI crashed and nothing said
## when or why), with what it was last doing (DebugLog.doing_text: the last note, and any AI
## call or ComfyUI request being waited on), and notes again when it comes back, and how long it
## was gone. The Game autoload starts it and calls beat() every frame; tonight's freezes are
## counted for the stats (NightStats.ran["freezes"]: visit.gd hands it tonight()).

const DebugLog = preload("res://scripts/debug_log.gd")

## How long the main thread can stand still before it's a freeze.
const FROZEN_SECONDS := 10.0
## How often the watchdog looks.
const LOOK_MSEC := 500

var frozen_seconds := FROZEN_SECONDS
var freezes := 0  # tonight's
var longest := 0.0  # ...the longest, in seconds
var _beat := 0  # msec: the main thread's last frame
var _frozen_at := 0  # msec: when the freeze was noted (0: not frozen)
var _running := false
var _thread: Thread
var _lock := Mutex.new()


func start() -> void:
	if _thread != null:
		return
	_beat = Time.get_ticks_msec()
	_running = true
	_thread = Thread.new()
	_thread.start(_watch)


func stop() -> void:
	if _thread == null:
		return
	_lock.lock()
	_running = false
	_lock.unlock()
	_thread.wait_to_finish()
	_thread = null


## The main thread's moved on (every frame): if it had frozen, note it's back, and how long for.
func beat() -> void:
	var now := Time.get_ticks_msec()
	_lock.lock()
	var since := _beat
	var was_frozen := _frozen_at != 0
	_beat = now
	_frozen_at = 0
	if was_frozen:
		freezes += 1
		longest = maxf(longest, (now - since) / 1000.0)
	_lock.unlock()
	if was_frozen:
		DebugLog.say("Freeze", "the game's moving again, after %.1fs standing still" % ((now - since) / 1000.0))


## Whether it's frozen now (noted, not back yet).
func frozen() -> bool:
	_lock.lock()
	var is_frozen := _frozen_at != 0
	_lock.unlock()
	return is_frozen


## Looks once: a freeze is noted the first time the main thread's stood still too long.
## (On the thread, every LOOK_MSEC; tests call it directly.)
func look() -> void:
	var now := Time.get_ticks_msec()
	_lock.lock()
	var still := (now - _beat) / 1000.0
	var newly := _frozen_at == 0 and still >= frozen_seconds
	if newly:
		_frozen_at = now
	_lock.unlock()
	if newly:
		DebugLog.say("Freeze", "the game hasn't moved for %.0fs (%s)" % [still, DebugLog.doing_text()])


## Tonight's, for the stats: {"freezes": how many came back, "longest": seconds}.
func tonight() -> Dictionary:
	_lock.lock()
	var found := {"freezes": freezes, "longest": snappedf(longest, 0.1)}
	_lock.unlock()
	return found


func start_night() -> void:
	_lock.lock()
	freezes = 0
	longest = 0.0
	_lock.unlock()


func _watch() -> void:
	while true:
		_lock.lock()
		var going := _running
		_lock.unlock()
		if not going:
			return
		look()
		OS.delay_msec(LOOK_MSEC)
