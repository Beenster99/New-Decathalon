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

var entrants: Array = []      ## [{id, name, lane, kind, country}], kind is "local", "remote" or "rival". A player also has "level", one of Contest.LEVELS, and a rival "rival", its row of rivals.json
var clock_s := 0.0            ## Event time. For races 0 is the gun, and it is negative before it.
var _results := {}


## Which event this is, as Scoring knows it, such as "100m".
func event_id() -> String:
	return ""


## Called once, before the event is shown. options hold seed and difficulty.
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


## What other computers need to draw this entrant, sent many times a second. Only bools, ints, floats, short strings,
## Vector2 and Vector3, under 200 bytes. Angles must not jump when they wrap round, because values are smoothed between.
func entrant_state(_entrant_id: int) -> Dictionary:
	return {}


## A state from another computer, for an entrant whose kind is "remote". It comes before every step, already smoothed for
## that moment, so just draw it.
func apply_entrant_state(_entrant_id: int, _state: Dictionary, _at_s: float) -> void:
	pass


## An attempt made on another computer, as attempt_ended would have told it. It may also bring back the local entrant's
## own earlier attempts, after they left and returned. Do not emit attempt_ended for it.
func apply_attempt(_entrant_id: int, _attempt: Dictionary) -> void:
	pass


## What the screen should tell this entrant now, read every frame. Every key may be left out:
## {title, hint, attempt, attempts, marks: [{mark, status}], meters: [{id, value, good_from, good_to, text}], height, watching}
## height is the bar now in metres. watching names the athlete on show when it isn't this one.
## title is the one large line. A meter's value and its good range run from 0 to 1. "speed" and "power" are usual ids.
func hud(_entrant_id: int) -> Dictionary:
	return {}


## For checks without a person: called before each step, it presses this entrant's keys. skill runs from 0 to 1.
func autoplay(_entrant_id: int, _skill := 0.7) -> void:
	pass


## What the picture should show now, seen from the side: {look_at, width, anchor, course, cut}. look_at is a world place, width is
## how many metres fit across, anchor is where on the picture look_at belongs (0 to 1), course is "straight" or "track", and
## cut is true to jump there. FlatView.START has the usual values.
func view() -> Dictionary:
	return FlatView.START


## Best first: [{id, mark, status, points}]. mark is seconds in races, metres in field events.
func results() -> Array:
	return Scoring.ranked(event_id(), _results.values())


## Final marks are reported here, so that points are worked out in one place. Events do it for local entrants and rivals;
## net/event_link.gd does it for remote ones, with the mark the host has checked.
func record(entrant_id: int, mark: float, status := OK) -> void:
	if _results.has(entrant_id):
		return
	var shown := Scoring.rounded(event_id(), mark)
	_results[entrant_id] = {"id": entrant_id, "mark": shown, "status": status,
		"points": Scoring.points(event_id(), shown) if status == OK else 0}
	if _results.size() == entrants.size():
		finished.emit(results())
