class_name RaceEvent
extends SportEvent
## What the four races share: heats, the start, rivals, players elsewhere, the finish, the camera and the screen.
## Each race sets its numbers in _init and adds its own twist in the functions marked "for a race to change".

const FASTEST_REACTION_S := 0.1
const KINDNESS := 0.75          ## so that ordinary fingers still make a race of it
const HELD_S := 0.7             ## a false start costs this long at the gun, not the whole race
const SETTLING_S := 1.0         ## taps earlier than this before the gun are ignored
const SMOOTHING := 8.0
const TRUST_S := 0.35           ## how far ahead a remote runner is drawn from their last news

var length_m := 100.0
var top_speed := RunDrive.TOP_SPEED
var best_rate := RunDrive.BEST_RATE
var time_limit_s := 30.0        ## on the race clock: anyone still running then did not finish
var clock_rate := 1.0           ## race seconds for each second of play
var chute := true               ## start on the straight, however far back that is
var has_set := true            ## the 1500 m goes from the marks straight to the gun
var uses_energy := false
var steady_speed := 0.0         ## the speed that just empties the store over this distance
var drain_power := 3.0
var tired_speed := 0.6          ## the share of top speed left with nothing in the store
var auto_rate := 7.5            ## autoplay's steps a second
var how_to := "Tap Left and Right in turn. An even rhythm is a fast one"

var _runners := {}              # entrant id -> RaceRunner
var _running_order: Array[RaceRunner] = []
var _set_at := -1.6
var _said := {}
var _leader := 0
var _leader_since := 0.0
var _seed := 0
var _auto_next := 0.18
var _auto_steps := 0
var _blocks: Array[Node3D] = []
var _ring: MeshInstance3D


func setup(for_entrants: Array, options := {}) -> void:
	super(for_entrants, options)
	_seed = int(options.get("seed", 1))
	var difficulty := str(options.get("difficulty", "normal"))
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d/%s/set" % [_seed, event_id()])
	_set_at = -rng.randf_range(1.3, 2.1)
	for entrant: Dictionary in entrants:
		_add_runner(entrant, difficulty)
	_build()
	for runner in _running_order:
		_draw(runner, 0.0)



## Seconds on the race clock, which marks are measured by.
func race_clock() -> float:
	return clock_s * clock_rate


func press(entrant_id: int, action: StringName, at_s: float) -> void:
	var runner: RaceRunner = _runners.get(entrant_id)
	if runner == null or runner.done or runner.kind != "local":
		return
	if action == &"action":
		if at_s > 0.0:
			_action(runner, at_s)
		return
	if action not in [&"step_left", &"step_right"]:
		return
	if at_s < FASTEST_REACTION_S:
		if at_s > -SETTLING_S and runner.held_until == 0.0:
			runner.held_until = HELD_S
			moment.emit(&"false_start", {"id": entrant_id})
		return
	if at_s < runner.held_until or at_s < runner.dip_at + RaceRunner.LEAN_OUT_S and at_s > runner.dip_at:
		return
	runner.drive.step(action, at_s)


func advance(delta: float) -> void:
	super(delta)
	_say_once(&"marks", -INF)
	if has_set:
		_say_once(&"set", _set_at)
	_say_once(&"gun", 0.0)
	for runner in _running_order:
		var before := runner.distance
		var lean_before := runner.lean(clock_s - delta)
		match runner.kind:
			"rival":
				runner.distance = runner.pace.distance_at(race_clock())
				runner.speed = runner.pace.speed_at(race_clock()) * clock_rate
			"remote":
				_follow(runner, delta)
			_:
				_run(runner, delta)
		_after_move(runner, before, delta)
		if not runner.done:
			_check_finish(runner, before + lean_before, delta)
	_move_out(delta)
	if race_clock() > time_limit_s:
		for runner in _running_order:
			# A player elsewhere may have finished and be on the way back from a lost connection. Net decides about them.
			if not runner.done and runner.kind != "remote":
				_finish(runner, 0.0, DID_NOT_FINISH)
	_watch_leader()
	if clock_s > 6.0:   # carried away before anyone comes round again
		for blocks in _blocks:
			blocks.queue_free()
		_blocks.clear()
	for runner in _running_order:
		_draw(runner, delta)


