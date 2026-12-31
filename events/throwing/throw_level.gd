class_name ThrowLevel
extends RefCounted
## What the player's level changes in the throws. The shared numbers are in Levels; only the pace is the throws' own.
##   pace    how fast the moment of the throw goes by; 0.6 leaves a beginner time to read and react
##   early, late   how long before and after the best moment still counts as perfect, on the throw's own clock
##   help    letting go too soon is not a throw yet, one who holds on too long throws anyway instead of stepping out, and
##           throws come down between the lines

const PACE := {"beginner": 0.6, "easy": 0.75, "normal": 0.9, "hard": 1.0}
## Free for everybody, because pads and screens are a moment late.
const PAD_EARLY_S := 0.02
const PAD_LATE_S := 0.045
const WORST_S := 0.17                 ## no error counts for more than this with help


static func of(level: String) -> Dictionary:
	level = Levels.known(level)
	var pace: float = PACE[level]
	var free: float = Levels.PLAYER[level].free_s
	return {"level": level, "pace": pace, "help": Levels.helps(level), "early": (PAD_EARLY_S + free) * pace, "late": (PAD_LATE_S + free) * pace}


## The error to judge by, in seconds, for a moment t on the throw's clock.
static func off(rules: Dictionary, t: float, best: float) -> float:
	var out: float = (t - best) / rules.pace
	out = maxf(out - PAD_LATE_S, 0.0) if out > 0.0 else minf(out + PAD_EARLY_S, 0.0)
	out = Levels.eased(rules.level, out)
	return clampf(out, -WORST_S, WORST_S) if rules.help else out


## The green part of a meter that runs on the throw's clock: what is perfect, and a little more that costs next to nothing.
static func green(rules: Dictionary, best: float) -> Array:
	var extra: float = 0.04 * Levels.window(rules.level) * rules.pace
	return [best - rules.early - extra, best + rules.late + extra]
