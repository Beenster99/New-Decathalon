class_name Hurdles110m
extends RaceEvent
## The 110 metres hurdles: keep the rhythm going and press Action at the right spot before each of ten hurdles.
## The hurdles are Jolt bodies: they stand still until someone hits them. A hit costs speed, never the race.

const COUNT := TrackPlan.HURDLES
const BETWEEN_M := TrackPlan.HURDLE_GAP_M
const HEIGHT_M := TrackPlan.HURDLE_HEIGHT
const FLIGHT_S := 0.39
const BEST_AT := 0.6            ## the share of the flight that should lie before the hurdle
const CLEAN := 0.09             ## within this of it nothing is lost
const CLEARS := 0.26            ## within this the hurdle stays up
const HELP_AT := 0.35          ## at the easier levels the athlete goes alone, this share of a flight before the hurdle
const HELP_COST := 0.03
const RISE_M := 0.35

var _hurdles := {}              # lane -> [RigidBody3D]
var _strip: Node3D
var _clumsy := {}               # rival id -> hurdles they will hit, one bit each


func _init() -> void:
	length_m = 110.0
	top_speed = 9.48
	best_rate = 7.0
	time_limit_s = 40.0
	how_to = "Tap {step_left} and {step_right} to run. Press {action} on the bright strip to clear each hurdle"


func event_id() -> String:
	return "110m_hurdles"


## Metres from the start, counting hurdles from 0.
static func hurdle_m(index: int) -> float:
	return TrackPlan.FIRST_HURDLE_M + index * BETWEEN_M


static func flight_m(speed: float) -> float:
	return clampf(speed * FLIGHT_S, 1.6, 3.7)


func _build() -> void:
	_build_blocks()
	for lane in range(1, TrackPlan.LANES + 1):
		var row := []
		for i in COUNT:
			var body := RigidBody3D.new()
			body.collision_layer = 1 << 2
			body.collision_mask = 1 | 1 << 2
			body.mass = 10.0
			body.freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
			body.freeze = true
			for part: Array in [[Vector3(1.18, 0.07, 0.03), Vector3(0, HEIGHT_M - 0.035, 0)],
					[Vector3(0.04, 1.0, 0.04), Vector3(-0.55, 0.5, 0)], [Vector3(0.04, 1.0, 0.04), Vector3(0.55, 0.5, 0)],
					[Vector3(1.18, 0.04, 0.7), Vector3(0, 0.03, 0.33)]]:
				var shape := CollisionShape3D.new()
				var box := BoxShape3D.new()
				box.size = part[0]
				shape.shape = box
				shape.position = part[1]
				body.add_child(shape)
			body.transform = _in_lane(lane, hurdle_m(i))
			add_child(body)
			RaceArt.hurdle(body, HEIGHT_M)
			row.append(body)
		_hurdles[lane] = row
	for runner in _running_order:
		if runner.kind == "local":
			_strip = Node3D.new()
			add_child(_strip)
			Flat.of(_strip, func(on: Flat) -> void: RaceArt.strip(on, _room(runner) * flight_m(maxf(runner.speed, 7.0))), -18)
		elif runner.kind == "rival":
			var rng := RandomNumberGenerator.new()
			rng.seed = hash("%d/%d/hits" % [_seed, runner.id])
			var bits := 0
			for i in COUNT:
				if rng.randf() < 0.08:
					bits |= 1 << i
			_clumsy[runner.id] = bits


## The share of a flight either way of the best spot that costs this player nothing.
static func _room(runner: RaceRunner) -> float:
	return minf(Levels.room(runner.level, CLEAN * FLIGHT_S) / FLIGHT_S, BEST_AT * 0.85)


func _action(runner: RaceRunner, at_s: float) -> void:
	if runner.helped and runner.in_air():
		runner.helped = false   # only a little late: it was the player's own after all
	if runner.next_hurdle >= COUNT and not runner.in_air():
		super(runner, at_s)
	elif not runner.in_air() and runner.speed > 2.0:
		_take_off(runner, runner.distance + runner.speed * clampf(at_s - clock_s, 0.0, 0.05))


func _take_off(runner: RaceRunner, from_m: float) -> void:
	runner.air_from = from_m
	runner.air_m = flight_m(runner.speed)
	moment.emit(&"take_off", {"id": runner.id})


func _run(runner: RaceRunner, delta: float) -> void:
	var before := runner.drive.speed
	super(runner, delta)
	if runner.in_air():
		runner.drive.speed = minf(runner.drive.speed, before)   # nothing to push against


