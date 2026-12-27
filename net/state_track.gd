class_name StateTrack
extends RefCounted
## Turns another player's athlete, heard of in uneven steps, into smooth movement. Floats and vectors move smoothly;
## everything else changes when it is heard. Angles should be sent without wrapping round.
##
## In races the athlete is shown where they must be by now, so that side by side on the screen means side by side in the race.
## In other events the picture runs a little late instead, and shows exactly what happened.

const AHEAD_S := 0.4       ## the furthest to guess forwards
const BEHIND_S := 0.15
const KEEP_S := 1.5
const CATCH_UP := 9.0      ## how quickly a wrong guess is put right

var ahead := true
var _samples: Array = []   # [event time, state], oldest first
var _shown := {}
var _shown_at := 0.0


func _init(show_ahead := true) -> void:
	ahead = show_ahead


func add(at_s: float, state: Dictionary) -> void:
	if not _samples.is_empty() and at_s <= _samples[-1][0]:
		return
	_samples.append([at_s, state])
	while _samples.size() > 2 and _samples[0][0] < at_s - KEEP_S:
		_samples.pop_front()


## The state to draw at this event time. Empty until something has been heard.
func at(clock_s: float) -> Dictionary:
	if _samples.is_empty():
		return {}
	return _guess(clock_s) if ahead else _replay(clock_s - BEHIND_S)


func _guess(clock_s: float) -> Dictionary:
	var newest: Array = _samples[-1]
	var earlier: Array = _samples[0]
	for sample: Array in _samples:
		if sample[0] <= newest[0] - 0.12:
			earlier = sample
	var span: float = newest[0] - earlier[0]
	var lead := clampf(clock_s - newest[0], 0.0, AHEAD_S)
	var step := clampf(clock_s - _shown_at, 0.0, 0.25)
	var share := 1.0 - exp(-step * CATCH_UP)
	var out := {}
	for key: String in newest[1]:
		var now: Variant = newest[1][key]
		if not _moves(now):
			out[key] = now
			continue
		var slope: Variant = now * 0.0
		if span > 0.0 and _moves(earlier[1].get(key)):
			slope = (now - earlier[1][key]) / span
		var there: Variant = now + slope * lead
		if _moves(_shown.get(key)) and typeof(_shown[key]) == typeof(now):
			var moved: Variant = _shown[key] + (slope * step if lead < AHEAD_S else now * 0.0)
			out[key] = lerp(moved, there, share)
		else:
			out[key] = there
	_shown = out
	_shown_at = clock_s
	return out


func _replay(clock_s: float) -> Dictionary:
	var before: Array = _samples[0]
	for sample: Array in _samples:
		if sample[0] <= clock_s:
			before = sample
			continue
		var share := clampf((clock_s - before[0]) / maxf(sample[0] - before[0], 0.001), 0.0, 1.0)
		if before[1].size() != sample[1].size() or not before[1].has_all(sample[1].keys()):
			return sample[1]   # another phase, with other keys: nothing to blend
		var out: Dictionary = before[1].duplicate()
		for key: String in out:
			if _moves(out[key]) and typeof(sample[1].get(key)) == typeof(out[key]):
				out[key] = lerp(out[key], sample[1][key], share)
		return out
	return before[1]


static func _moves(value: Variant) -> bool:
	return value is float or value is Vector2 or value is Vector3
