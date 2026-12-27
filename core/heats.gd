class_name Heats
extends RefCounted
## Up to 28 athletes (8 players and 20 rivals) share an eight-lane track, so races in lanes are run in heats.

const LANED: PackedStringArray = ["100m", "400m", "110m_hurdles"]


## Returns a list of heats, each a list of entrants with "lane" set. Players always run together, in the first heat, with
## rivals filling the empty lanes. The 1500 m is one race from a curved line: everyone is in one heat and lane is the
## place on that line.
static func plan(event_id: String, entrants: Array) -> Array:
	var players := entrants.filter(func(e: Dictionary) -> bool: return e.kind != "rival")
	var ordered := players + entrants.filter(func(e: Dictionary) -> bool: return e.kind == "rival")
	var size := TrackPlan.LANES if event_id in LANED else maxi(ordered.size(), 1)
	var out := []
	for start in range(0, ordered.size(), size):
		var heat := []
		var group := ordered.slice(start, start + size)
		for i in group.size():
			var entrant: Dictionary = group[i].duplicate()
			# The middle lanes fill first: 4, 5, 3, 6, 2, 7, 1, 8.
			entrant.lane = [4, 5, 3, 6, 2, 7, 1, 8][i] if event_id in LANED else i + 1
			heat.append(entrant)
		out.append(heat)
	return out if not out.is_empty() else [[]]