# --- For a race to change ---

## Things on the track.
func _build() -> void:
	pass


## The action key during the race. Here: the dip.
func _action(runner: RaceRunner, at_s: float) -> void:
	if runner.dip_at == INF and runner.speed > 3.0:
		runner.dip_at = at_s


## Called for every runner after each step, wherever they are run.
func _after_move(_runner: RaceRunner, _before: float, _delta: float) -> void:
	pass


## Top speed and tiredness for the local player this step.
func _speed_limit(runner: RaceRunner) -> float:
	return top_speed * (lerpf(tired_speed, 1.0, smoothstep(0.0, 0.22, runner.energy)) if uses_energy else 1.0)


func _drain_share(_runner: RaceRunner) -> float:
	return 1.0


## Races without lanes sort out who runs where.
func _move_out(_delta: float) -> void:
	pass


func _more_state(_runner: RaceRunner, _state: Dictionary) -> void:
	pass


func _more_hud(_runner: RaceRunner, _told: Dictionary) -> void:
	pass


func _place_of(runner: RaceRunner) -> Transform3D:
	return _in_lane(runner.lane, runner.distance)


## The move, the progress and the height off the ground to draw.
func _pose_of(runner: RaceRunner) -> Array:
	if clock_s < 0.0 or runner.distance < 0.02 and not runner.done:
		return [&"set" if clock_s > _set_at else _known(&"marks", &"set"), 0.0]
	var t := clock_s - runner.dip_at
	if t > 0.0 and t < RaceRunner.LEAN_OUT_S and _known(&"dip", &"") != &"":
		return [&"dip", t / RaceRunner.LEAN_OUT_S]
	if runner.speed > 0.25:
		return [&"run", runner.distance]
	return _at_rest(runner)


## Once they have pulled up after the finish.
func _at_rest(runner: RaceRunner) -> Array:
	if not runner.done:
		return [&"stand", 0.0]
	if runner.stopped_at == INF:
		runner.stopped_at = clock_s
	var won := runner.status == OK and not _running_order.any(func(r: RaceRunner) -> bool:
		return r != runner and r.status == OK and r.mark < runner.mark)
	var move := _known(&"celebrate" if won else &"spent", &"stand") if won or uses_energy else &"stand"
	return [move, clock_s - runner.stopped_at]


func _in_lane(lane: int, distance: float) -> Transform3D:
	var to_finish := length_m - distance
	if chute and to_finish > 0.0:
		return Transform3D(Basis.IDENTITY, Vector3(TrackPlan.lane_x(lane), 0, TrackPlan.FINISH_Z + to_finish))
	return TrackPlan.on_lane(lane, to_finish)


# --- Running ---

func _run(runner: RaceRunner, delta: float) -> void:
	var drive := runner.drive
	drive.top_speed = _speed_limit(runner)
	# A dip breaks the stride: worth it on the line, costly anywhere else.
	if clock_s > runner.dip_at + RaceRunner.LEAN_IN_S and clock_s < runner.dip_at + RaceRunner.LEAN_OUT_S + 0.2 and not runner.done:
		drive.drive = move_toward(drive.drive, 0.35, delta * 2.0)
	if runner.dip_at < clock_s - 1.2 and not runner.done:
		runner.dip_at = INF
	drive.advance(delta, clock_s if not runner.done else INF)
	if runner.done and drive.speed < RivalPace.PULL_UP_FROM:
		drive.speed = move_toward(drive.speed, 0.0, RivalPace.PULL_UP * delta)
	runner.speed = drive.speed * clock_rate
	runner.distance += runner.speed * delta / _extra_way(runner)
	if uses_energy and not runner.done:
		# Set so that steady_speed kept up for the whole distance uses exactly all of it.
		var use := pow(drive.speed / steady_speed, drain_power) * steady_speed / length_m
		runner.energy = maxf(0.0, runner.energy - use * delta * clock_rate * _drain_share(runner))


