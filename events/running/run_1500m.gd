class_name Run1500m
extends RaceEvent
## The 1500 metres: everyone together, no lanes. Judge the pace, run in someone's shelter and save a kick for the end.
## The race clock goes at twice the speed of play, so that it takes about two and a quarter minutes.

const INSIDE_M := 0.35
const WIDEST_M := 10.6           ## a step onto the surround in the early crush
const DRIFT := 1.0              ## metres a second towards the inside
const PUSH := 2.6               ## and away from someone
const SIDE_M := 0.62            ## room each runner takes sideways
const ROOM_M := 1.2             ## and lengthways
const KICK_S := 28.0            ## on the race clock
const KICK_GAIN := 1.14
const KICK_AFTER := 0.88
const SPREAD_M := 90.0          ## the start line's curve is gone by here
const HELP_KICK_M := 130.0       ## from here the athlete kicks alone at the easier levels
const SOONEST_KICK_M := 260.0   ## and earlier than this they save it
const SHELTER := 0.87           ## the share of energy used behind someone

var _bell := false
var _ahead := {}                # entrant id -> metres in front of the inside of the curved start line


func _init() -> void:
	length_m = 1500.0
	top_speed = 7.3
	best_rate = 3.2
	time_limit_s = 480.0
	clock_rate = 2.0
	chute = false
	has_set = false
	uses_energy = true
	steady_speed = 6.02
	rhythm_drain = 4.5
	drain_power = 4.0
	tired_speed = 0.5
	auto_rate = 2.4
	middle_m = 4.0
	how_to = "Tap {step_left} and {step_right} evenly and stay close behind someone. Press {action} once for your final kick"
	how_to_helped = "Tap {step_left} and {step_right} to run. Your athlete judges the pace. On the last lap, press {action} for a final kick"


func event_id() -> String:
	return "1500m"


func _build() -> void:
	var count := _running_order.size()
	for i in count:
		var runner := _running_order[i]
		runner.out_m = TrackPlan.from_middle(TrackPlan.mass_start(i, count).origin) - TrackPlan.BEND_RADIUS
		var second_row := count > 14 and i >= ceili(count / 2.0)
		_ahead[runner.id] = TrackPlan.mass_start_shift(runner.out_m) - (1.5 if second_row else 0.0)


## The head start of the curved line is used up on the way to the inside, so everyone runs 1500 m.
func _place_of(runner: RaceRunner) -> Transform3D:
	return TrackPlan.on_track(runner.out_m, length_m - runner.distance - _head_start(runner))


func _head_start(runner: RaceRunner) -> float:
	return _ahead.get(runner.id, 0.0) * (1.0 - smoothstep(0.0, SPREAD_M, runner.distance))


func _extra_way(runner: RaceRunner) -> float:
	return TrackPlan.wide_cost(runner.out_m, length_m - runner.distance) if runner.distance > SPREAD_M else 1.0


func _action(runner: RaceRunner, at_s: float) -> void:
	if Levels.helps(runner.level) and length_m - runner.distance > SOONEST_KICK_M:
		return
	if runner.kick_at == INF and runner.speed > 4.0:
		runner.kick_at = at_s
		moment.emit(&"kick", {"id": runner.id})


func _speed_limit(runner: RaceRunner) -> float:
	var out := super(runner)
	var since := (clock_s - runner.kick_at) * clock_rate
	if since >= 0.0:
		out *= KICK_GAIN if since < KICK_S else KICK_AFTER
	return out


func _drain_share(runner: RaceRunner) -> float:
	if clock_s >= runner.kick_at and (clock_s - runner.kick_at) * clock_rate < KICK_S:
		return 0.5
	return SHELTER if runner.sheltered else 1.0


## Everyone drifts to the inside unless someone is there. Where two would share a space, the one further out moves out,
## and someone coming up behind a slower runner starts to go round in good time.
func _move_out(delta: float) -> void:
	if clock_s < 0.0:
		return
	var sorted := _running_order.duplicate()
	var at := {}
	for runner: RaceRunner in sorted:
		at[runner.id] = runner.distance + _head_start(runner)
		runner.sheltered = false
		runner.drift = -DRIFT if runner.distance > 20.0 and runner.out_m > INSIDE_M else 0.0
	sorted.sort_custom(func(a: RaceRunner, b: RaceRunner) -> bool: return at[a.id] > at[b.id])
	for i in sorted.size():
		var behind: RaceRunner = sorted[i]
		for j in range(i - 1, -1, -1):
			var front: RaceRunner = sorted[j]
			var gap: float = at[front.id] - at[behind.id]
			if gap > 4.5:
				break
			var apart := front.out_m - behind.out_m
			if gap > 0.7 and gap < 3.0 and absf(apart) < 0.5:
				behind.sheltered = true
			if gap > ROOM_M + maxf(behind.speed - front.speed, 0.0) * 1.2:
				continue
			var outer := behind if apart < 0.05 else front
			var inner := front if outer == behind else behind
			if absf(apart) < SIDE_M:
				if outer.out_m < WIDEST_M:
					outer.drift = PUSH
				else:
					inner.drift = -PUSH
			elif absf(apart) < SIDE_M + 0.08 and outer.drift < 0.0:
				outer.drift = 0.0   # nicely side by side
	for runner: RaceRunner in sorted:
		runner.out_m = clampf(runner.out_m + runner.drift * delta, INSIDE_M, WIDEST_M)


func _after_move(runner: RaceRunner, _before: float, _delta: float) -> void:
	if runner.kind == "local" and Levels.helps(runner.level) and not runner.done and length_m - runner.distance < HELP_KICK_M:
		_action(runner, clock_s)
	if not _bell and runner.distance >= length_m - TrackPlan.LAP:
		_bell = true
		moment.emit(&"bell", {})


func _more_hud(runner: RaceRunner, told: Dictionary) -> void:
	var left := maxf(length_m - runner.distance, 0.0)
	var laps := int(ceilf(left / TrackPlan.LAP))
	if runner.done:
		return
	told.laps = laps
	told.kick_ready = runner.kick_at == INF
	if runner.kick_at == INF and left < SOONEST_KICK_M:
		told.hint = "Press {action} to kick"
	elif runner.sheltered and not told.has("hint"):
		told.hint = "Sheltered: saving energy"


func _pose_of(runner: RaceRunner) -> Array:
	if clock_s < 0.0 or runner.distance < 0.02 and not runner.done:
		return [_known(&"stand_start", &"stand"), 0.0]
	if runner.speed <= 0.25:
		return _at_rest(runner)
	return [&"run" if runner.done or runner.kind != "local" or runner.energy > 0.05 else _known(&"tired_run", &"run"), runner.distance]


func autoplay(entrant_id: int, skill := 0.7) -> void:
	super(entrant_id, skill)
	var runner: RaceRunner = _runners[entrant_id]
	if not _auto.has("kick_m"):
		_auto.kick_m = 190.0 + clampf(_auto_rng.randfn(0.0, 130.0), -150.0, 300.0) * (1.0 - skill)
	if runner.kick_at == INF and length_m - runner.distance < _auto.kick_m:
		press(entrant_id, &"action", clock_s)
