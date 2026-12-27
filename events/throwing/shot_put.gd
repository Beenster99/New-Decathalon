class_name ShotPut
extends ThrowEvent
## Tap the two keys in turn to build power, press Space to drive across the circle, and let go as the arm reaches up.
## Letting go early is flat and weak, late is high and weak, and very late steps over the stop board.

const RADIUS := 1.0675
const BEST_AT_S := 0.8            ## after Space goes down
const TOO_LATE_S := 1.12
const BEST_LIFT := 39.0
const LIFT_RATE := 85.0           ## degrees a second round the best moment
const WEAKEST := 7.4              ## metres a second at no power
const STRONGEST := 12.75
const TIRED_AFTER_S := 4.5
const RELEASE_AT := Vector3(0.18, 2.15, -0.95)


func event_id() -> String:
	return "shot_put"


func _prepare() -> void:
	position = ThrowGround.place("SHOT_CIRCLE")
	ground.radius = RADIUS
	ground.build(10, 20, 5, 5)


func _make_implement() -> Node3D:
	var ball := MeshInstance3D.new()
	ball.mesh = SphereMesh.new()
	ball.mesh.radius = 0.06
	ball.mesh.height = 0.12
	var brass := StandardMaterial3D.new()
	brass.albedo_color = Color(0.8, 0.62, 0.28)
	brass.metallic = 0.85
	brass.roughness = 0.35
	ball.material_override = brass
	return ball


func _loose_implement(_who: Thrower, at: Vector3, speed: Vector3) -> Node3D:
	var shape := SphereShape3D.new()
	shape.radius = 0.06
	return _body(7.26, shape, at + Vector3(0, 0.07, 0), Vector3(speed.x * 0.2, 0.6, speed.z * 0.2), _make_implement())


func _tap(who: Thrower, action: StringName, at_s: float) -> void:
	if who.phase == &"ready":
		who.enter(&"build", clock_s - at_s)
	if who.phase == &"build":
		who.drive.step(action, at_s)


func _action_down(who: Thrower, at_s: float) -> void:
	if who.phase == &"build" and who.t > 0.3:
		who.enter(&"go", clock_s - at_s)


func _action_up(who: Thrower, at_s: float) -> void:
	if who.phase != &"go":
		return
	var t := _when(who, at_s)
	_let_go(who, speed_for(who.power, t), lift_for(t), (1.0 - who.drive.evenness) * 14.0 + (t - BEST_AT_S) * -22.0, RELEASE_AT, clock_s - at_s)


static func lift_for(t: float) -> float:
	return clampf(BEST_LIFT + (t - BEST_AT_S) * LIFT_RATE, 4.0, 62.0)


static func speed_for(power: float, t: float) -> float:
	var miss := clampf(absf(t - BEST_AT_S) / 0.35, 0.0, 1.0)
	return lerpf(WEAKEST, STRONGEST, power) * (1.0 - 0.35 * pow(miss, 1.5))


func _play(who: Thrower, delta: float) -> void:
	if who.phase == &"build" and who.kind != "remote":
		who.drive.advance(delta, clock_s)
		# Strength gathers behind the tapping, and fades for someone who waits too long.
		var most := 1.0 - 0.07 * maxf(0.0, who.t - TIRED_AFTER_S)
		who.power += (minf(who.drive.drive, most) - who.power) * (1.0 - exp(-delta / 0.8))
	elif who.phase == &"go" and who.t > TOO_LATE_S and who.kind != "remote":
		_foul(who, "step")


func _auto(who: Thrower, skill: float) -> void:
	if who.phase in [&"ready", &"build"]:
		_auto_taps(who, lerpf(4.5, 8.5, skill))
		if who.phase == &"build" and who.t > 3.2:
			_action_down(who, clock_s)
	elif who.phase == &"go":
		var miss := _rng(who.id, who.attempt, "hand").randfn(0.0, 0.12) * (1.0 - skill)
		if who.t >= BEST_AT_S + miss:
			_action_up(who, clock_s - (who.t - BEST_AT_S - miss))


func _pose(who: Thrower) -> void:
	var figure := who.figure
	match who.phase:
		&"ready", &"build":
			figure.position = Vector3(0, 0, 0.72)
			figure.rotation.y = PI
			ThrowPose.apply(figure, &"shot_ready", who.power * (0.85 + 0.15 * sin(who.t * 9.0)) if who.phase == &"build" else 0.0, 0.0)
		&"go":
			var share := clampf(who.t / BEST_AT_S, 0.0, 1.0)
			var glide := smoothstep(0.0, 0.62, share)
			figure.position = Vector3(0, 0, lerpf(0.72, -0.5, glide))
			figure.rotation.y = PI + PI * 0.4 * glide + PI * 0.6 * smoothstep(0.55, 1.0, share)
			if share < 0.6:
				ThrowPose.apply(figure, &"shot_glide", share / 0.6, 0.0)
			else:
				ThrowPose.apply(figure, &"shot_put", (share - 0.6) / 0.4 * 0.5, 0.0)
			if who.t > BEST_AT_S:                                    # teetering over the board
				figure.position.z = -0.5 - (who.t - BEST_AT_S) * 0.9
		&"flight":
			figure.rotation.y = TAU + 0.5 * smoothstep(0.0, 0.5, who.t)
			figure.position = Vector3(0, 0, -0.5)
			ThrowPose.apply(figure, &"shot_put", 0.5 + 0.5 * smoothstep(0.0, 0.7, who.t), 0.0)
		&"down":
			ThrowPose.apply(figure, &"slump" if who.last.get("status") == FOUL else &"cheer", clampf(who.t / 1.2, 0.0, 1.0), 0.0)
		_:
			ThrowPose.apply(figure, &"stand", 0.0, 0.0)


func _start_view(who: Thrower) -> Dictionary:
	var in_close := smoothstep(0.0, 0.8, who.t) if who.phase == &"go" else (1.0 if who.phase == &"flight" else 0.0)
	return {"position": Vector3(2.7, 1.75, 4.4).lerp(Vector3(2.3, 1.45, 3.6), in_close), "look_at": Vector3(-0.35, 0.8, -1.2), "fov": 46.0}


func _tell(who: Thrower) -> Dictionary:
	var power := {"id": "power", "value": who.power, "good_from": 0.85, "good_to": 1.0, "text": "Power"}
	match who.phase:
		&"ready":
			return {"title": "Shot put" if who.attempt <= 1 else "Attempt %d" % who.attempt,
				"hint": "Tap Left and Right in turn to build power", "meters": [power]}
		&"build":
			return {"title": "", "hint": "Hold Space to drive.  Let go as your arm reaches up", "meters": [power]}
		&"go":
			return {"title": "", "hint": "Let go!" if who.t > BEST_AT_S - 0.12 else "", "meters": [
				{"id": "release", "value": clampf(who.t / TOO_LATE_S, 0.0, 1.0), "good_from": (BEST_AT_S - 0.07) / TOO_LATE_S,
				"good_to": (BEST_AT_S + 0.07) / TOO_LATE_S, "text": "Release"}, power]}
	return {"title": ""}
