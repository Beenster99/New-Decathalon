extends RefCounted


static func begin(script: GDScript, rivals := 0, options := {}) -> JumpEvent:
	var event: JumpEvent = script.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(event)
	var entrants := [{"id": 1, "name": "A", "lane": 1, "kind": "local"}]
	for rival: Dictionary in Rivals.pick(rivals, 3):
		entrants.append({"id": rival.id, "name": rival.name, "lane": 1, "kind": "rival", "rival": rival})
	event.setup(entrants, options)
	event.start_at(-0.5)
	return event


static func play(script: GDScript, skill: float, rivals := 0, options := {}) -> Dictionary:
	var event := begin(script, rivals, options)
	while event.results().size() < event.entrants.size() and event.clock_s < 900.0:
		event.autoplay(1, skill)
		event.advance(1.0 / 120.0)
	var out := {"results": event.results(), "marks": event.jumpers[1].marks, "clock": event.clock_s}
	event.queue_free()
	return out


static func jump(rate: float, behind: float, hold: float, second: float) -> float:
	var event := LongJump.new()
	var j := Jumper.new()
	j.reset_run(event.top_speed(), event.kindness())
	var t := 0.0
	var next := 0.1
	var foot := 0
	while j.drive.distance < event.run_length():
		if t >= next:
			j.drive.step(&"step_left" if foot % 2 else &"step_right", next)
			foot += 1
			next += 1.0 / rate
		j.drive.advance(1.0 / 120.0, t)
		t += 1.0 / 120.0
	j.toe_d = event.run_length() - behind
	j.plant_speed = j.drive.speed
	j.hold = hold
	j.flight = event.launch(j)
	if second != INF:
		j.second = j.flight.end - LongJump.REACH_BEFORE + second
		j.flight = event.launch(j)
	var out := LongJump.distance(j.flight)
	event.free()
	return out


func test_marks_reward_skill() -> String:
	var perfect := jump(8.5, 0.0, 0.2, 0.0)
	var good := jump(7.0, 0.2, 0.24, 0.08)
	var plain := jump(5.5, 0.4, 0.1, INF)
	print("  long jump: perfect %.2f, good %.2f, plain %.2f; hold 0.1 %.2f, 0.3 %.2f, 0.4 %.2f; no reach %.2f" % [perfect, good, plain,
		jump(8.5, 0, 0.1, 0), jump(8.5, 0, 0.3, 0), jump(8.5, 0, 0.4, 0), jump(8.5, 0, 0.2, INF)])
	if perfect < 8.2 or perfect > 8.8:
		return "a perfect jump is %.2f" % perfect
	if good < 6.4 or good > 7.8 or plain < 4.2 or plain > 6.2:
		return "good %.2f, plain %.2f" % [good, plain]
	for hold: float in [0.0, 0.08, 0.34, 0.42]:
		if jump(8.5, 0, hold, 0) > perfect - 0.1:
			return "holding for %.2f s is as good as the best" % hold
	return ""


func test_a_foot_well_over_the_line_is_a_foul() -> String:
	for case: Array in [[0.01, SportEvent.OK], [-0.15, SportEvent.OK], [-0.3, SportEvent.FOUL]]:
		var event := begin(LongJump)
		event.advance(0.6)
		var j: Jumper = event.jumpers[1]
		j.enter(Jumper.Phase.RUN, event.clock_s)
		j.drive.speed = 9.0
		j.drive.distance = event.run_length() - case[0] - 9.0 * 0.004
		event.press(1, &"action", event.clock_s + 0.004)
		event.release(1, &"action", event.clock_s + 0.25)
		for i in 240:
			event.advance(1.0 / 120.0)
		var status: String = j.marks[0].status
		event.queue_free()
		if status != case[1]:
			return "%.2f m from the line gave %s" % [case[0], status]
	return ""


func test_absent_player_ends_in_time() -> String:
	var event := begin(LongJump, 3)
	while event.results().size() < 4 and event.clock_s < 400.0:
		event.advance(1.0 / 60.0)
	var seconds := event.clock_s
	var mine: Array = event.results().filter(func(r: Dictionary) -> bool: return r.id == 1)
	event.queue_free()
	return "" if seconds < 150.0 and mine.size() == 1 and mine[0].status == SportEvent.FOUL else "took %.0f s, %s" % [seconds, mine]


func test_rivals_jump_their_marks() -> String:
	var event := begin(LongJump)
	var j := Jumper.new()
	j.attempt = 1
	for mark: float in [5.6, 6.4, 7.21, 8.1]:
		j.reset_run(event.top_speed())
		event.aim(j, mark)
		var got := Scoring.rounded("long_jump", LongJump.distance(j.flight))
		if absf(got - mark) > 0.011 or j.flight.k < 0.8 or j.flight.k > 1.2:
			return "%.2f became %.2f with a stretch of %.2f" % [mark, got, j.flight.k]
	event.queue_free()
	var out := play(LongJump, 0.8, 20)
	print("  long jump: 20 rivals, %.0f s, best %s, own marks %s" % [out.clock, out.results[0], out.marks.map(func(m: Dictionary) -> float: return m.mark)])
	return "" if out.results.size() == 21 and out.clock < 120.0 else "%d results after %.0f s" % [out.results.size(), out.clock]


func test_other_computer_sees_the_same_jump() -> String:
	return mirror(LongJump)


## Sends one player's states and attempts to a second copy of the event, as net/event_link.gd does, and compares.
static func mirror(script: GDScript) -> String:
	var here := begin(script)
	var there: JumpEvent = script.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(there)
	there.setup([{"id": 2, "name": "B", "lane": 1, "kind": "local"}, {"id": 1, "name": "A", "lane": 1, "kind": "remote"}], {})
	there.start_at(-0.7)
	here.attempt_ended.connect(func(_id: int, attempt: Dictionary) -> void: there.apply_attempt(1, attempt))
	var worst := 0.0
	var biggest := 0
	var a: Jumper = here.jumpers[1]
	var b: Jumper = there.jumpers[1]
	while here.results().is_empty() and here.clock_s < 900.0:
		here.autoplay(1, 0.85)
		here.advance(1.0 / 120.0)
		there.advance(1.0 / 120.0)
		var state := here.entrant_state(1)
		biggest = maxi(biggest, var_to_bytes(state).size())
		there.apply_entrant_state(1, bytes_to_var(var_to_bytes(state)), there.clock_s)
		there.shown = b
		there._place(b)
		if a.phase in [Jumper.Phase.RUN, Jumper.Phase.AIR]:
			worst = maxf(worst, a.pivot.position.distance_to(b.pivot.position))
	var same: bool = there.jumpers[1].marks == here.jumpers[1].marks
	here.queue_free()
	there.queue_free()
	return "" if same and worst < 0.02 and biggest < 200 else "same marks %s, apart by %.2f m, %d bytes" % [same, worst, biggest]
