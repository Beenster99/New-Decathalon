class_name Thrower
extends RefCounted
## One entrant's part in a throwing event: the attempt under way and the marks so far. Plain values, so that a thrower
## on another computer can be drawn from what is sent.

const PHASES: Array[StringName] = [&"wait", &"ready", &"build", &"go", &"flight", &"down", &"done"]

var id := 0
var name := ""
var kind := "local"
var look := {}
var figure: Athlete
var home := Vector3.ZERO            ## where they stand between throws

var attempt := 0
var phase := &"wait"
var t := 0.0                        ## seconds in this phase
var since_start := 0.0              ## seconds since this attempt began
var power := 0.0                    ## 0 to 1
var lift := 0.0                     ## degrees
var way := 0.0                      ## metres run, or turns made
var score := 0.0                    ## how well the beats were hit, for the discus
var throw: Array = []               ## speed, up, side, x, y, z at release
var flight := {}
var why := ""                       ## why the attempt is a foul
var tries: Array = []               ## [{mark, status, side}]
var drive := RunDrive.new()
var plan := {}                      ## a rival's throw, decided before it starts
var last := {}                      ## the result just made
var auto := {}                      ## what a thrower that plays by itself does next


func best() -> float:
	var out := -1.0
	for one: Dictionary in tries:
		if one.status == SportEvent.OK:
			out = maxf(out, one.mark)
	return out


func enter(to: StringName, at := 0.0) -> void:
	phase = to
	t = at


func begin(number: int) -> void:
	attempt = number
	since_start = 0.0
	power = 0.0
	lift = 0.0
	way = 0.0
	score = 0.0
	throw = []
	flight = {}
	why = ""
	last = {}
	auto = {}
	drive = RunDrive.new()
	enter(&"ready")


func is_acting() -> bool:
	return phase in [&"ready", &"build", &"go", &"flight"]


func pack() -> Dictionary:
	var marks := []
	for one: Dictionary in tries:
		marks.append([snappedf(one.mark, 0.01) if one.status == SportEvent.OK else -1.0, snappedf(one.side, 0.1)])
	return {"a": attempt, "p": PHASES.find(phase), "t": snappedf(t, 0.001), "s": snappedf(since_start, 0.01),
		"v": [snappedf(power, 0.01), snappedf(lift, 0.1), snappedf(way, 0.01), snappedf(score, 0.01), snappedf(drive.speed, 0.01)],
		"r": throw, "w": why, "m": marks}


## Returns true when a new throw has left the hand, so that the caller works out its flight.
func unpack(state: Dictionary, late_s: float) -> bool:
	var to: StringName = PHASES[clampi(int(state.p), 0, PHASES.size() - 1)]
	var at := float(state.t) + clampf(late_s, 0.0, 0.3)
	var released: bool = not (state.r as Array).is_empty() and (throw.is_empty() or int(state.a) != attempt)
	# Small differences are only the network's, and following them would make the figure tremble.
	if to != phase or int(state.a) != attempt or absf(at - t) > 0.08:
		t = at
	phase = to
	attempt = int(state.a)
	since_start = float(state.s)
	power = float(state.v[0])
	lift = float(state.v[1])
	if absf(way - float(state.v[2])) > 0.6 or to == &"ready":
		way = float(state.v[2])
	score = float(state.v[3])
	drive.speed = float(state.v[4])
	throw = (state.r as Array).duplicate()
	why = str(state.w)
	return released
