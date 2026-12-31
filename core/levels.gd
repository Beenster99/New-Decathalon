class_name Levels
extends RefCounted
## How much is asked of a player, and how good the rivals are. All the numbers of the four levels are here.
##
## A player's own level is the key "level" in their entrant, and changes only their own task: marks and points count the
## same for everybody. options.difficulty is the rivals' strength. Events ask with the level's name:
##
##   var level := Levels.of(entrant)
##   drive.set_level(level)                                # taps a second and rhythm, for every run-up
##   var off := Levels.eased(level, at_s - best_s)         # a press's error in seconds, made smaller. 0 is perfect
##   if Levels.helps(level): ...                           # does what the player forgot, instead of a foul

const ALL := ["beginner", "easy", "normal", "hard"]
const NAMES := {"beginner": "Beginner", "easy": "Easy", "normal": "Normal", "hard": "Hard"}
const ABOUT := {
	"beginner": "For a first time. Gentle tapping, and your athlete helps with the timing",
	"easy": "Slower tapping, more time for every press and no fouls for a late one",
	"normal": "Quick, even tapping and good timing",
	"hard": "Fast fingers, exact timing and strong rivals"}
const DEFAULT := "beginner"     ## until a player chooses
const UNSAID := "normal"        ## for an entrant without the key

const PLAYER := {
	## taps: steps a second for full speed, as a share of what hard asks. wobble: how uneven a step may be without loss.
	## rough: how much uneven steps cost. free_s and window: see eased(). late_m: a foot this far over a line is put on it.
	## pace: in the long races the athlete holds back at this share of the steady speed rather than run dry. 0: no help.
	## held: the share of the wait after a false start. helps: see helps().
	"beginner": {"taps": 0.47, "wobble": 1.0, "rough": 0.0, "free_s": 0.1, "window": 3.0, "late_m": 1.0, "pace": 0.74, "held": 0.0, "helps": true},
	"easy": {"taps": 0.62, "wobble": 0.35, "rough": 0.4, "free_s": 0.05, "window": 1.8, "late_m": 0.6, "pace": 0.82, "held": 0.4, "helps": true},
	"normal": {"taps": 0.87, "wobble": 0.17, "rough": 0.8, "free_s": 0.02, "window": 1.25, "late_m": 0.35, "pace": 0.0, "held": 0.8, "helps": false},
	"hard": {"taps": 1.0, "wobble": 0.12, "rough": 1.0, "free_s": 0.0, "window": 1.0, "late_m": 0.2, "pace": 0.0, "held": 1.0, "helps": false}}

## Added to a rival's skill, which goes from 0 to 1, and how much a good or bad day can change it.
const RIVALS := {"beginner": -0.45, "easy": -0.3, "normal": -0.05, "hard": 0.26}
const RIVALS_FORM := {"beginner": 0.12, "easy": 0.1, "normal": 0.07, "hard": 0.07}


## A player's level. Rivals and unknown names count as the usual one, so that nothing can break on a word from elsewhere.
static func of(entrant: Dictionary) -> String:
	return known(entrant.get("level", UNSAID))


static func known(level: Variant) -> String:
	return level if level is String and PLAYER.has(level) else UNSAID


static func taps(level: String) -> float: return PLAYER[known(level)].taps
static func wobble(level: String) -> float: return PLAYER[known(level)].wobble
static func roughness(level: String) -> float: return PLAYER[known(level)].rough
static func window(level: String) -> float: return PLAYER[known(level)].window
static func late_m(level: String) -> float: return PLAYER[known(level)].late_m
static func pace(level: String) -> float: return PLAYER[known(level)].pace
static func held(level: String) -> float: return PLAYER[known(level)].held
## The athlete does alone what the player forgot or left too late: jumps, plants, lets go. Pressing well is still better.
static func helps(level: String) -> bool: return PLAYER[known(level)].helps


## How far a press was from the best moment, in seconds and before it if negative, as this level counts it: a first bit is
## free, and the rest counts for less. Judge with the result as if the press had been that far off.
static func eased(level: String, off_s: float) -> float:
	var row: Dictionary = PLAYER[known(level)]
	return signf(off_s) * maxf(absf(off_s) - row.free_s, 0.0) / row.window


## The other way round: how far off a press may really be to count as this far off. For the good range of a meter.
static func room(level: String, off_s: float) -> float:
	var row: Dictionary = PLAYER[known(level)]
	return off_s * row.window + row.free_s
