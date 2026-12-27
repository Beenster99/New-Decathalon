class_name Discus
extends ThrowEvent
## Tap the two keys in turn as each foot comes down: five steps, quicker and quicker. Then hold Space to lift the arm and
## let go as the athlete faces the field. The moment decides the direction, and how long Space was held the height.

const STEPS := [0.52, 0.98, 1.38, 1.72, 2.02]      ## seconds after the first tap
const BEST_AT_S := 2.62
const TOO_LATE_S := 2.95
const STEP_REACH_S := 0.17                         ## a tap this far out earns nothing
const TURN_RATE := 150.0                           ## degrees of direction for a second's error
## The stadium's cage: half as wide as this at the sides, narrowing to a gate this wide and this far ahead.
const CAGE_SIDE := 4.9
const CAGE_NARROWS := 3.0
const GATE_SIDE := 3.3
const GATE_AHEAD := 6.8
const FLATTEST := 12.0
const LIFT_RATE := 75.0
const BEST_HOLD_S := 0.32
const WEAKEST := 14.5
const STRONGEST := 23.4
const RELEASE_AT := Vector3(0.75, 1.75, -0.8)


func event_id() -> String:
	return "discus"


func _prepare() -> void:
	position = ThrowGround.place("DISCUS_CIRCLE")
	ground.radius = 1.25
	ground.build(20, 60, 10, 20)


func _usual_lift() -> float:
	return FLATTEST + LIFT_RATE * BEST_HOLD_S


func _waiting_corner() -> Vector3:
	return Vector3(-7.5, 0, 0.0)


func _make_implement() -> Node3D:
	var out := Node3D.new()
	for part: Array in [[0.11, 0.022, Color(0.16, 0.2, 0.28), 0.1], [0.075, 0.04, Color(0.95, 0.62, 0.2), 0.0]]:
		var plate := MeshInstance3D.new()
		plate.mesh = CylinderMesh.new()
		plate.mesh.top_radius = part[0] * 0.92
		plate.mesh.bottom_radius = part[0] * 0.92
		plate.mesh.height = part[1]
		var paint := StandardMaterial3D.new()
		paint.albedo_color = part[2]
		paint.metallic = part[3]
		paint.roughness = 0.4
		plate.material_override = paint
		out.add_child(plate)
	var rim := MeshInstance3D.new()
	rim.mesh = TorusMesh.new()
	rim.mesh.inner_radius = 0.096
	rim.mesh.outer_radius = 0.112
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.8, 0.82, 0.85)
	steel.metallic = 0.9
	steel.roughness = 0.3
	rim.material_override = steel
	out.add_child(rim)
	return out


func _loose_implement(_who: Thrower, at: Vector3, speed: Vector3) -> Node3D:
	var shape := CylinderShape3D.new()
	shape.radius = 0.11
	shape.height = 0.04
	return _body(2.0, shape, at + Vector3(0, 0.08, 0), Vector3(speed.x * 0.3, 1.4, speed.z * 0.3), _make_implement())


func _tap(who: Thrower, action: StringName, at_s: float) -> void:
	if who.phase == &"ready":
		who.enter(&"build", clock_s - at_s)
		who.auto.hits = {}
		who.auto.first = action
		return
	var t := _when(who, at_s)
	var nearest := 0
	for i in STEPS.size():
		if absf(STEPS[i] - t) < absf(STEPS[nearest] - t):
			nearest = i
	if t > STEPS[-1] + STEP_REACH_S:
		return
	if who.auto.hits.has(nearest):
		who.score = maxf(who.score - 0.15, 0.0)            # extra taps break the turn
		return
	var worth := 1.0 - pow(clampf(absf(STEPS[nearest] - t) / STEP_REACH_S, 0.0, 1.0), 1.4)
	if (action == who.auto.first) == (nearest % 2 == 0):    # the same foot twice
		worth *= 0.5
	who.auto.hits[nearest] = true
	who.auto.said = "Good step" if worth > 0.7 else ("Too early" if t < STEPS[nearest] else "Too late")
	who.score += worth


## way holds when Space went down.
func _action_down(who: Thrower, at_s: float) -> void:
	if who.phase == &"build" and who.way == 0.0 and _when(who, at_s) > 0.3:
		who.way = _when(who, at_s)


func _action_up(who: Thrower, at_s: float) -> void:
	if who.phase != &"build" or who.way == 0.0:
		return
	var t := _when(who, at_s)
	var side := (t - BEST_AT_S) * -TURN_RATE
	if meets_net(clampf(side, -80.0, 80.0)):
		who.why = "cage"
	_let_go(who, speed_for(who.score / STEPS.size(), t), lift_for(t - who.way), clampf(side, -80.0, 80.0), RELEASE_AT, clock_s - at_s)


static func lift_for(held_s: float) -> float:
	return clampf(FLATTEST + LIFT_RATE * held_s, FLATTEST, 68.0)


static func speed_for(share: float, t: float) -> float:
	return lerpf(WEAKEST, STRONGEST, clampf(share, 0.0, 1.0)) * (1.0 - 0.25 * clampf(absf(t - BEST_AT_S) / 0.3, 0.0, 1.0))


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


func _play(who: Thrower, _delta: float) -> void:
	if who.phase != &"build" or who.kind == "remote":
		return
	who.power = who.score / STEPS.size()
	who.lift = lift_for(who.t - who.way) if who.way > 0.0 else 0.0
	if who.t > TOO_LATE_S:
		_foul(who, "step")


