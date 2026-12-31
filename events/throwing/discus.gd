class_name Discus
extends ThrowEvent
## Tap the two step buttons in turn to spin faster, and press action once as the athlete faces the field. The tapping gives
## the speed and the one press gives the direction. The first tap starts the turn, which always takes the same time.

const BEST_AT_S := 2.62                            ## after the first tap
const TOO_LATE_S := 3.0
const LISTENS_S := 2.0                             ## presses before this do nothing, so a nervous thumb costs nothing
const TOO_SOON_S := 2.3                            ## the same with help
const SPUN_S := 1.9                                ## the spin is settled here, so that the hands are free for the press
const TURN_RATE := 150.0                           ## degrees of direction for a second's error
## The stadium's cage: half as wide as this at the sides, narrowing to a gate this wide and this far ahead.
const CAGE_SIDE := 4.9
const CAGE_NARROWS := 3.0
const GATE_SIDE := 3.3
const GATE_AHEAD := 6.8
const LIFT := 36.0                                 ## always the same, so there is one thing to time
const GATHER_S := 0.42
const WEAKEST := 14.5
const STRONGEST := 23.4
const RELEASE_AT := Vector3(0.75, 1.75, -0.8)


func event_id() -> String:
	return "discus"


func _prepare() -> void:
	position = ThrowGround.place("DISCUS_CIRCLE")
	ground.radius = 1.25


func _usual_lift() -> float:
	return LIFT


func _waiting_corner() -> Vector3:
	return Vector3(-3.0, 0, 6.6)


func _paint_implement(on: Flat) -> void:
	ThrowInk.discus(on)


func _loose_implement(_who: Thrower, at: Vector3, speed: Vector3) -> Node3D:
	var shape := CylinderShape3D.new()
	shape.radius = 0.11
	shape.height = 0.04
	return _body(2.0, shape, at + Vector3(0, 0.08, 0), Vector3(speed.x * 0.3, 1.4, speed.z * 0.3), _new_implement())


func _tap(who: Thrower, action: StringName, at_s: float) -> void:
	if who.phase == &"ready":
		who.enter(&"build", clock_s - at_s)
	who.drive.step(action, at_s)


func _is_paced(who: Thrower) -> bool:
	return who.phase == &"build"


func _action_down(who: Thrower, at_s: float) -> void:
	if who.phase != &"build":
		return
	var t := _when(who, at_s)
	if t < (TOO_SOON_S if who.rules.help else LISTENS_S):
		return
	var off := ThrowLevel.off(who.rules, t, BEST_AT_S)
	var side := clampf(_side_of_throw(who, off * -TURN_RATE), -80.0, 80.0)
	if meets_net(side):
		who.why = "cage"
	_let_go(who, speed_for(who.power, off), LIFT, side, RELEASE_AT, clock_s - at_s)


## off is how many seconds from the best moment, as ThrowLevel counts it.
static func speed_for(power: float, off: float) -> float:
	return lerpf(WEAKEST, STRONGEST, clampf(power, 0.0, 1.0)) * (1.0 - 0.25 * clampf(absf(off) / 0.3, 0.0, 1.0))


static func meets_net(side: float) -> bool:
	return absf(RELEASE_AT.x + tan(deg_to_rad(side)) * (GATE_AHEAD + RELEASE_AT.z)) > GATE_SIDE


## A throw that is far too early or late meets the net and drops.
func _work_out_flight(who: Thrower) -> void:
	super(who)
	if not meets_net(float(who.throw[2])):
		return
	var points: PackedVector3Array = who.flight.points
	var i := 1
	while i < points.size() - 1 and absf(points[i].x) < lerpf(CAGE_SIDE, GATE_SIDE, clampf(inverse_lerp(-CAGE_NARROWS, -GATE_AHEAD, points[i].z), 0.0, 1.0)):
		i += 1
	points.resize(i + 1)
	var at: Vector3 = points[i]
	var fall := 0.0
	while at.y > 0.0:
		fall += ThrowFlight.G * ThrowFlight.STEP_S
		at += Vector3(-at.x * 0.004, -fall * ThrowFlight.STEP_S, -at.z * 0.004)
		at.y = maxf(at.y, 0.0)
		points.append(at)
	who.flight.points = points
	who.flight.time = (points.size() - 1) * ThrowFlight.STEP_S
	who.flight.land = at