func _extra_way(_runner: RaceRunner) -> float:
	return 1.0


## Draw a player on another computer where they should be by now, without jumps and never backwards.
func _follow(runner: RaceRunner, delta: float) -> void:
	if runner.told.is_empty():
		return
	var speed: float = runner.told.v
	var news_age := clampf(clock_s - runner.told_at, 0.0, TRUST_S)
	var target: float = runner.told.d + speed * news_age
	if clock_s - runner.told_at > TRUST_S:
		speed = 0.0 if target <= runner.distance else runner.speed
	if absf(target - runner.distance) > 12.0:
		runner.distance = target   # back after losing the connection
	else:
		var to := runner.distance + speed * delta
		runner.distance = maxf(runner.distance, lerpf(to, maxf(target, to - 0.2), 1.0 - exp(-SMOOTHING * delta)))
	runner.speed = lerpf(runner.speed, speed, 1.0 - exp(-SMOOTHING * delta))


func _check_finish(runner: RaceRunner, before: float, delta: float) -> void:
	match runner.kind:
		"rival":
			if race_clock() >= runner.pace.mark:
				_finish(runner, runner.pace.mark, OK)
		"remote":
			if runner.told.has("m"):
				_finish(runner, runner.told.m, str(runner.told.get("s", OK)))
		_:
			var now := runner.distance + runner.lean(clock_s)
			if now >= length_m:
				# The line falls between two steps of the clock, so work out exactly when it was crossed.
				var part := clampf((length_m - before) / maxf(now - before, 0.0001), 0.0, 1.0)
				_finish(runner, race_clock() - delta * clock_rate * (1.0 - part), OK)


func _finish(runner: RaceRunner, mark: float, status: String) -> void:
	runner.done = true
	runner.mark = mark
	runner.status = status
	attempt_ended.emit(runner.id, {"mark": Scoring.rounded(event_id(), mark), "status": status, "attempt": 1})
	if status == OK:
		moment.emit(&"finish", {"id": runner.id, "mark": Scoring.rounded(event_id(), mark)})
	record(runner.id, mark, status)


# --- Other computers ---

## d metres, v metres a second on screen, and once finished m the mark and s the status.
func entrant_state(entrant_id: int) -> Dictionary:
	var runner: RaceRunner = _runners.get(entrant_id)
	if runner == null:
		return {}
	var out := {"d": snappedf(runner.distance, 0.01), "v": snappedf(runner.speed, 0.01)}
	if runner.dip_at < clock_s:
		out.dip = snappedf(runner.dip_at, 0.001)
	if runner.done:
		out.m = runner.mark
		out.s = runner.status
	_more_state(runner, out)
	return out


func apply_entrant_state(entrant_id: int, state: Dictionary, at_s: float) -> void:
	var runner: RaceRunner = _runners.get(entrant_id)
	if runner == null or runner.kind != "remote" or not state.has("d") or not state.has("v"):
		return
	if not runner.told.is_empty() and at_s < runner.told_at:
		return   # an old packet that took the long way
	runner.told = state
	runner.told_at = at_s
	runner.dip_at = float(state.get("dip", INF))


# --- What people see ---

