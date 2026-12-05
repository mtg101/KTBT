extends RefCounted
## Drinking too much (PLAN's Richer play, its first part, 5 Dec): past DOZE_FROM drinks, now and
## then someone nods off face-down on the counter for a while, and the owner drapes a jacket over
## their shoulders and lets them sleep. While they doze they're out of the talk (the owner's turns,
## the counter's chats); they wake when their time's up, or after a while, and their conversation
## knows. And after 1am, someone a few drinks in (most likely someone heartbroken) rings their ex
## from the counter, once a night, in front of everyone (술김에?! on TV). Pure: the rolls are passed
## in. And the piggyback home: one of a group who's had CARRY_FROM drinks or more, carried out on
## the back of whichever of them had fewest.

const DOZE_FROM := 4  # drinks on their table (bottles, glasses) before they might
const CHECK_EVERY := 15.0  # game minutes between looks round the counter for someone nodding off
const DOZE_CHANCE := 0.25  # ...that someone who's had enough does
const DOZE_MINUTES := Vector2(20, 45)  # how long they sleep, at least and at most (game minutes)
const MOST_A_NIGHT := 2  # nods off a night, at most (and one at a time)

const NODS_OFF := "%s's head sinks slowly onto the counter, and %s nods off, face-down beside the bottles."
const DRAPES := "%s fetches a jacket from behind the counter and drapes it over %s's shoulders. Let them sleep."
const WAKES := "%s wakes with a start, the jacket sliding off, and looks round as if nothing happened."
## For their conversation, as they wake (%s: the owner's name).
const TOLD := "You dozed off face-down on the counter for a while, and %s put a jacket over your shoulders. You've just woken up."
## For the night's story (the diary, "Previously on…").
const STORY := "%s had one too many and dozed off face-down on the counter; the owner draped a jacket over them."


## Whether someone nods off now: drinks, how many they've had; dozed_tonight, how many have
## tonight; someone_dozing, whether anyone's asleep at the counter already; content, the show's
## content setting (rules/content_setting.gd: at Family it stays light, merry and never drunk).
static func dozes_off(drinks: int, roll: float, dozed_tonight: int, someone_dozing: bool, content: String = "standard") -> bool:
	if content == "family" or drinks < DOZE_FROM or dozed_tonight >= MOST_A_NIGHT or someone_dozing:
		return false
	return roll < DOZE_CHANCE


## How long they sleep, in game minutes (roll: 0 to 1).
static func doze_minutes(roll: float) -> float:
	return lerpf(DOZE_MINUTES.x, DOZE_MINUTES.y, clampf(roll, 0.0, 1.0))


const CALL_FROM := 3  # drinks before someone might ring their ex
const CALL_AFTER := 25 * 60  # the clock (minutes from the evening's midnight before): not before 1am
const CALL_CHANCE := 0.1  # each look round, that someone who's had enough rings...
const HEARTBROKEN_CHANCE := 0.45  # ...and that someone heartbroken does
## Words in someone's mood or reason for coming that say heartbroken.
## (And "ex" as a word of its own, an ex-boyfriend too: not "exams".)
const HEARTBROKEN := ["broke up", "break-up", "breakup", "dumped", "divorce", "heartbr", "split up", "left her", "left him",
	"cheated", "lonely", "jilted", "wedding"]
## How the call goes (rolled): for their line.
const CALL_HOW := ["they've picked up, sleepy and surprised", "it's gone to voicemail, and you're leaving a message",
	"they've picked up, and gone very quiet"]
const DIALS := "%s stares at the phone for a long moment, then presses call."
const CALL_MOMENT := "It's past one, you're a few drinks in, and you've just rung your ex, right here at the counter, before anyone could stop you: %s. Say what you say into the phone, everyone listening."
const CALL_HAPPENED := "%s, a few drinks in, has just rung their ex from the counter, in front of everyone."
## For the night's story.
const CALL_STORY := "Past one, %s, a few drinks in, rang their ex from the counter, in front of everyone."


## Whether someone's heartbroken, by their mood and their reason for coming tonight.
static func heartbroken(customer: Dictionary) -> bool:
	var about := (str(customer.get("mood", "")) + " " + str(customer.get("reason", ""))).to_lower()
	var ex := RegEx.create_from_string("\\bex\\b")
	return HEARTBROKEN.any(func(word): return about.contains(word)) or ex.search(about) != null


## Whether someone rings their ex now: drinks, how many they've had; clock, the night's clock;
## sad, heartbroken; called, whether anyone has tonight (once a night); content, as dozes_off.
static func calls_ex(drinks: int, clock: float, roll: float, sad: bool, called: bool, content: String = "standard") -> bool:
	if content == "family" or called or drinks < CALL_FROM or clock < CALL_AFTER:
		return false
	return roll < (HEARTBROKEN_CHANCE if sad else CALL_CHANCE)


## Their moment (roll: 0 to 1, how the call goes).
static func call_moment(roll: float) -> String:
	return CALL_MOMENT % CALL_HOW[clampi(int(roll * CALL_HOW.size()), 0, CALL_HOW.size() - 1)]


const CARRY_FROM := 4  # drinks before someone leaving with others is carried home
const CARRIES := "%s can barely stand. %s crouches down: \"Hop on.\" And %s climbs onto %s's back."
## For the night's story.
const CARRY_STORY := "%s, a few too many in, was piggybacked home by %s."


## Who's carried home and who carries them, as a group goes, or {} if nobody: drinks, each of
## them's (name -> drinks tonight). The drunkest, past CARRY_FROM, on the back of whoever had
## fewest (if they had fewer). Never at Family.
static func piggyback(drinks: Dictionary, content: String = "standard") -> Dictionary:
	if content == "family" or drinks.size() < 2:
		return {}
	var carried := ""
	var carrier := ""
	for who in drinks:
		if carried == "" or int(drinks[who]) > int(drinks[carried]):
			carried = str(who)
	if int(drinks[carried]) < CARRY_FROM:
		return {}
	for who in drinks:
		if str(who) != carried and (carrier == "" or int(drinks[who]) < int(drinks[carrier])):
			carrier = str(who)
	if int(drinks[carrier]) >= int(drinks[carried]):
		return {}
	return {"carried": carried, "carrier": carrier}
