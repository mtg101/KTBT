extends RefCounted
## Drinking too much (PLAN's Richer play, its first part, 5 Dec): past DOZE_FROM drinks, now and
## then someone nods off face-down on the counter for a while, and the owner drapes a jacket over
## their shoulders and lets them sleep. While they doze they're out of the talk (the owner's turns,
## the counter's chats); they wake when their time's up, or after a while, and their conversation
## knows. Pure: the rolls are passed in. (The rest, the 2am call to an ex and the piggyback home,
## are still in PLAN.)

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
