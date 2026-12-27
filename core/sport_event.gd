class_name SportEvent
extends Node3D
## The one shape every event has. Online play, scoring, screens, cameras and sound work with this class alone and
## never ask which event is running. See INTERFACES.md, "Events".

## Something worth a camera, a sound or a line of commentary. Names are listed in INTERFACES.md.
signal moment(moment_name: StringName, data: Dictionary)
## One try is over: {mark, status, attempt}. Races send this once.
signal attempt_ended(entrant_id: int, attempt: Dictionary)
## Everyone has finished. The same array as results().
signal finished(results: Array)

const OK := "ok"
const FOUL := "foul"
const DID_NOT_FINISH := "dnf"

var entrants: Array = []      ## [{id, name, lane, kind}], kind is "local", "remote" or "rival"
var clock_s := 0.0            ## Event time. For races 0 is the gun, and it is negative before it.
var _results := {}


## Which event this is, as Scoring knows it, such as "100m".
func event_id() -> String:
	return ""


## Called once, before the event is shown. options may hold seed, attempts and difficulty.
func setup(for_entrants: Array, _options := {}) -> void:
	entrants = for_entrants


## Start the event clock at this value. All computers are told the same shared moment, so each may call this with a
## slightly different negative number and still hear the gun together.
func start_at(event_clock_s: float) -> void:
	clock_s = event_clock_s


## The local player's keys. at_s is the event clock when the key went down, finer than a physics step.
## action is "step_left", "step_right" or "action".
func press(_entrant_id: int, _action: StringName, _at_s: float) -> void:
	pass


func release(_entrant_id: int, _action: StringName, _at_s: float) -> void:
	pass


## One fixed step of play for the entrants this computer runs. Whoever owns the event calls it, never _process.
func advance(delta: float) -> void:
	clock_s += delta


## What other computers need to draw this entrant. Plain data, small: it is sent many times a second.
func entrant_state(_entrant_id: int) -> Dictionary:
	return {}


## A state from another computer, for an entrant whose kind is "remote".
func apply_entrant_state(_entrant_id: int, _state: Dictionary, _at_s: float) -> void:
	pass


## What the screen should tell this entrant now, read every frame. Every key may be left out:
## {title, hint, attempt, attempts, marks: [{mark, status}], meters: [{id, value, good_from, good_to, text}]}
## title is the one large line. A meter's value and its good range run from 0 to 1. "speed" and "power" are usual ids.
func hud(_entrant_id: int) -> Dictionary:
	return {}


## For checks without a person: called before each step, it presses this entrant's keys well enough for a decent mark.
func autoplay(_entrant_id: int) -> void:
	pass


## Where the camera belongs now: {position, look_at, fov}.
func camera() -> Dictionary:
	return {"position": Vector3(0, 2, 5), "look_at": Vector3.ZERO, "fov": 50.0}


## Best first: [{id, mark, status, points}]. mark is seconds in races, metres in field events.
func results() -> Array:
	var out: Array = _results.values()
	var race := Scoring.is_race(event_id())
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if (a.status == OK) != (b.status == OK):
			return a.status == OK
		return a.mark < b.mark if race else a.mark > b.mark)
	return out


## Subclasses and the online thread report final marks here, so that points are worked out in one place.
func record(entrant_id: int, mark: float, status := OK) -> void:
	if _results.has(entrant_id):
		return
	var shown := Scoring.rounded(event_id(), mark)
	_results[entrant_id] = {"id": entrant_id, "mark": shown, "status": status,
		"points": Scoring.points(event_id(), shown) if status == OK else 0}
	if _results.size() == entrants.size():
		finished.emit(results())
