class_name Thrower
extends RefCounted
## One entrant's part in a throwing event: the attempt under way and the marks so far. Plain values, so that a thrower
## on another computer can be drawn from what is sent.

const PHASES: Array[StringName] = [&"wait", &"ready", &"build", &"go", &"flight", &"down", &"done"]

var id := 0
var name := ""
var kind := "local"
var nation := ""
var look := {}
var figure: Athlete
var home := Vector3.ZERO            ## where they stand between throws

var easing_s := 0.0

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
var rules := ThrowLevel.of("hard")  ## see ThrowLevel
var drive := RunDrive.new()
var plan := {}                      ## a rival's throw, decided before it starts
var heard_at := -INF                ## when another computer last told us about them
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
	drive.set_level(rules.level)
	enter(&"ready")


func is_acting() -> bool:
	return phase in [&"ready", &"build", &"go", &"flight"]


## What other computers need to draw this thrower: under 200 bytes of plain values, which are smoothed on the way.
## The time in a phase has a name for each phase, so that nobody smooths between the end of one and the start of the next.
func pack() -> Dictionary:
	var number := PHASES.find(phase)
	var out := {"n": attempt, "p": number, "t%d" % number: snappedf(t, 0.001)}
	if phase in [&"build", &"go"]:
		out.merge({"w": snappedf(power, 0.01), "l": snappedf(lift, 0.1), "d": snappedf(way, 0.01), "v": snappedf(drive.speed, 0.01)})
	if not throw.is_empty() and phase in [&"flight", &"down"]:
		out.merge({"g": Vector3(throw[0], throw[1], throw[2]), "f": Vector3(throw[3], throw[4], throw[5])})
	return out


## Returns true when a new throw has left the hand, so that the caller works out its flight.
func unpack(state: Dictionary) -> bool:
	var number := clampi(int(state.p), 0, PHASES.size() - 1)
	var try_number := int(state.n)
	if try_number != attempt or PHASES[number] == &"ready" and phase != &"ready":
		begin(try_number)
	phase = PHASES[number]
	t = float(state.get("t%d" % number, 0.0))
	if state.has("w"):
		power = float(state.w)
		lift = float(state.l)
		way = float(state.d)
		drive.speed = float(state.v)
	if not state.has("g") or not throw.is_empty():
		return false
	var g: Vector3 = state.g
	var f: Vector3 = state.f
	throw = [g.x, g.y, g.z, f.x, f.y, f.z]
	return true
