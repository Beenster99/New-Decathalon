extends RefCounted


func test_a_whole_contest() -> String:
	var contest := Contest.create([{"id": 1, "name": "A", "kind": "local"}, {"id": 2, "name": "B", "kind": "remote"}], 20, 77)
	var count := 0
	while contest.current_event() != "":
		var event_id := contest.current_event()
		var results := []
		for entrant: Dictionary in contest.field_for(event_id):
			var mark := Scoring.rounded(event_id, Rivals.mark(entrant.get("rival", contest.rivals[0]), event_id, 77))
			results.append({"id": entrant.id, "mark": mark, "status": "ok", "points": Scoring.points(event_id, mark)})
		contest.add_results(event_id, results)
		if contest.done[event_id].size() != 22:
			return "%s has %d results" % [event_id, contest.done[event_id].size()]
		contest = Contest.from_data(bytes_to_var(var_to_bytes(contest.to_data())))
		count += 1
	var table := contest.standings()
	if count != 10 or table.size() != 22:
		return "%d events, %d athletes" % [count, table.size()]
	for i in range(1, table.size()):
		if table[i].total > table[i - 1].total or table[i].points.size() != 10:
			return "the standings are out of order"
	return "" if table[0].place == 1 and table[0].total > 7000 else str(table[0])


func test_someone_who_left() -> String:
	var contest := Contest.create([{"id": 1, "name": "A", "kind": "local"}, {"id": 2, "name": "B", "kind": "remote", "away": true}], 3, 5)
	if contest.field_for("100m").any(func(e: Dictionary) -> bool: return e.id == 2):
		return "they still have a lane"
	return "" if contest.standings().size() == 5 else "they lost their line in the standings"


func test_a_copied_contest_keeps_its_lanes() -> String:
	var here := Contest.create([{"id": 1, "name": "A", "kind": "local"}], 7, 5)
	var there := Contest.from_data(here.to_data())
	for i in here.rivals.size():
		if here.rivals[i].id != there.rivals[i].id:
			return "rival %d differs" % i
	return ""
