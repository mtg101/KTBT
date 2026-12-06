#!/usr/bin/env bash
# The long run, overnight (PLAN's Next stages): batches of autoplay nights one after another, most
# important first, so a crash late on still leaves the early ones whole. Each block has a time
# limit: one that runs over (or hangs) is stopped, and the next starts anyway. Every block writes
# its own batch summary (logs/autoplay/, with the batch added up at its end); this script's own log,
# what ran, how long and how it ended, goes in logs/overnight/<when>.txt, and <when>.done appears
# when it's all over. The PC's kept awake meanwhile (tools/keep_awake.ps1).
#
#   bash tools/overnight.sh             the night's run (about 11 hours, the soak filling what's left)
#   bash tools/overnight.sh --try       a few minutes: one short canned night, then one stopped by its limit
#   HOURS=8 bash tools/overnight.sh     a shorter night (the soak stops sooner)
#
# Needs Ollama running for the real-AI blocks (checked at the start, said in the log if not).

cd "$(dirname "$0")/.." || exit 1
GODOT="$(tr -d '\r\n' < tools/godot_path.txt)"
MAIN_BAR="jeong-hee-ne-pocha-1796317382"  # the bar with regulars (39 nights, 6 regulars)
HOURS="${HOURS:-11}"
START=$(date +%s)
DEADLINE=$((START + HOURS * 3600))
STAMP=$(date +%Y-%m-%d_%H%M)
mkdir -p logs/overnight
LOG="logs/overnight/$STAMP.txt"
DONE="logs/overnight/$STAMP.done"

say() { echo "$(date '+%Y-%m-%d %H:%M:%S') $*" | tee -a "$LOG"; }

