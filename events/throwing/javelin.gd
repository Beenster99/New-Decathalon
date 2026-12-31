class_name Javelin
extends ThrowEvent
## Run up with the two step buttons, hold action to draw the arm back while the point rises, and let go before the line.
## Speed gives most of the distance. The throw is measured from the line, so letting go far behind it costs metres.

const START_M := 30.0             ## of run-up
const TOP_SPEED := 8.4
const FLATTEST := 14.0
const LIFT_RATE := 60.0           ## degrees a second while action is held
const BEST_LIFT := 35.0
const BEST_HOLD_S := (BEST_LIFT - FLATTEST) / LIFT_RATE
const TOO_SOON_S := 0.12          ## with help, letting go before this is not a throw yet
const WEAKEST := 14.0             ## metres a second from a standing throw
const STRONGEST := 28.4
const HAND := Vector3(0.3, 2.0, -0.45)
const LENGTH := 2.6
const ARM_S := 0.11               ## the arm still has this far to come when action goes up


func event_id() -> String:
	return "javelin"


func _prepare() -> void:
	position = ThrowGround.place("JAVELIN_LINE")
	ground.apex = Vector3(0, 0, 8)
	ground.radius = 8.0
	ground.half_angle = 14.48
	_trail_after_s = 0.3
	_guide_gap = LENGTH / 2.0 + 0.15


func _usual_lift() -> float:
	return BEST_LIFT


func _waiting_corner() -> Vector3:
	return Vector3(-3.2, 0, 13.0)


## Seen from the side a javelin must point nearly along its path; the sums let the point drop much later.
func _drawn_tilt(flight: Dictionary, t: float) -> float:
	var from := clampf(t - 0.05, 0.0, flight.time - 0.1)
	var go: Vector3 = ThrowFlight.point_at(flight, from + 0.1) - ThrowFlight.point_at(flight, from)
	return lerpf(ThrowFlight.tilt_at(flight, t), atan2(go.y, Vector2(go.x, go.z).length()), 0.75)


func _paint_implement(on: Flat) -> void:
	ThrowInk.javelin(on)


## It stays in the turf and shivers.
func _loose_implement(who: Thrower, at: Vector3, _speed: Vector3) -> Node3D:
	var out := _new_implement()
	var turn := Basis(Vector3.UP, -deg_to_rad(float(who.throw[2])))
	var steep := minf(_drawn_tilt(who.flight, who.flight.time), -0.35)
	var lay := func(shake: float) -> void:
		var pointing := turn * Basis(Vector3.RIGHT, steep + shake)
		out.transform = Transform3D(pointing, at + pointing * Vector3(0, 0, LENGTH / 2.0 - 0.14))
	lay.call(0.0)
	out.ready.connect(func() -> void:
		out.create_tween().tween_method(func(t: float) -> void: lay.call(0.07 * exp(-t * 4.0) * sin(t * 55.0)), 0.0, 1.4, 1.4))
	return out


func _tap(who: Thrower, action: StringName, at_s: float) -> void:
	if who.phase == &"ready":
		who.enter(&"build", clock_s - at_s)
		who.drive.top_speed = TOP_SPEED
	if who.phase == &"build":
		who.drive.step(action, at_s)


func _action_down(who: Thrower, at_s: float) -> void:
	if who.phase == &"build" and who.way > (START_M - 14.0 if who.rules.help else 1.0):
		who.enter(&"go", clock_s - at_s)


func _action_up(who: Thrower, at_s: float) -> void:
	if who.phase != &"go":
		return
	if who.rules.help and who.way < START_M and _when(who, at_s) < TOO_SOON_S:
		return
	var late := clock_s - at_s
	var left := START_M - who.way + who.drive.speed * late
	if left <= -_forgiven_m(who) and not who.rules.help:
		_foul(who, "line")
		return
	left = maxf(left, 0.02)
	var side := _side_of_throw(who, (1.0 - who.drive.evenness) * 12.0 * (1.0 if who.attempt % 2 else -1.0))
	_let_go(who, speed_for(who.drive.speed), _lift_after(who, _when(who, at_s)), side, HAND + Vector3(0, 0, left), late)


## Metres over the line that still count as on it.
func _forgiven_m(who: Thrower) -> float:
	return maxf(Levels.late_m(who.rules.level), who.drive.speed * ThrowLevel.PAD_LATE_S)


func _lift_after(who: Thrower, held_s: float) -> float:
	return lift_for(BEST_HOLD_S + ThrowLevel.off(who.rules, held_s, BEST_HOLD_S))


static func lift_for(held_s: float) -> float:
	return clampf(FLATTEST + LIFT_RATE * held_s, FLATTEST, 65.0)


static func speed_for(running: float) -> float:
	return lerpf(WEAKEST, STRONGEST, clampf(running / TOP_SPEED, 0.0, 1.0))


