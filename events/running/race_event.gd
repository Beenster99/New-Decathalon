class_name RaceEvent
extends SportEvent
## What the four races share: heats, the start, rivals, players elsewhere, the finish, the view and the screen.
## Each race sets its numbers in _init and adds its own twist in the functions marked "for a race to change".

const FASTEST_REACTION_S := 0.1
const KINDNESS := 0.68          ## so that ordinary fingers still make a race of it
const PACK := 0.95              ## the pack goes at the pace of a rival of this skill, as a usual player does
const FAIR_BY := 0.07           ## energy this far from an even use of it is still in the marked range
const USUAL_WIDTH := 17.5       ## metres across the picture
const START_WIDTH := 14.0
const HELD_S := 0.7             ## a false start costs this long at the gun, not the whole race
const SETTLING_S := 1.0         ## taps earlier than this before the gun are ignored
const SMOOTHING := 8.0
const TRUST_S := 0.35           ## how far ahead a remote runner is drawn from their last news

var length_m := 100.0
var top_speed := RunDrive.TOP_SPEED
var best_rate := 8.0            ## steps a second for full speed: brisk, but in reach of ordinary fingers on LB and RB
var time_limit_s := 30.0        ## on the race clock: anyone still running then did not finish
var clock_rate := 1.0           ## race seconds for each second of play
var chute := true               ## start on the straight, however far back that is
var has_set := true            ## the 1500 m goes from the marks straight to the gun
var uses_energy := false
var steady_speed := 0.0         ## the speed that just empties the store over this distance
var drain_power := 3.0
var rhythm_drain := 0.0         ## how much more energy uneven steps take
var tired_speed := 0.6          ## the share of top speed left with nothing in the store
var auto_rate := 0.0            ## the best even pace in steps a second, for autoplay. 0: as fast as fingers go
var most_width := 24.0         ## as far as the picture widens to keep the leader on it
var middle_m := TrackPlan.LANES * TrackPlan.LANE_WIDTH / 2.0   ## this far out from the inside edge is the middle of the picture
var how_to := "Tap {step_left} and {step_right} in turn. An even rhythm is a fast one"

var how_to_helped := ""        ## the same at the levels where the athlete helps, if it is different

var _runners := {}              # entrant id -> RaceRunner
var _running_order: Array[RaceRunner] = []
var _set_at := -1.6
var _said := {}
var _leader := 0
var _leader_since := 0.0
var _seed := 0
var _auto := {}                 # autoplay's hand: when the next step is due, and what it misjudges
var _auto_rng := RandomNumberGenerator.new()
var _blocks: Array[Node3D] = []
var _ring: Node3D
var _wide := USUAL_WIDTH
var _over_at := INF             # when the runner on view finished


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
	add_child(RaceNotes.new(self))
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
		var held := HELD_S * Levels.held(runner.level)
		if at_s > -SETTLING_S and runner.held_until == 0.0 and held > 0.0:
			runner.held_until = held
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
	_choose_width(delta)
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
	if Levels.helps(runner.level) and length_m - runner.distance > 12.0:
		return   # a slip, far from the line
	if runner.dip_at == INF and runner.speed > 3.0:
		runner.dip_at = at_s


## Called for every runner after each step, wherever they are run.
func _after_move(_runner: RaceRunner, _before: float, _delta: float) -> void:
	pass


## Top speed and tiredness for the local player this step.
func _speed_limit(runner: RaceRunner) -> float:
	if not uses_energy:
		return top_speed
	var out := top_speed * lerpf(tired_speed, 1.0, smoothstep(0.0, 0.22, runner.energy))
	var held_back := Levels.pace(runner.level) * steady_speed
	if held_back > 0.0:
		# Whoever taps too fast for the distance loses nothing by it at the easier levels.
		var fair := 1.0 - runner.distance / length_m
		var most := lerpf(held_back, top_speed, smoothstep(fair, fair + 0.3, runner.energy))
		out = maxf(minf(top_speed, most / maxf(runner.drive.drive, 0.1)), held_back) if runner.energy > 0.0 else out
	return out


## Pacing asks for far fewer steps than sprinting, so an easier level takes less off.
func _taps_share(runner: RaceRunner) -> float:
	return sqrt(Levels.taps(runner.level)) if uses_energy else Levels.taps(runner.level)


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
	return _on_course((lane - 0.5) * TrackPlan.LANE_WIDTH, distance)


## So many metres out from the inside edge and along the race. On the picture both kinds of course are one straight line,
## and level runners are level on it: the 400 m needs no staggered start, because nobody can see a bend.
func _on_course(out_m: float, distance: float) -> Transform3D:
	var to_finish := length_m - distance
	if chute:
		return Transform3D(Basis.IDENTITY, Vector3(TrackPlan.lane_x(1) + out_m - TrackPlan.LANE_WIDTH / 2.0, 0, TrackPlan.FINISH_Z + to_finish))
	return TrackPlan.on_track(out_m, to_finish)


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
		runner.energy = maxf(0.0, runner.energy - use * delta * clock_rate * _drain_share(runner) * (1.0 + rhythm_drain * (1.0 - drive.evenness)))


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
	if runner == _watched():
		_over_at = clock_s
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
		return {"title": "On your marks", "hint": how_to_helped if how_to_helped != "" and Levels.helps(runner.level) else how_to}
	if clock_s < 0.0:
		return {"title": "Set" if has_set else "Wait", "hint": "Too soon. You will be held back at the start" if runner.held_until > 0.0 else ""}
	var time := Scoring.mark_text(event_id(), runner.mark) if runner.done and runner.status == OK else _clock_text()
	var out := {"title": time, "meters": [{"id": "speed", "text": "Speed", "value": clampf(runner.speed / clock_rate / top_speed, 0.0, 1.0)}]}
	if uses_energy:
		var ideal := 1.0 - clampf(runner.distance / length_m, 0.0, 1.0)
		out.meters.append({"id": "energy", "text": "Energy", "value": runner.energy,
			"good_from": maxf(ideal - FAIR_BY, 0.0), "good_to": minf(ideal + FAIR_BY, 1.0)})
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


