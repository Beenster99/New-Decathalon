extends RefCounted
## Every event that exists is recorded and shown again.

const FOLDER := "user://test_ghosts/"


static func play_through(event: SportEvent, replay: Replay, ghost: Ghost = null, watch := Callable()) -> void:
	while event.results().size() < event.entrants.size() and event.clock_s < 260.0:
		event.autoplay(1, 0.9)
		event.advance(RaceSim.STEP)
		if replay != null:
			replay.record()
		if ghost != null:
			ghost.step()
		if watch.is_valid():
			watch.call()
	for i in 200:
		event.advance(RaceSim.STEP)
		if replay != null:
			replay.record()


static func make(id: String, rivals: int) -> SportEvent:
	var event: SportEvent = load(load("res://core/game.gd").EVENTS[id]).new()
	(Engine.get_main_loop() as SceneTree).root.add_child(event)
	var contest := Contest.create([{"id": 1, "name": "A", "kind": "local"}], rivals, 3)
	event.setup(contest.field_for(id), contest.options_for(id))
	event.start_at(-1.0)
	return event


func test_every_event_replays() -> String:
	var events: Dictionary = load("res://core/game.gd").EVENTS
	for id: String in events:
		if not ResourceLoader.exists(events[id]):
			continue
		var event := make(id, 3)
		var replay := Replay.attach(event, 1)
		replay.set_physics_process(false)
		replay.set_process(false)
		var figure := Replay._figure_of(event, 1)
		var seen := []
		play_through(event, replay, null, func() -> void: seen.append([event.clock_s, figure.global_position]))
		var after := figure.global_position
		if not replay.play():
			return id + ": nothing to show"
		var frames := 0
		var cuts := 0
		var furthest := 0.0
		var mark: float = replay.clip.mark
		while replay.playing and frames < 3000:
			var view := replay.camera()
			cuts += 1 if view.cut else 0
			if not (view.position as Vector3).is_finite() or view.position.distance_to(view.look_at) < 0.5 or view.position.y < 0.3:
				return "%s: the camera is at %s looking at %s" % [id, view.position, view.look_at]
			var at := replay._at
			var i := seen.bsearch_custom([at], func(a: Array, b: Array) -> bool: return a[0] < b[0])
			if i < seen.size():
				furthest = maxf(furthest, figure.global_position.distance_to(seen[i][1]))
			replay.step(1.0 / 60.0)
			frames += 1
		var best: Dictionary = event.results().filter(func(r: Dictionary) -> bool: return r.id == 1)[0]
		var back := figure.global_position.distance_to(after) < 0.001
		event.queue_free()
		print("  replay of %s: %.1f s, at most %.2f m off, %d views" % [id, frames / 60.0, furthest, cuts])
		if frames < 200 or frames > 1100 or furthest > 0.4 or not back or absf(best.mark - mark) > 0.011:
			return "%s: %d frames, %.2f m off, put back %s, shows %.2f and the best was %.2f" % [id, frames, furthest, back, mark, best.mark]
	return ""


func test_the_ghost_runs_the_best_race() -> String:
	for id: String in ["100m", "110m_hurdles", "1500m"]:
		if FileAccess.file_exists(FOLDER + id + ".json"):
			DirAccess.remove_absolute(FOLDER + id + ".json")
		var first := make(id, 0)
		var ghost := Ghost.attach(first, 1, true, FOLDER)
		ghost.set_physics_process(false)
		if ghost.mark() != 0.0 or ghost._runner != null:
			return "a ghost from nowhere"
		var way := []
		var mine: RaceRunner = first._runners[1]
		play_through(first, null, ghost, func() -> void: way.append(mine.distance))
		var best: float = first.results()[0].mark
		first.queue_free()

		var second := make(id, 0)
		var again := Ghost.attach(second, 1, true, FOLDER)
		again.set_physics_process(false)
		if again._runner == null or absf(again.mark() - best) > 0.011:
			return "%s: the ghost's mark is %.2f, the run was %.2f" % [id, again.mark(), best]
		var worst := 0.0
		for d: float in way:
			second.advance(RaceSim.STEP)
			again.step()
			worst = maxf(worst, absf(again._runner.distance - d))
		var nobody_else: bool = second.results().is_empty() and second.standing().size() == 1
		second.queue_free()
		DirAccess.remove_absolute(FOLDER + id + ".json")
		if worst > 0.1 or not nobody_else:
			return "%s: the ghost is %.2f m out, takes no part: %s" % [id, worst, nobody_else]
	return ""


func test_a_damaged_ghost_file_is_ignored() -> String:
	DirAccess.make_dir_recursive_absolute(FOLDER)
	for text: String in ["", "{", "[]", '{"format":1,"mark":9.9,"rows":[[1,2],[3]]}', '{"format":9,"mark":9.9,"rows":[]}']:
		var file := FileAccess.open(FOLDER + "100m.json", FileAccess.WRITE)
		file.store_string(text)
		file.close()
		var event := make("100m", 0)
		var ghost := Ghost.attach(event, 1, true, FOLDER)
		var ignored := ghost.mark() == 0.0
		event.queue_free()
		DirAccess.remove_absolute(FOLDER + "100m.json")
		if not ignored:
			return "took " + text
	return ""