func _play(who: Thrower, delta: float) -> void:
	if who.phase == &"ready":
		return
	if who.kind == "remote":
		who.way += who.drive.speed * delta
	else:
		if who.rules.help and who.phase == &"go":
			who.drive._last_at = clock_s                # the run does not fade while the arm is drawn back
		who.drive.advance(delta, clock_s)
		who.way = who.drive.distance
	who.power = who.drive.speed / TOP_SPEED
	who.lift = _lift_after(who, who.t) if who.phase == &"go" else 0.0
	if who.kind != "remote" and who.way >= START_M + (_forgiven_m(who) if who.phase == &"go" else 0.0):
		if who.rules.help:
			who.phase = &"go"
			_action_up(who, clock_s)
		else:
			_foul(who, "line")


func _auto(who: Thrower, skill: float) -> void:
	var loose := 1.0 - skill
	var rng := _rng(who.id, who.attempt, "hand")
	var hold := (BEST_LIFT - FLATTEST) / LIFT_RATE + clampf(rng.randfn(0.0, 0.16), -0.3, 0.3) * loose
	if who.phase in [&"ready", &"build"]:
		_auto_taps(who, lerpf(4.5, 8.5, skill))
		if who.phase == &"build" and START_M - who.way < who.drive.speed * hold + 0.7 + (1.5 + 3.0 * rng.randf()) * loose:
			_action_down(who, clock_s)
	elif who.phase == &"go" and who.t >= hold:
		_action_up(who, clock_s - (who.t - hold))


func _pose(who: Thrower) -> void:
	var figure := who.figure
	figure.rotation.y = 0.0
	match who.phase:
		&"ready":
			figure.position = Vector3(0, 0, START_M)
			figure.pose(&"javelin_run", 0.0, 0.0)
		&"build":
			figure.position = Vector3(0, 0, START_M - who.way)
			figure.pose(&"javelin_run", who.way, who.drive.speed)
		&"go":
			figure.position = Vector3(0, 0, START_M - who.way)
			figure.pose(&"javelin_draw", who.way, who.drive.speed)
		&"flight":
			# He stops within two metres, and never past the line.
			var from: float = who.throw[5] - HAND.z
			var to := maxf(from - 2.0, minf(from, 0.35))
			figure.position = Vector3(0, 0, lerpf(from, to, 1.0 - exp(-who.t * 4.0)))
			figure.pose(&"javelin_throw", clampf(0.35 + who.t * 1.4, 0.0, 1.0) if who.t < ARM_S else 0.5 + 0.5 * smoothstep(ARM_S, 0.9, who.t), 0.0)
		&"down":
			figure.pose(&"slump" if who.last.get("status") == FOUL else &"cheer", clampf(who.t / 1.2, 0.0, 1.0), 0.0)
		_:
			figure.pose(&"stand", 0.0, 0.0)


func _held(who: Thrower) -> Transform3D:
	var up := deg_to_rad(who.lift if who.phase == &"go" else -4.0)
	return Transform3D(Basis(Vector3.RIGHT, up), to_local(who.figure.hand(&"r").origin))


## The flight is worked out for the point, which reaches the ground first, but it leaves from the grip. The flight has
## already begun while the arm comes over, so the picture starts from the hand and catches up.
func _flying(who: Thrower, t: float) -> Transform3D:
	var out := super(who, t)
	if t < ARM_S:
		out.origin = to_local(who.figure.hand(&"r").origin)
		return out
	var behind: Vector3 = who.flight.points[0] - ThrowFlight.point_at(who.flight, ARM_S)
	out.origin += behind * exp((ARM_S - t) * 6.0) + out.basis * Vector3(0, 0, LENGTH / 2.0 * smoothstep(ARM_S, 0.7, t))
	return out


func _close_views() -> Vector3:
	return Vector3(13.0, 17.0, 3.2)


func _guide_angle(who: Thrower) -> float:
	return who.lift if who.phase == &"go" else -1.0


## Close enough to the line to draw the arm back, with time to read this and act on it.
func _is_near(who: Thrower) -> bool:
	return START_M - who.way < who.drive.speed * (BEST_HOLD_S / who.rules.pace + 0.75)


func _tell(who: Thrower) -> Dictionary:
	var speed := {"id": "speed", "value": who.power, "good_from": 0.85, "good_to": 1.0, "text": "Speed"}
	var runway := {"id": "runway", "value": clampf(who.way / START_M, 0.0, 1.0), "good_from": (START_M - 5.0) / START_M, "good_to": (START_M - 2.5) / START_M, "text": "Line"}
	match who.phase:
		&"ready":
			return {"title": "Javelin" if who.attempt <= 1 else "Attempt %d" % who.attempt, "hint": "Tap {step_left} {step_right} in turn to run", "meters": [speed, runway]}
		&"build":
			return {"title": "", "hint": "Hold {action} now" if _is_near(who) else "Keep tapping {step_left} {step_right}, quick and even", "meters": [speed, runway]}
		&"go":
			return {"title": "", "hint": "Let go of {action} now!" if _is_time(who, BEST_HOLD_S) else "Keep holding {action}", "meters": [
				{"id": "angle", "value": who.lift / 65.0, "good_from": 30.0 / 65.0, "good_to": 41.0 / 65.0, "text": "Height"}, runway, speed]}
	return {"title": ""}
