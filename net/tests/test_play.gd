extends RefCounted
## The parts of online play that need no second computer.


func test_states_pack_small() -> String:
	var state := {"d": 43.21, "v": 11.25, "n": -7, "on": true, "p": Vector3(1, 2, 3), "q": Vector2(4, 5), "s": "run", "k": &"set"}
	var packed := StatePack.pack(state)
	var got: Variant = StatePack.unpack(packed)
	if not got is Dictionary or got.size() != state.size():
		return "came back as %s" % got
	for key: String in state:
		var same: bool = absf(got[key] - state[key]) < 0.0001 if state[key] is float else got[key] == state[key] or str(got[key]) == str(state[key])
		if not same:
			return "%s came back as %s" % [key, got[key]]
	if StatePack.pack({"d": 43.21, "v": 11.25}).size() > 16:
		return "a runner takes %d bytes" % StatePack.pack({"d": 43.21, "v": 11.25}).size()
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	for i in 3000:   # damaged ones must do no harm
		var junk := packed.slice(0, rng.randi() % packed.size())
		if not junk.is_empty():
			junk[rng.randi() % junk.size()] = rng.randi() % 256
		StatePack.unpack(junk)
	return ""


## A sprinter as heard over a poor link: late, unevenly, some never. Drawn where they are, and never running backwards.
func test_runner_is_drawn_in_place() -> String:
	var where := func(t: float) -> float: return 11.5 * (t - 1.25 * (1.0 - exp(-t / 1.25))) if t > 0.0 else 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 8
	var coming := []
	for i in 200:
		var at := i * 0.05
		if rng.randf() > 0.1:
			coming.append([at + 0.08 + rng.randf() * 0.08, at, {"d": where.call(at)}])
	coming.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var track := StateTrack.new(true)
	var worst := 0.0
	var before := 0.0
	for step in 1100:
		var now := step / 120.0
		while not coming.is_empty() and coming[0][0] <= now:
			var heard: Array = coming.pop_front()
			track.add(heard[1], heard[2])
		var shown: Dictionary = track.at(now)
		if shown.is_empty():
			continue
		if shown.d < before - 0.02:
			return "ran backwards by %.2f m at %.2f s" % [before - shown.d, now]
		before = shown.d
		if now > 1.0:
			worst = maxf(worst, absf(shown.d - where.call(now)))
	return "" if worst < 0.6 else "drawn %.2f m away from the truth" % worst


func test_replay_blends_only_what_moves() -> String:
	var track := StateTrack.new(false)
	track.add(1.0, {"t": 1.0, "n": 1, "s": "up"})
	track.add(1.1, {"t": 2.0, "n": 3, "s": "down"})
	track.add(1.2, {"u": 5.0, "n": 3})
	var half := track.at(1.05 + StateTrack.BEHIND_S)
	if absf(half.t - 1.5) > 0.01 or half.n != 1 or half.s != "up":
		return str(half)
	var next := track.at(1.15 + StateTrack.BEHIND_S)
	return "" if next == {"u": 5.0, "n": 3} else str(next)


func test_possible_marks() -> String:
	for case: Array in [["100m", 9.9, "ok", 10.0, true], ["100m", 5.0, "ok", 20.0, false], ["100m", 10.0, "ok", 3.0, false],
			["100m", 0.0, "dnf", 3.0, true], ["100m", NAN, "ok", 30.0, false], ["100m", "10", "ok", 30.0, false], ["100m", 10.0, "gold", 30.0, false],
			["long_jump", 7.9, "ok", 5.0, true], ["long_jump", 70.0, "ok", 5.0, false], ["shot_put", -1.0, "ok", 5.0, false]]:
		if MarkCheck.is_possible(case[0], case[1], case[2], case[3]) != case[4]:
			return "wrong about %s" % [case]
	for event_id in Scoring.ORDER:
		var best: float = Rivals.RANGE[event_id][1]
		if not MarkCheck.is_possible(event_id, best, "ok", 10000.0):
			return "an excellent %s is refused" % event_id
	for event_id: String in MarkCheck.LIMIT_S:
		var race: RaceEvent = load(load("res://core/game.gd").EVENTS[event_id]).new()
		var ends := race.time_limit_s / race.clock_rate
		race.free()
		if ends >= MarkCheck.time_limit(event_id):
			return "the host stops the %s before it ends" % event_id
	return ""


func test_a_save_without_levels() -> String:
	var old := Contest.create([{"id": 1, "name": "A", "kind": "local"}, {"id": 2, "name": "B", "kind": "remote", "level": "easy"}], 3, 9)
	var contest := Contest.from_data(old.to_data())
	for list: Array in [contest.players, contest.entrants(), contest.field_for("100m"), old.entrants()]:
		for who: Dictionary in list:
			if who.get("level") != {1: "normal", 2: "easy"}.get(int(who.id)):
				return str(who)
	return ""


func test_saved_contests() -> String:
	var before := ContestStore.folder
	ContestStore.folder = "user://test_contests"
	var out := _try_store()
	for file in DirAccess.get_files_at(ContestStore.folder):
		DirAccess.remove_absolute(ContestStore.folder.path_join(file))
	DirAccess.remove_absolute(ContestStore.folder)
	ContestStore.folder = before
	return out


func _try_store() -> String:
	var contest := Contest.create([{"id": 1, "name": "A", "kind": "local"}], 3, 9)
	contest.add_results("100m", [{"id": 1, "mark": 10.5, "status": "ok", "points": 975}])
	var name_of := ContestStore.new_name()
	if not ContestStore.save(name_of, {"contest": contest.to_data(), "places": {"x": 1}}):
		return "could not save"
	var kept := ContestStore.open(name_of)
	if kept.is_empty() or Contest.from_data(kept.contest).standings()[0].id != contest.standings()[0].id or kept.places != {"x": 1}:
		return "came back as %s" % kept
	var whole := FileAccess.get_file_as_bytes(ContestStore._path(name_of))
	for size: int in [0, 3, 40, whole.size() - 1]:   # a file cut short
		var file := FileAccess.open(ContestStore._path(name_of), FileAccess.WRITE)
		file.store_buffer(whole.slice(0, size))
		file.close()
		if not ContestStore.open(name_of).is_empty() or not ContestStore.list().is_empty():
			return "%d bytes were taken for a contest" % size
	for bad: String in ["", "../settings", "0123456789abcdeg"]:
		if ContestStore.save(bad, {}) or not ContestStore.open(bad).is_empty():
			return "accepted the name %s" % bad
	for i in ContestStore.KEEP + 3:
		ContestStore.save(ContestStore.new_name(), {"contest": contest.to_data(), "places": {}})
	return "" if ContestStore.list().size() == ContestStore.KEEP else "keeps %d" % ContestStore.list().size()
