extends RefCounted

const Shared := preload("res://events/tests/test_long_jump.gd")


## Two players on two computers, each seeing the other as net/event_link.gd shows them: 0.15 s late.
static func together(script: GDScript) -> String:
	var events: Array[JumpEvent] = []
	var seen := [0, 0]
	var watched := [0.0, 0.0]
	var late := [[], []]
	for me in 2:
		var event: JumpEvent = script.new()
		(Engine.get_main_loop() as SceneTree).root.add_child(event)
		event.setup([{"id": 1, "name": "A", "level": "hard", "kind": "local" if me == 0 else "remote"}, {"id": 2, "name": "B", "level": "hard", "kind": "local" if me == 1 else "remote"}], {"seed": 5 + me})
		event.start_at(-0.2)
		events.append(event)
	for me in 2:
		var other := events[1 - me]
		events[me].attempt_ended.connect(func(id: int, attempt: Dictionary) -> void:
			seen[me] += 1
			if id != me + 1:
				seen[me] += 1000
			other.apply_attempt(me + 1, attempt))
	while (events[0].results().size() < 2 or events[1].results().size() < 2) and events[0].clock_s < 600.0:
		for me in 2:
			late[me].append(events[me].entrant_state(me + 1))
			if late[me].size() > 18:
				events[1 - me].apply_entrant_state(me + 1, late[me].pop_front(), events[1 - me].clock_s)
			events[me].autoplay(me + 1, 0.6 + 0.3 * me)
			events[me].advance(1.0 / 120.0)
			if events[me].shown.kind == "remote" and events[me].shown.phase == Jumper.Phase.AIR:
				watched[me] += 1.0 / 120.0
			for result: Dictionary in events[me].results():
				if result.id == me + 1 and events[1 - me].results().filter(func(r: Dictionary) -> bool: return r.id == me + 1).is_empty():
					events[1 - me].record(result.id, result.mark, result.status)
	var out := ""
	if events[0].results().size() < 2 or events[1].results() != events[0].results():
		out = "%s and %s" % [events[0].results(), events[1].results()]
	elif seen[0] > 100 or seen[1] > 100:
		out = "attempts were announced for a remote player"
	elif watched[0] + watched[1] < 0.5:
		out = "nobody ever saw the other jump"
	elif events[0].jumpers[2].marks.size() != events[1].jumpers[2].marks.size():
		out = "a card is incomplete"
	print("  %s together: %.0f s, watched the other fly for %.1f and %.1f s" % [script.get_global_name(), events[0].clock_s, watched[0], watched[1]])
	for event in events:
		event.queue_free()
	return out


func test_long_jump() -> String:
	return together(LongJump)


func test_high_jump() -> String:
	return together(HighJump)


func test_pole_vault() -> String:
	return together(PoleVault)
