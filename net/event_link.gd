class_name EventLink
extends Node
## Joins one SportEvent to the other computers: event.add_child(EventLink.new(event)) after setup() is all it takes.
## It sends the local athlete's states, attempts, moments and mark, and gives the event everybody else's.
##
## An event does its part by
## - recording marks, and sending attempts and moments, for local and rival entrants only: a remote one's come from here;
## - drawing remote athletes from apply_entrant_state, which is called before every step with a smooth state for that moment;
## - taking apply_attempt(entrant_id, attempt), if it has attempts.
## In a race the state may hold m and s, the mark and status of someone who has finished: see _physics_process.

## Moments that belong to one athlete, and that everyone should see and hear.
const SHARED_MOMENTS: Array[StringName] = [&"false_start", &"finish", &"attempt_start", &"take_off", &"landing", &"release", &"foul", &"plant",
	&"arch", &"raise", &"clearance", &"bar_down", &"hurdle_down", &"lead_change", &"kick"]
## In races every computer sees these for itself.
const SEEN_IN_RACES: Array[StringName] = [&"finish", &"hurdle_down", &"lead_change"]
const LINGER_S := 8.0         ## go on sending after the result, while the last ones slow down
const CLOCK_SLACK_S := 0.01

var event: SportEvent
var _me := 0
var _race := false
var _tracks := {}             # entrant id -> StateTrack
var _checked := {}            # entrant id -> [mark, status] from the host
var _running := false
var _sent_mark := false
var _over_for := -1.0
var _drift := 0.0
var _drift_steps := 0


func _init(for_event: SportEvent) -> void:
	event = for_event


func _ready() -> void:
	_me = Net.local_entrant_id()
	_race = Scoring.is_race(event.event_id())
	var rate: Variant = event.get("clock_rate")
	Net.clock_rate = rate if rate is float else 1.0
	for entrant: Dictionary in event.entrants:
		if entrant.kind == "remote":
			_tracks[entrant.id] = StateTrack.new(_race)
	event.attempt_ended.connect(_on_attempt)
	event.moment.connect(_on_moment)
	Net.event_clock_set.connect(func(_clock_s: float) -> void: _running = true)
	Net.entrant_state_received.connect(_on_state)
	Net.attempt_received.connect(_on_attempt_received)
	Net.mark_received.connect(_on_mark_received)
	Net.moment_received.connect(_on_moment_received)
	Net.result_received.connect(func(_id: String, _results: Array) -> void: _over_for = 0.0)


func _physics_process(delta: float) -> void:
	if not _running:
		return
	_hold_clock()
	for id: int in _tracks:
		var state: Dictionary = _tracks[id].at(event.clock_s)
		if not state.is_empty():
			if _race:
				# A runner says in the state that they have finished. Only the mark that the host has checked counts.
				state = state.duplicate()
				state.erase("m")
				state.erase("s")
				if _checked.has(id):
					state.merge({"m": _checked[id][0], "s": _checked[id][1]})
			event.apply_entrant_state(id, state, event.clock_s)
	if not _sent_mark:
		for result: Dictionary in event.results():
			if result.id == _me:
				_sent_mark = true
				Net.send_mark(result.mark, result.status)
	if _over_for >= 0.0:
		_over_for += delta
	if _over_for < LINGER_S:
		Net.send_entrant_state(event.entrant_state(_me), event.clock_s)


## A computer that stutters before the gun falls behind the shared clock. Put it right while nothing depends on it.
## After the gun nobody touches the clock: each player's time is their own.
func _hold_clock() -> void:
	if not Net.is_online() or event.clock_s > -0.3:
		return
	var behind := Net.event_clock() - event.clock_s
	if not is_finite(behind):
		return
	_drift += behind
	_drift_steps += 1
	if _drift_steps >= 12:   # steps come in bunches, so go by the average
		if absf(_drift / _drift_steps) > CLOCK_SLACK_S:
			event.clock_s += _drift / _drift_steps
		_drift = 0.0
		_drift_steps = 0


func _on_attempt(id: int, attempt: Dictionary) -> void:
	if id == _me and not _race:
		Net.send_attempt(attempt)


func _on_moment(moment_name: StringName, data: Dictionary) -> void:
	if data.get("id", 0) == _me and moment_name in SHARED_MOMENTS and not (_race and moment_name in SEEN_IN_RACES):
		Net.send_moment(moment_name, data)


func _on_state(id: int, state: Dictionary, at_s: float) -> void:
	if _tracks.has(id):
		_tracks[id].add(at_s, state)


func _on_attempt_received(id: int, attempt: Dictionary) -> void:
	# My own come back only when I return to an event that this computer had forgotten.
	if _is_here(id):
		event.apply_attempt(id, attempt)


func _on_mark_received(id: int, mark: float, status: String) -> void:
	if _is_here(id):
		_checked[id] = [mark, status]
		event.record(id, mark, status)


func _on_moment_received(id: int, moment_name: StringName, data: Dictionary) -> void:
	if _tracks.has(id) and moment_name in SHARED_MOMENTS and data.get("id", 0) == id:
		var here := data.duplicate()
		if here.has("shown"):   # whether it was on their screen says nothing about ours
			here.shown = event.has_method("is_shown") and event.call("is_shown", id)
		event.moment.emit(moment_name, here)


func _is_here(id: int) -> bool:
	return event.entrants.any(func(e: Dictionary) -> bool: return e.id == id)