# The newest batch summary written since a given time (seconds), or "".
summary_since() {
	local since=$1 newest="" f
	for f in logs/autoplay/*.txt; do
		[ -f "$f" ] || continue
		[ "$(stat -c %Y "$f")" -ge "$since" ] || continue
		[ -z "$newest" ] || [ "$f" -nt "$newest" ] && newest="$f"
	done
	echo "$newest"
}

# The bar a batch summary is about: its file name after the date and time (2026-12-06_0130_<bar id>.txt).
bar_of() { basename "$1" .txt | cut -d_ -f3-; }

# A block: its name, its limit in minutes, then the game's options after "--" (--in-front first for
# one that needs the picture). The game starts through tools/launch_quietly.py: minimized and
# unfocused from the start, never over the screen, and stopped at the limit.
block() {
	local name=$1 limit=$2 front=""
	shift 2
	[ "$1" = "--in-front" ] && { front="--in-front"; shift; }
	local left=$(( (DEADLINE - $(date +%s)) / 60 ))
	if [ "$left" -lt 5 ]; then
		say "SKIPPED $name: out of time"
		return 1
	fi
	[ "$limit" -gt "$left" ] && limit=$left
	local began=$(date +%s)
	say "START $name (limit $limit min): $*"
	python tools/launch_quietly.py $front --limit "$limit" -- --path . --audio-driver Dummy -- "$@" >> "logs/overnight/${STAMP}_godot.txt" 2>&1
	local code=$?
	local took=$(( ($(date +%s) - began) / 60 ))
	local summary
	summary=$(summary_since "$began")
	rm -f logs/autoplay/running.json  # (left behind if it was stopped)
	case $code in
		0) say "DONE $name in $took min. Summary: ${summary:-none written}" ;;
		124) say "STOPPED $name at its limit ($took min): it ran over or hung. Summary so far: ${summary:-none written}" ;;
		*) say "ENDED $name with exit $code after $took min (a crash, or the AI stopped). Summary: ${summary:-none written}" ;;
	esac
	LAST_SUMMARY="$summary"
	return 0
}

AWAKE_PID=""
awake() {  # (keep the PC awake; "display" keeps the screen on too)
	[ -n "$AWAKE_PID" ] && kill "$AWAKE_PID" 2>/dev/null
	if [ "$1" = "display" ]; then
		powershell -NoProfile -ExecutionPolicy Bypass -File tools/keep_awake.ps1 -Display &
	else
		powershell -NoProfile -ExecutionPolicy Bypass -File tools/keep_awake.ps1 &
	fi
	AWAKE_PID=$!
}
finish() {
	[ -n "$AWAKE_PID" ] && kill "$AWAKE_PID" 2>/dev/null
	say "ALL OVER after $(( ($(date +%s) - START) / 60 )) min"
	touch "$DONE"
}
trap finish EXIT

say "Overnight run: $([ "$1" = "--try" ] && echo "a try" || echo "$HOURS hours"), log $LOG"
awake
say "Importing any new or changed files first"
"$GODOT" --headless --path . --import > /dev/null 2>&1
if curl -s -m 10 http://127.0.0.1:11434/api/tags > /dev/null; then
	say "Ollama's answering"
else
	say "WARNING: Ollama isn't answering at 127.0.0.1:11434: the real-AI blocks will play offline (the canned AI) or stop"
fi

if [ "$1" = "--try" ]; then
	block "Try 1: one short canned night" 10 --autoplay=1 --hours=21-24 --ai=canned --faces=off --quick-screens --minimized \
		--why="Overnight script, tried: one short canned night that finishes"
	block "Try 2: two nights with a 1-minute limit" 1 --autoplay=2 --hours=21-24 --ai=canned --faces=off --quick-screens --minimized \
		--why="Overnight script, tried: a block stopped at its limit, and the script going on"
	exit 0
fi

# 1. The main run: every check waiting on a long run (PLAN), on the bar with regulars.
block "1 The main run: 16 whole nights, real AI" 330 --autoplay=16 --autoplay-bar="$MAIN_BAR" --faces=off --quick-screens --minimized \
	--why="Overnight 1: the long run's checks: ratings (Stage 6), lines thrown away (Stage 4), the owner as the bottleneck (Stage 7), the callback line, memory over hours; the AI's captions and requests, the 2am call and the piggyback with the real AI"

# 2. Embeddings off, on the same bar: what they add to picking regulars' moments.
block "2 Embeddings off: 8 short nights" 60 --autoplay=8 --autoplay-bar="$MAIN_BAR" --hours=21-24 --embed=off --faces=off --quick-screens --minimized \
	--why="Overnight 2: picking regulars' moments by their words alone (embeddings off), against block 1's by meaning"

# 3. A brand-new bar, a season: making a bar and its founding regulars with the real AI.
NEW_BAR=""
block "3 A new bar: a season, 8 whole nights" 150 --autoplay=8 --faces=off --quick-screens --minimized \
	--why="Overnight 3: a new bar made by the real AI, its founding regulars, and a first season with everything new in it"
[ -n "$LAST_SUMMARY" ] && NEW_BAR=$(bar_of "$LAST_SUMMARY")
[ -n "$NEW_BAR" ] && say "The new bar: $NEW_BAR" || { NEW_BAR="$MAIN_BAR"; say "No new bar to carry on: blocks 4 and 5 on $MAIN_BAR"; }

# 4. Stills: in front (nothing's drawn minimized), the screen kept on.
awake display
block "4 Stills: 2 whole nights, in front" 60 --in-front --autoplay=2 --autoplay-bar="$NEW_BAR" --faces=off --quick-screens --stills=2 \
	--why="Overnight 4: stills every 2 seconds for Claude to look at: the TV screens, 3am, the piggyback, the mouths"
awake

# 5. Faces on: the casting photos (Stage 3).
block "5 Faces on: 3 short nights" 90 --autoplay=3 --autoplay-bar="$NEW_BAR" --hours=21-24 --quick-screens --minimized \
	--why="Overnight 5: faces on, for Stage 3's casting photos (each regular's best score)"

# 6. The soak: canned AI, short nights, till the time's up: crashes, and memory creeping up.
SOAK=1
while [ $(( (DEADLINE - $(date +%s)) / 60 )) -ge 15 ]; do
	block "6 Soak, batch $SOAK: 30 short canned nights" 150 --autoplay=30 --autoplay-bar="$NEW_BAR" --hours=21-24 --ai=canned --faces=off --quick-screens --minimized \
		--why="Overnight 6: the soak, batch $SOAK: crashes, and memory creeping up over many nights" || break
	SOAK=$((SOAK + 1))
done
