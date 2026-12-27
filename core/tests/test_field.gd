extends RefCounted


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
