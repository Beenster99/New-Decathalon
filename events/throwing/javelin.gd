class_name Javelin
extends ThrowEvent
## Run up with the two keys, hold Space to draw the arm back while the point rises, and let go before the line.
## Speed gives most of the distance. The throw is measured from the line, so letting go far behind it costs metres.

const START_M := 30.0             ## of run-up
const TOP_SPEED := 8.4
const FLATTEST := 14.0
const LIFT_RATE := 60.0           ## degrees a second while Space is held
const BEST_LIFT := 35.0
const WEAKEST := 14.0             ## metres a second from a standing throw
const STRONGEST := 28.4
const HAND := Vector3(0.3, 2.0, -0.45)
const LENGTH := 2.6
const ARM_S := 0.11               ## the arm still has this far to come when Space goes up


func event_id() -> String:
	return "javelin"


func _prepare() -> void:
	position = ThrowGround.place("JAVELIN_LINE")
	ground.apex = Vector3(0, 0, 8)
	ground.radius = 8.0
	ground.half_angle = 14.48
	_trail_after_s = 0.3
	ground.build(40, 80, 10, 20)


func _usual_lift() -> float:
	return BEST_LIFT


func _waiting_corner() -> Vector3:
	return Vector3(-4.6, 0, 1.0)


## The point is at -Z and the grip at the middle.
func _make_implement() -> Node3D:
	var out := Node3D.new()
	for part: Array in [[LENGTH - 0.3, 0.013, 0.013, 0.15, Color(0.96, 0.94, 0.88)], [0.3, 0.013, 0.002, -LENGTH / 2.0 + 0.15, Color(0.75, 0.78, 0.82)],
			[0.17, 0.018, 0.018, 0.0, Color(0.95, 0.4, 0.16)], [0.12, 0.0145, 0.0145, 0.85, Color(0.95, 0.4, 0.16)]]:
		var rod := MeshInstance3D.new()
		rod.mesh = CylinderMesh.new()
		rod.mesh.height = part[0]
		rod.mesh.bottom_radius = part[1]
		rod.mesh.top_radius = part[2]
		rod.mesh.radial_segments = 10
		rod.rotation.x = -PI / 2.0
		rod.position.z = part[3]
		var paint := StandardMaterial3D.new()
		paint.albedo_color = part[4]
		paint.roughness = 0.45
		rod.material_override = paint
		out.add_child(rod)
	return out


## It stays in the turf and shivers.
func _loose_implement(who: Thrower, at: Vector3, _speed: Vector3) -> Node3D:
	var out := _make_implement()
	var turn := Basis(Vector3.UP, -deg_to_rad(float(who.throw[2])))
	var steep := minf(ThrowFlight.tilt_at(who.flight, who.flight.time), -0.35)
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
	if who.phase == &"build" and who.way > 1.0:
		who.enter(&"go", clock_s - at_s)


func _action_up(who: Thrower, at_s: float) -> void:
	if who.phase != &"go":
		return
	var late := clock_s - at_s
	var left := START_M - who.way + who.drive.speed * late
	if left <= 0.0:
		_foul(who, "line")
		return
	var side := (1.0 - who.drive.evenness) * 12.0 * (1.0 if who.attempt % 2 else -1.0)
	_let_go(who, speed_for(who.drive.speed), lift_for(_when(who, at_s)), side, HAND + Vector3(0, 0, left), late)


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
		who.drive.advance(delta, clock_s)
		who.way = who.drive.distance
	who.power = who.drive.speed / TOP_SPEED
	who.lift = lift_for(who.t) if who.phase == &"go" else 0.0
	if who.kind != "remote" and who.way >= START_M:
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


func _start_view(who: Thrower) -> Dictionary:
	var z := START_M - who.way
	if not who.throw.is_empty():
		z = who.throw[5] - HAND.z
	return {"position": Vector3(3.3, 1.9, z + 4.6), "look_at": Vector3(-0.3, 0.7, z - 2.6), "fov": 48.0}


func _tell(who: Thrower) -> Dictionary:
	var speed := {"id": "speed", "value": who.power, "good_from": 0.85, "good_to": 1.0, "text": "Speed"}
	var runway := {"id": "runway", "value": clampf(who.way / START_M, 0.0, 1.0), "good_from": (START_M - 5.0) / START_M, "good_to": (START_M - 2.5) / START_M, "text": "Line"}
	match who.phase:
		&"ready":
			return {"title": "Javelin" if who.attempt <= 1 else "Attempt %d" % who.attempt, "hint": "Tap Left and Right in turn to run", "meters": [speed, runway]}
		&"build":
			return {"title": "", "hint": "Hold Space near the line.  Let go before you cross it", "meters": [speed, runway]}
		&"go":
			return {"title": "", "hint": "Let go!" if who.lift > BEST_LIFT - 7.0 else "", "meters": [
				{"id": "angle", "value": who.lift / 65.0, "good_from": 30.0 / 65.0, "good_to": 41.0 / 65.0, "text": "Height"}, runway, speed]}
	return {"title": ""}