## Beyond the usual keys: place and field (3 of 8), and standing, best first: [{id, name, lane, gap}] in metres behind.
func hud(entrant_id: int) -> Dictionary:
	var runner: RaceRunner = _runners.get(entrant_id)
	if runner == null:
		return {}
	if clock_s < _set_at or clock_s < 0.0 and not has_set and runner.held_until == 0.0:
		return {"title": "On your marks", "hint": how_to}
	if clock_s < 0.0:
		return {"title": "Set" if has_set else "Wait", "hint": "Too soon. You will be held back at the start" if runner.held_until > 0.0 else ""}
	var time := Scoring.mark_text(event_id(), runner.mark) if runner.done and runner.status == OK else _clock_text()
	var out := {"title": time, "meters": [{"id": "speed", "text": "Speed", "value": clampf(runner.speed / clock_rate / top_speed, 0.0, 1.0)}]}
	if uses_energy:
		var ideal := 1.0 - clampf(runner.distance / length_m, 0.0, 1.0)
		out.meters.append({"id": "energy", "text": "Energy", "value": runner.energy,
			"good_from": maxf(ideal - 0.07, 0.0), "good_to": minf(ideal + 0.07, 1.0)})
	if runner.held_until > clock_s:
		out.hint = "False start. Wait"
	var ranked := standing()
	out.standing = ranked
	out.field = ranked.size()
	for i in ranked.size():
		if ranked[i].id == entrant_id:
			out.place = i + 1
	_more_hud(runner, out)
	return out


## Everyone in this heat, first to last.
func standing() -> Array:
	var sorted := _running_order.duplicate()
	sorted.sort_custom(func(a: RaceRunner, b: RaceRunner) -> bool:
		if a.status == OK and b.status == OK:
			return a.mark < b.mark
		if (a.status == OK) != (b.status == OK):
			return a.status == OK
		return a.distance > b.distance)
	var out := []
	for runner: RaceRunner in sorted:
		out.append({"id": runner.id, "name": runner.name, "lane": runner.lane,
			"gap": snappedf(maxf(sorted[0].distance - runner.distance, 0.0), 0.1)})
	return out


## Follows the player: across the line-up before the gun, from behind during the race, and round to their face after it.
func camera() -> Dictionary:
	var runner := _watched()
	if runner == null:
		return super()
	var intro := smoothstep(-4.0, -0.5, clock_s)
	var turn := lerpf(2.5, 0.22, intro)
	var back := lerpf(9.0, 6.6, intro)
	var up := lerpf(1.5, 2.7, intro)
	var ahead := lerpf(0.0, 6.0, intro)
	if runner.done:
		var after := smoothstep(0.2, 3.0, clock_s - runner.mark / clock_rate) if runner.status == OK else 0.0
		turn = lerpf(turn, 2.75, after)
		back = lerpf(back, 5.2, after)
		up = lerpf(up, 1.7, after)
		ahead = lerpf(ahead, 0.0, after)
	var place := _place_of(runner)
	var from := place * Vector3(sin(turn) * back, up, cos(turn) * back)
	return {"position": from, "look_at": place * Vector3(0, lerpf(1.0, 0.5, ahead / 6.0), -ahead), "fov": 52.0}


## Taps at about auto_rate, and dips on the line.
func autoplay(entrant_id: int, skill := 0.7) -> void:
	while clock_s >= _auto_next:
		press(entrant_id, &"step_left" if _auto_steps % 2 == 0 else &"step_right", _auto_next)
		_auto_steps += 1
		_auto_next += 1.0 / (auto_rate * (1.0 + (skill - 0.7) * 0.4))
	var runner: RaceRunner = _runners[entrant_id]
	if not runner.done and runner.dip_at == INF and length_m - runner.distance < runner.speed * 0.13:
		press(entrant_id, &"action", clock_s)


# --- Small things ---