func _after_move(runner: RaceRunner, before: float, _delta: float) -> void:
	if runner.kind == "remote":
		var from: float = runner.told.get("a", -INF)
		if from > runner.air_from + 1.0:
			_take_off(runner, from)
		var down: int = runner.told.get("k", 0)
		for i in COUNT:
			if down & (1 << i) and runner.distance > hurdle_m(i) - 0.3:
				_knock(runner, i)
	if runner.next_hurdle >= COUNT:
		return
	var at := hurdle_m(runner.next_hurdle)
	if runner.kind == "rival" and not runner.in_air() and runner.distance >= at - BEST_AT * flight_m(runner.speed):
		if runner.air_from < at - 5.0:
			_take_off(runner, runner.distance)
	if runner.kind == "local" and Levels.helps(runner.level) and not runner.in_air() and runner.speed > 2.0 \
			and runner.distance >= at - HELP_AT * flight_m(runner.speed):
		_take_off(runner, runner.distance)
		runner.helped = true
	if before < at and runner.distance >= at:
		_cross(runner, runner.next_hurdle)
		runner.next_hurdle += 1


## The moment the body reaches a hurdle.
func _cross(runner: RaceRunner, index: int) -> void:
	if runner.kind == "remote":
		return
	if runner.kind == "rival":
		if _clumsy[runner.id] & (1 << index):
			_knock(runner, index)
		return
	var off := (hurdle_m(index) - runner.air_from) / maxf(runner.air_m, 0.01) - BEST_AT
	off = absf(Levels.eased(runner.level, off * FLIGHT_S)) / FLIGHT_S
	if runner.helped:
		runner.drive.speed *= 1.0 - HELP_COST
		runner.helped = false
	if not runner.in_air():
		_knock(runner, index)
		runner.drive.speed *= 0.5
		runner.drive.drive *= 0.6
		runner.stumble_at = clock_s
	elif off > CLEARS:
		_knock(runner, index)
		runner.drive.speed *= 0.74
		runner.stumble_at = clock_s
	else:
		runner.drive.speed *= 1.0 - 0.2 * clampf((off - CLEAN) / (CLEARS - CLEAN), 0.0, 1.0)
		moment.emit(&"clearance", {"id": runner.id, "height": HEIGHT_M, "clean": off <= CLEAN})


func _knock(runner: RaceRunner, index: int) -> void:
	if runner.downed & (1 << index):
		return
	runner.downed |= 1 << index
	var body: RigidBody3D = _hurdles[runner.lane][index]
	body.freeze = false
	body.apply_impulse(Vector3(0, 0.5, -0.45 * maxf(runner.speed, 2.0)) * body.mass * 0.45, Vector3(0, HEIGHT_M - 0.1, 0))
	moment.emit(&"hurdle_down", {"id": runner.id})


func _more_state(runner: RaceRunner, state: Dictionary) -> void:
	if runner.air_from > 0.0:
		state.a = snappedf(runner.air_from, 0.01)
	if runner.downed != 0:
		state.k = runner.downed


## How good a jump would be right now: the meter fills as the hurdle nears, and the good range is where to press.
func _more_hud(runner: RaceRunner, told: Dictionary) -> void:
	if runner.next_hurdle < COUNT and not runner.done:
		var gap := hurdle_m(runner.next_hurdle) - runner.distance
		var flight := flight_m(runner.speed)
		told.meters.append({"id": "jump", "text": "Hurdle", "value": clampf(1.0 - gap / BETWEEN_M, 0.0, 1.0),
			"good_from": 1.0 - (BEST_AT + _room(runner)) * flight / BETWEEN_M, "good_to": 1.0 - (BEST_AT - _room(runner)) * flight / BETWEEN_M})


func _pose_of(runner: RaceRunner) -> Array:
	if runner.in_air():
		var p := runner.flight()
		return [_known(&"hurdle", &"run"), p if _known(&"hurdle", &"") != &"" else runner.distance, RISE_M * 4.0 * p * (1.0 - p)]
	var since := clock_s - runner.stumble_at
	if since < 0.45 and _known(&"stumble", &"") != &"":
		return [&"stumble", since / 0.45]
	return super(runner)


func _draw(runner: RaceRunner, delta: float) -> void:
	super(runner, delta)
	if runner.kind != "local" or _strip == null:
		return
	_strip.visible = runner.next_hurdle < COUNT and not runner.done
	if _strip.visible:
		var flight := flight_m(maxf(runner.speed, 7.0))
		_strip.transform = _in_lane(runner.lane, hurdle_m(runner.next_hurdle) - BEST_AT * flight)


func autoplay(entrant_id: int, skill := 0.7) -> void:
	super(entrant_id, skill)
	var runner: RaceRunner = _runners[entrant_id]
	if runner.next_hurdle < COUNT and not runner.in_air():
		if _auto.get("for") != runner.next_hurdle:
			_auto["for"] = runner.next_hurdle
			_auto.late_s = clampf(_auto_rng.randfn(0.0, 0.12), -0.25, 0.25) * (1.0 - skill)
		if hurdle_m(runner.next_hurdle) - runner.distance <= BEST_AT * flight_m(runner.speed) - _auto.late_s * runner.speed:
			press(entrant_id, &"action", clock_s)
