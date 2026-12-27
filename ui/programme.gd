class_name Programme
extends RefCounted
## Which contests the set-up screen can offer, and what they are called.

const DAY_ONE: PackedStringArray = ["100m", "long_jump", "shot_put", "high_jump", "400m"]
const DAY_TWO: PackedStringArray = ["110m_hurdles", "discus", "pole_vault", "javelin", "1500m"]


## The events whose code exists, in decathlon order.
static func playable() -> Array:
	var files: Dictionary = load("res://core/game.gd").get_script_constant_map().EVENTS
	return Array(Scoring.ORDER).filter(func(id: String) -> bool: return ResourceLoader.exists(files.get(id, "")))


## [{name, events}], the longest contest first and then each event alone. A contest is offered only when it is complete.
static func offers(ready: Array) -> Array:
	var out := []
	for whole: PackedStringArray in [Scoring.ORDER, DAY_ONE, DAY_TWO]:
		if Array(whole).all(func(id: String) -> bool: return id in ready):
			out.append({"name": name_of(Array(whole)), "events": Array(whole)})
	if ready.size() > 1 and out.is_empty():
		out.append({"name": name_of(ready), "events": ready})
	for id: String in ready:
		out.append({"name": name_of([id]), "events": [id]})
	return out


static func name_of(events: Array) -> String:
	if events.size() == 1:
		return Look.event_name(events[0])
	if events == Array(Scoring.ORDER):
		return "Decathlon"
	if events == Array(DAY_ONE):
		return "Day one"
	if events == Array(DAY_TWO):
		return "Day two"
	return "%d events" % events.size()