func _add_runner(entrant: Dictionary, difficulty: String) -> void:
	var runner := RaceRunner.new()
	runner.id = entrant.id
	runner.name = str(entrant.get("name", ""))
	runner.kind = str(entrant.get("kind", "local"))
	runner.lane = int(entrant.lane)
	runner.drive.set_best_rate(best_rate)
	runner.drive.kindness = KINDNESS
	runner.figure = load("res://athletes/athlete.tscn").instantiate()
	add_child(runner.figure)
	var look := entrant.duplicate()
	if runner.kind == "rival":
		look = entrant.rival.duplicate()
		var span: Array = Rivals.RANGE[event_id()]
		runner.pace = RivalPace.new(event_id(), length_m, Rivals.mark(look, event_id(), _seed, difficulty),
			hash("%d/%d/%s/pace" % [_seed, runner.id, event_id()]), (span[0] + span[1]) / 2.0, clock_rate)
	for key: String in ["skin", "kit", "trim"]:
		if look.get(key) is String:
			look[key] = Color(look[key])
	runner.figure.set_look(look)
	if runner.kind == "local":
		_ring = MeshInstance3D.new()
		var mesh := TorusMesh.new()
		mesh.inner_radius = 0.42
		mesh.outer_radius = 0.5
		_ring.mesh = mesh
		_ring.scale.y = 0.12
		var paint := StandardMaterial3D.new()
		paint.albedo_color = Color(1.0, 0.85, 0.25)
		paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_ring.material_override = paint
		_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_ring)
	_runners[runner.id] = runner
	_running_order.append(runner)


func _draw(runner: RaceRunner, _delta: float) -> void:
	var pose := _pose_of(runner)
	var place := _place_of(runner)
	place.origin.y += pose[2] if pose.size() > 2 else 0.0
	runner.figure.transform = place
	runner.figure.pose(pose[0], pose[1], runner.speed)
	if runner.kind == "local" and _ring != null:
		_ring.position = Vector3(place.origin.x, 0.02, place.origin.z)


## A move the athlete can do, or the other one until it can.
func _known(move: StringName, otherwise: StringName) -> StringName:
	var figure: Athlete = _running_order[0].figure
	return move if figure.has_method(&"has_move") and figure.call(&"has_move", move) else otherwise


func _watched() -> RaceRunner:
	var leader: RaceRunner = null
	for runner in _running_order:
		if runner.kind == "local":
			return runner
		if leader == null or runner.distance > leader.distance:
			leader = runner
	return leader


func _say_once(what: StringName, from_s: float) -> void:
	if clock_s >= from_s and not _said.has(what):
		_said[what] = true
		moment.emit(what, {})


## Only a lead that has lasted a second is worth talking about.
func _watch_leader() -> void:
	if clock_s < 1.5 or _running_order.any(func(r: RaceRunner) -> bool: return r.status == OK):
		return
	var first := _running_order[0]
	for runner in _running_order:
		if runner.distance > first.distance:
			first = runner
	if first.id == _leader:
		_leader_since = clock_s
	elif clock_s - _leader_since > 1.0:
		_leader = first.id
		_leader_since = clock_s
		moment.emit(&"lead_change", {"id": first.id})


func _clock_text() -> String:
	var t := minf(race_clock(), time_limit_s)
	return "%.1f" % t if t < 60.0 else "%d:%04.1f" % [int(t / 60.0), fmod(t, 60.0)]


## Starting blocks in every lane that is used.
func _build_blocks() -> void:
	var metal := _paint(Color(0.55, 0.57, 0.6))
	var pads := _paint(Color(0.86, 0.28, 0.12))
	for runner in _running_order:
		var blocks := Node3D.new()
		blocks.transform = _place_of(runner) * Transform3D(Basis(), Vector3(0, 0, 0.55))
		add_child(blocks)
		_blocks.append(blocks)
		_box(blocks, Vector3(0.07, 0.04, 0.95), Vector3(0, 0.02, 0.1), metal)
		for side: float in [-1.0, 1.0]:
			var pad := _box(blocks, Vector3(0.13, 0.2, 0.05), Vector3(side * 0.12, 0.1, 0.05 + 0.18 * side), pads)
			pad.rotation.x = -0.75


static func _box(parent: Node3D, size: Vector3, at: Vector3, material: Material) -> MeshInstance3D:
	var out := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	out.mesh = mesh
	out.material_override = material
	out.position = at
	parent.add_child(out)
	return out


static func _paint(colour: Color) -> StandardMaterial3D:
	var out := StandardMaterial3D.new()
	out.albedo_color = colour
	out.roughness = 0.6
	return out
