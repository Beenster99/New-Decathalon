class_name Sprint100m
extends SportEvent
## Stage 0 stand-in for the 100 metres: one runner, a gun and a time. Owned by the running thread from stage 1.

const LENGTH_M := 100.0
const FASTEST_REACTION_S := 0.1

var _runners := {}         # entrant id -> {drive, figure, done, false_start}
var _gun_fired := false
var _auto_next := 0.18
var _auto_steps := 0


func event_id() -> String:
	return "100m"


func setup(for_entrants: Array, options := {}) -> void:
	super(for_entrants, options)
	for entrant: Dictionary in entrants:
		var figure: Athlete = load("res://athletes/athlete.tscn").instantiate()
		add_child(figure)
		figure.position = Vector3(TrackPlan.lane_x(entrant.lane), 0, 0)
		figure.pose(&"set", 0.0, 0.0)
		_runners[entrant.id] = {"drive": RunDrive.new(), "figure": figure, "done": false, "after": 0.0}


func press(entrant_id: int, action: StringName, at_s: float) -> void:
	if action not in [&"step_left", &"step_right"] or not _runners.has(entrant_id):
		return
	var runner: Dictionary = _runners[entrant_id]
	if runner.done:
		return
	if at_s < FASTEST_REACTION_S:
		if at_s > -1.0:   # tapping while the figure is still settling is no offence
			runner.done = true
			moment.emit(&"false_start", {"id": entrant_id})
			record(entrant_id, 0.0, FOUL)
		return
	runner.drive.step(action, at_s)


func advance(delta: float) -> void:
	super(delta)
	if not _gun_fired and clock_s >= 0.0:
		_gun_fired = true
		moment.emit(&"gun", {})
	for id: int in _runners:
		var runner: Dictionary = _runners[id]
		var drive: RunDrive = runner.drive
		var before := drive.distance
		drive.advance(delta, clock_s if not runner.done else INF)
		if not runner.done and drive.distance >= LENGTH_M:
			runner.done = true
			# The line falls between two steps of the clock, so work out exactly when it was crossed.
			var part := (LENGTH_M - before) / (drive.distance - before)
			var time := clock_s - delta * (1.0 - part)
			attempt_ended.emit(id, {"mark": time, "status": OK, "attempt": 1})
			moment.emit(&"finish", {"id": id, "mark": time})
			record(id, time)
		var figure: Athlete = runner.figure
		figure.position.z = -drive.distance
		if drive.speed > 0.05:
			figure.pose(&"run", drive.distance, drive.speed)
		else:
			figure.pose(&"set" if clock_s < 0.2 and not runner.done else &"stand", 0.0, 0.0)


func entrant_state(entrant_id: int) -> Dictionary:
	var drive: RunDrive = _runners[entrant_id].drive
	return {"d": drive.distance, "v": drive.speed}


func hud(entrant_id: int) -> Dictionary:
	if clock_s < -1.6:
		return {"title": "On your marks", "hint": "Tap Left and Right in turn. An even rhythm is a fast one"}
	if clock_s < 0.0:
		return {"title": "Set"}
	return {"title": "%.1f" % clock_s, "meters": [{"id": "speed", "value": _runners[entrant_id].drive.speed / RunDrive.TOP_SPEED}]}


func autoplay(entrant_id: int, skill := 0.7) -> void:
	while clock_s >= _auto_next:
		press(entrant_id, &"step_left" if _auto_steps % 2 == 0 else &"step_right", _auto_next)
		_auto_steps += 1
		_auto_next += 1.0 / lerpf(5.0, 8.5, skill)


func camera() -> Dictionary:
	var ahead := 0.0
	var x := 0.0
	for id: int in _runners:
		ahead = maxf(ahead, _runners[id].drive.distance)
		x = _runners[id].figure.position.x
	return {"position": Vector3(x + 6.0, 2.3, -ahead + 4.5), "look_at": Vector3(x, 1.0, -ahead - 2.5), "fov": 48.0}