func _auto(who: Thrower, skill: float) -> void:
	if not who.auto.has("list"):
		var rng := _rng(who.id, who.attempt, "hand")
		var loose := 1.0 - skill
		var list := [[1.2, &"tap"]]
		for step: float in STEPS:
			list.append([step + rng.randfn(0.0, 0.14) * loose, &"tap"])
		var off := clampf(rng.randfn(0.0, 0.11), -0.2, 0.2) * loose
		list.append([BEST_AT_S + off - BEST_HOLD_S + clampf(rng.randfn(0.0, 0.12), -0.25, 0.25) * loose, &"down"])
		list.append([BEST_AT_S + off, &"up"])
		who.auto.list = list
		who.auto.n = 0
	while who.auto.n < who.auto.list.size() and who.phase in [&"ready", &"build"] and who.t >= who.auto.list[who.auto.n][0]:
		if (who.auto.n == 0) != (who.phase == &"ready"):
			return
		var next: Array = who.auto.list[who.auto.n]
		var at: float = clock_s - (who.t - next[0])
		who.auto.n += 1
		match next[1]:
			&"tap": _tap(who, &"step_left" if who.auto.n % 2 else &"step_right", at)
			&"down": _action_down(who, at)
			&"up": _action_up(who, at)


## Turns made by this time: slow at first and quickest at the release.
static func turns(t: float) -> float:
	return 1.5 * pow(clampf(t / BEST_AT_S, 0.0, 1.2), 1.7)


func _pose(who: Thrower) -> void:
	var figure := who.figure
	match who.phase:
		&"ready":
			figure.position = Vector3(0, 0, 0.7)
			figure.rotation.y = PI
			ThrowPose.apply(figure, &"discus_ready", fmod(who.t / 1.8, 1.0), 0.0)
		&"build":
			var made := turns(who.t)
			figure.rotation.y = PI + made * TAU
			figure.position = Vector3(0.12 * sin(made * TAU), 0, lerpf(0.7, -0.5, smoothstep(0.3, 1.25, made)))
			if made < 1.15:
				ThrowPose.apply(figure, &"discus_spin", made, 0.0)
			else:
				ThrowPose.apply(figure, &"discus_throw", (made - 1.15) / 0.35 * 0.5, 0.0)
		&"flight":
			figure.rotation.y = PI + 1.5 * TAU + deg_to_rad(-float(who.throw[2])) + 2.2 * (1.0 - exp(-who.t * 3.0))
			figure.position = Vector3(0, 0, -0.5)
			ThrowPose.apply(figure, &"discus_throw", 0.5 + 0.5 * smoothstep(0.0, 0.9, who.t), 0.0)
		&"down":
			ThrowPose.apply(figure, &"slump" if who.last.get("status") == FOUL else &"cheer", clampf(who.t / 1.2, 0.0, 1.0), 0.0)
		_:
			ThrowPose.apply(figure, &"stand", 0.0, 0.0)


func _held(who: Thrower) -> Transform3D:
	var tilt := deg_to_rad(maxf(who.lift, 0.0) * 0.6)
	return Transform3D(Basis(Vector3.UP, who.figure.rotation.y) * Basis(Vector3.BACK, tilt), to_local(ThrowPose.hand(who.figure, &"r").origin))


func _flying(who: Thrower, t: float) -> Transform3D:
	var out := super(who, t)
	out.basis = out.basis * Basis(Vector3.BACK, 0.18) * Basis(Vector3.UP, t * 40.0)
	return out


func _start_view(_who: Thrower) -> Dictionary:
	return {"position": Vector3(0.95, 2.1, 4.55), "look_at": Vector3(-0.1, 0.75, -1.5), "fov": 58.0}


func _tell(who: Thrower) -> Dictionary:
	var power := {"id": "power", "value": who.power, "good_from": 0.8, "good_to": 1.0, "text": "Spin"}
	match who.phase:
		&"ready":
			return {"title": "Discus" if who.attempt <= 1 else "Attempt %d" % who.attempt,
				"hint": "Tap Left and Right in turn, once for each step of the turn", "meters": [power]}
		&"build":
			var next := 0
			while next < STEPS.size() and who.t > STEPS[next] + 0.09:
				next += 1
			if next < STEPS.size():
				var from: float = STEPS[next - 1] if next > 0 else 0.0
				var full: float = (STEPS[next] - from) * 1.25
				return {"title": "", "hint": who.auto.get("said", "Step with the beat"), "meters": [
					{"id": "beat", "value": clampf((who.t - from) / full, 0.0, 1.0), "good_from": 0.8 - 0.07 / full, "good_to": minf(0.8 + 0.07 / full, 1.0), "text": "Step"}, power]}
			var start: float = STEPS[-1]
			var span := TOO_LATE_S - start
			return {"title": "", "hint": "Let go as you face the field" if who.way > 0.0 else "Hold Space to lift", "meters": [
				{"id": "release", "value": clampf((who.t - start) / span, 0.0, 1.0), "good_from": (BEST_AT_S - 0.07 - start) / span,
				"good_to": (BEST_AT_S + 0.07 - start) / span, "text": "Release"},
				{"id": "angle", "value": who.lift / 68.0, "good_from": 30.0 / 68.0, "good_to": 42.0 / 68.0, "text": "Height"}, power]}
	return {"title": ""}