## From the side, with the player left of the middle, because what matters is ahead. Close on the line-up before the gun,
## then wide enough for the leader as long as that keeps everyone big enough.
func view() -> Dictionary:
	var runner := _watched()
	if runner == null:
		return super()
	var opening := smoothstep(-3.0, 0.0, clock_s)
	var after := smoothstep(0.3, 2.5, clock_s - _over_at) if _over_at < INF else 0.0
	return {"look_at": _on_course(middle_m, runner.distance).origin,
		"width": lerpf(lerpf(START_WIDTH, _wide, opening), START_WIDTH + 1.0, after),
		"anchor": Vector2(lerpf(0.5, 0.36, opening * (1.0 - after)), 0.75), "course": &"straight" if chute else &"track"}


## The width drifts, so that the picture never jumps when somebody takes the lead.
func _choose_width(delta: float) -> void:
	var me := _watched()
	if me == null or clock_s < 0.0:
		return
	var gap := 0.0
	for runner in _running_order:
		gap = maxf(gap, runner.distance - me.distance)
	_wide = lerpf(_wide, clampf((gap + 2.5) / 0.6, USUAL_WIDTH, most_width), 1.0 - exp(-delta * 0.9))


## Plays as a person would, for tests, smoke runs and balance. skill 0 is a beginner and 1 never errs. As in the field
## events, fingers go from 5 to 8.5 steps a second and everything that has to be judged is a little off.
func autoplay(entrant_id: int, skill := 0.7) -> void:
	var runner: RaceRunner = _runners[entrant_id]
	var loose := 1.0 - skill
	if _auto.is_empty():
		_auto_rng.seed = hash("%d/%s/hand" % [_seed, event_id()])
		_auto = {"next": 0.16 + 0.12 * loose, "steps": 0, "judged": 1.0 + clampf(_auto_rng.randfn(0.0, 0.1), -0.2, 0.2) * loose,
			"dip_s": maxf(0.13 + _auto_rng.randfn(0.0, 0.12) * loose, 0.02)}
	while clock_s >= _auto.next:
		press(entrant_id, &"step_left" if _auto.steps % 2 == 0 else &"step_right", _auto.next)
		_auto.steps += 1
		var rate := lerpf(5.0, 8.5, skill)
		if auto_rate > 0.0 and skill >= 0.0:   # someone new just taps
			# Goes by feel, and by the marked range on the energy meter.
			var fair := 1.0 - runner.distance / length_m
			var correction := 0.9 if runner.energy < fair - FAIR_BY else (1.08 if runner.energy > fair + FAIR_BY else 1.0)
			rate = minf(rate, auto_rate * _taps_share(runner) * _auto.judged * correction)
		var gap := (1.0 + clampf(_auto_rng.randfn(0.0, 0.2), -0.4, 0.4) * loose + (0.1 if _auto.steps % 2 == 0 else -0.1) * loose) / rate
		_auto.next += gap
	if not runner.done and runner.dip_at == INF and length_m - runner.distance < runner.speed * _auto.dip_s:
		press(entrant_id, &"action", clock_s)


# --- Small things ---

func _add_runner(entrant: Dictionary, difficulty: String) -> void:
	var runner := RaceRunner.new()
	runner.id = entrant.id
	runner.name = str(entrant.get("name", ""))
	runner.kind = str(entrant.get("kind", "local"))
	runner.lane = int(entrant.lane)
	runner.level = Levels.of(entrant)
	runner.drive.set_level(runner.level)
	runner.drive.set_best_rate(best_rate * _taps_share(runner) / Levels.taps(runner.level))
	runner.drive.kindness = KINDNESS
	runner.figure = load("res://athletes/athlete.tscn").instantiate()
	add_child(runner.figure)
	var look := entrant.duplicate()
	if runner.kind == "rival":
		look = entrant.rival.duplicate()
		var span: Array = Rivals.RANGE[event_id()]
		runner.pace = RivalPace.new(event_id(), length_m, Rivals.mark(look, event_id(), _seed, difficulty),
			hash("%d/%d/%s/pace" % [_seed, runner.id, event_id()]), lerpf(span[0], span[1], PACK), clock_rate)
	for key: String in ["skin", "kit", "trim"]:
		if look.get(key) is String:
			look[key] = Color(look[key])
	runner.figure.set_look(look)
	runner.kit = look.kit if look.get("kit") is Color else FlatStyle.CORAL
	if runner.kind == "local":
		_ring = Node3D.new()
		add_child(_ring)
		Flat.of(_ring, RaceArt.ring, -16)
	_runners[runner.id] = runner
	_running_order.append(runner)


func _draw(runner: RaceRunner, _delta: float) -> void:
	var pose := _pose_of(runner)
	var place := _place_of(runner)
	place.origin.y += pose[2] if pose.size() > 2 else 0.0
	runner.figure.transform = place
	runner.figure.pose(pose[0], pose[1], runner.speed)
	if runner.kind == "local" and _ring != null:
		_ring.position = Vector3(place.origin.x, 0.0, place.origin.z)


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
	for runner in _running_order:
		var blocks := Node3D.new()
		blocks.transform = _place_of(runner) * Transform3D(Basis(), Vector3(0, 0, 0.55))
		add_child(blocks)
		_blocks.append(blocks)
		Flat.of(blocks, RaceArt.blocks, -8)
