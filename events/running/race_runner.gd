class_name RaceRunner
extends RefCounted
## One athlete in a race, whoever moves them: this computer's player, a player elsewhere or a rival.

const LEAN_M := 0.32            ## how far a dip puts the chest ahead
const LEAN_IN_S := 0.12
const LEAN_HOLD_S := 0.34
const LEAN_OUT_S := 0.65

var id := 0
var name := ""
var kind := "local"
var level := Levels.UNSAID      ## how much is asked of this player, see Levels
var helped := false             ## hurdles: this take-off was the athlete's own idea
var lane := 1
var figure: Athlete
var kit := Color.WHITE
var drive := RunDrive.new()     ## the local player's only
var pace: RivalPace             ## a rival's only

var distance := 0.0
var speed := 0.0                ## on screen, so in the 1500 m faster than on the race clock
var energy := 1.0
var held_until := 0.0           ## after a false start
var dip_at := INF
var done := false
var stopped_at := INF           ## when they had pulled up after the finish
var mark := 0.0
var status := ""

var out_m := 0.35               ## 1500 m: metres from the kerb
var drift := 0.0               ## 1500 m: metres a second outwards
var sheltered := false
var kick_at := INF
var air_from := -INF            ## hurdles: where the last take-off was, and how long the flight is
var air_m := 0.0
var stumble_at := -INF
var next_hurdle := 0
var downed := 0                 ## hurdles knocked over, one bit each

var told := {}                  ## the newest state from another computer
var told_at := 0.0


func lean(clock_s: float) -> float:
	var t := clock_s - dip_at
	if t <= 0.0 or t >= LEAN_OUT_S:
		return 0.0
	if t < LEAN_IN_S:
		return LEAN_M * t / LEAN_IN_S
	return LEAN_M * (1.0 - smoothstep(LEAN_HOLD_S, LEAN_OUT_S, t))


func in_air() -> bool:
	return distance >= air_from and distance < air_from + air_m


## 0 at take-off, 1 at landing.
func flight() -> float:
	return clampf((distance - air_from) / air_m, 0.0, 1.0) if air_m > 0.0 else 1.0
