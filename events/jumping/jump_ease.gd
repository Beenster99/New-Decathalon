class_name JumpEase
extends RefCounted
## What a player's level changes in the three jumps, beyond the numbers that all events share in Levels. Times are real seconds.
##   kind    times the event's kindness: higher makes slower tapping cost more, where the level already asks for fewer taps
##   early   a press this much before the best spot waits for it
##   late    a press this much after it still counts from there
##   pull    metres lost at the take-off for each metre that such a press was off
##   pace    how fast the time in the air runs: slower gives more time to act
##   curve   the high jump's curve starts by itself
##   bold    share of the room to spare that goes into the next height offered

const LEVELS := {
	"beginner": {"kind": 1.0, "early": 9.0, "late": 0.25, "pull": 0.3, "pace": 0.5, "curve": true, "bold": 0.7},
	"easy": {"kind": 1.0, "early": 0.25, "late": 0.2, "pull": 0.3, "pace": 0.6, "curve": false, "bold": 0.7},
	"normal": {"kind": 1.3, "early": 0.0, "late": 0.0, "pull": 0.0, "pace": 0.7, "curve": false, "bold": 0.8},
	"hard": {"kind": 1.0, "early": 0.0, "late": 0.0, "pull": 0.0, "pace": 0.7, "curve": false, "bold": 0.8}}
