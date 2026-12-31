extends RefCounted

## [which rival, event, seed, level, attempt, mark]
const KNOWN := [
	[0, "100m", 9, "normal", 1, 11.01], [7, "shot_put", 2147483000, "hard", 3, 16.58],
	[13, "1500m", 123456, "easy", 1, 287.84], [19, "pole_vault", 77, "normal", 1, 4.59]]


func test_rivals_are_complete() -> String:
	var all := Rivals.all()
	var names := {}
	for rival: Dictionary in all:
		names[rival.name] = true
		for key: String in ["id", "country", "figure", "height_m", "build", "skin", "hair", "kit", "trim", "sprint", "jump", "throw", "stamina"]:
			if not rival.has(key):
				return "%s has no %s" % [rival.name, key]
	return "" if all.size() == Rivals.MOST and names.size() == Rivals.MOST else "%d rivals, %d names" % [all.size(), names.size()]


func test_rivals_are_repeatable_and_sensible() -> String:
	if Rivals.pick(7, 5) != Rivals.pick(7, 5) or Rivals.pick(7, 5) == Rivals.pick(7, 6):
		return "the seed does not decide who takes part"
	var totals := []
	for rival: Dictionary in Rivals.all():
		var total := 0
		for event_id: String in Scoring.ORDER:
			if Rivals.mark(rival, event_id, 9) != Rivals.mark(rival, event_id, 9):
				return "a mark changed"
			total += Scoring.points(event_id, Scoring.rounded(event_id, Rivals.mark(rival, event_id, 9)))
		totals.append(total)
	totals.sort()
	return "" if totals[0] > 5500 and totals[-1] < 9200 and totals[-1] - totals[0] > 500 else "totals run from %d to %d" % [totals[0], totals[-1]]


## Every computer in a game works these out for itself, so they are written down here: the same on any machine.
func test_marks_are_the_same_everywhere() -> String:
	var rivals := Rivals.all()
	var got := []
	for one: Array in KNOWN:
		got.append(Scoring.rounded(one[1], Rivals.mark(rivals[one[0]], one[1], one[2], one[3], one[4])))
	var wanted := KNOWN.map(func(one: Array) -> float: return one[5])
	for i in got.size():
		if absf(got[i] - wanted[i]) > 0.001:
			return "marks are %s, not %s" % [got, wanted]
	return ""


func test_marks_stay_in_range_and_strengths_show() -> String:
	var rivals := Rivals.all()
	for event_id: String in Scoring.ORDER:
		var span: Array = Rivals.RANGE[event_id]
		var middling := {}
		for level: String in Levels.ALL:
			for rival: Dictionary in rivals:
				var sum := 0.0
				for s in 30:
					var share := inverse_lerp(span[0], span[1], Rivals.mark(rival, event_id, s, level))
					if share < Rivals.LEAST or share > 1.0 or level == "hard" and share < 0.0:
						return "%s: %s is out of range" % [event_id, rival.name]
					sum += share / 30.0
				if level == "normal":
					middling[rival] = sum
		# Whoever is clearly better at it does better on average.
		for a: Dictionary in rivals:
			for b: Dictionary in rivals:
				if a[span[2]] > b[span[2]] + 0.12 and middling[a] <= middling[b]:
					return "%s: %s is listed as stronger than %s, but isn't" % [event_id, a.name, b.name]
	return ""


func test_heats() -> String:
	var entrants := []
	for i in 28:
		entrants.append({"id": i, "kind": "rival" if i % 4 else "remote"})
	var heats := Heats.plan("100m", entrants)
	var seen := {}
	for heat: Array in heats:
		var lanes := {}
		for entrant: Dictionary in heat:
			seen[entrant.id] = true
			lanes[entrant.lane] = true
		if heat.size() > 8 or lanes.size() != heat.size():
			return "a heat has %d athletes in %d lanes" % [heat.size(), lanes.size()]
	if heats[0].filter(func(e: Dictionary) -> bool: return e.kind != "rival").size() != 7:
		return "the players were split up"
	if seen.size() != 28 or Heats.plan("1500m", entrants).size() != 1:
		return "someone was left out"
	return ""