func _play(who: Thrower, delta: float) -> void:
	if who.phase != &"build" or who.kind == "remote":
		return
	who.drive.advance(delta, clock_s)
	if who.t < SPUN_S:
		who.power += (who.drive.drive - who.power) * (1.0 - exp(-delta * who.rules.pace / GATHER_S))
	who.lift = LIFT * smoothstep(SPUN_S, BEST_AT_S - 0.1, who.t)
	if who.t > TOO_LATE_S:
		if who.rules.help:
			_action_down(who, clock_s)
		else:
			_foul(who, "step")


func _auto(who: Thrower, skill: float) -> void:
	if who.phase == &"ready" or who.t < SPUN_S:
		_auto_taps(who, lerpf(4.0, 8.5, skill))
	var miss := clampf(_rng(who.id, who.attempt, "hand").randfn(0.0, 0.11), -0.2, 0.2) * (1.0 - skill)
	if who.phase == &"build" and who.t >= BEST_AT_S + miss:
		_action_down(who, clock_s - (who.t - BEST_AT_S - miss) / who.rules.pace)


## Turns made by this time: slow at first and quickest at the release.
static func turns(t: float) -> float:
	return 1.5 * pow(clampf(t / BEST_AT_S, 0.0, 1.2), 1.7)


func _pose(who: Thrower) -> void:
	var figure := who.figure
	match who.phase:
		&"ready":
			figure.position = Vector3(0, 0, 0.7)
			figure.rotation.y = PI
			figure.pose(&"discus_ready", fmod(who.t / 1.8, 1.0), 0.0)
		&"build":
			var made := turns(who.t)
			figure.rotation.y = PI + made * TAU
			figure.position = Vector3(0.12 * sin(made * TAU), 0, lerpf(0.7, -0.5, smoothstep(0.3, 1.25, made)))
			if made < 1.15:
				figure.pose(&"discus_spin", made, 0.0)
			else:
				figure.pose(&"discus_throw", (made - 1.15) / 0.35 * 0.5, 0.0)
		&"flight":
			figure.rotation.y = PI + 1.5 * TAU + deg_to_rad(-float(who.throw[2])) + 2.2 * (1.0 - exp(-who.t * 3.0))
			figure.position = Vector3(0, 0, -0.5)
			figure.pose(&"discus_throw", 0.5 + 0.5 * smoothstep(0.0, 0.9, who.t), 0.0)
		&"down":
			figure.pose(&"slump" if who.last.get("status") == FOUL else &"cheer", clampf(who.t / 1.2, 0.0, 1.0), 0.0)
		_:
			figure.pose(&"stand", 0.0, 0.0)


func _held(who: Thrower) -> Transform3D:
	var tilt := deg_to_rad(maxf(who.lift, 0.0) * 0.6)
	return Transform3D(Basis(Vector3.UP, who.figure.rotation.y) * Basis(Vector3.BACK, tilt), to_local(who.figure.hand(&"r").origin))


func _flying(who: Thrower, t: float) -> Transform3D:
	var out := super(who, t)
	out.basis = out.basis * Basis(Vector3.BACK, 0.18) * Basis(Vector3.UP, t * 40.0)
	return out


func _close_views() -> Vector3:
	return Vector3(10.0, 14.0, 1.0)


func _guide_angle(who: Thrower) -> float:
	return who.lift if who.phase == &"build" and who.t > SPUN_S else -1.0


func _guide_from(_who: Thrower) -> Vector3:
	return RELEASE_AT


func _tell(who: Thrower) -> Dictionary:
	var spin := {"id": "power", "value": who.power, "good_from": 0.8, "good_to": 1.0, "text": "Spin"}
	match who.phase:
		&"ready":
			return {"title": "Discus" if who.attempt <= 1 else "Attempt %d" % who.attempt,
				"hint": "Tap {step_left} {step_right} in turn, fast, to spin", "meters": [spin]}
		&"build":
			var turn := {"id": "turn", "value": clampf(who.t / TOO_LATE_S, 0.0, 1.0), "good_from": ThrowLevel.green(who.rules, BEST_AT_S)[0] / TOO_LATE_S,
				"good_to": ThrowLevel.green(who.rules, BEST_AT_S)[1] / TOO_LATE_S, "text": "Turn"}
			var hint := "Keep tapping {step_left} {step_right}"
			if _is_time(who, BEST_AT_S):
				hint = "Press {action} now!"
			elif who.t > SPUN_S:
				hint = "Press {action} in the green"
			return {"title": "", "hint": hint, "meters": [turn, spin]}
	return {"title": ""}
