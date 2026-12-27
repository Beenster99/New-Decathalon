extends RefCounted

const Shared := preload("res://events/tests/test_long_jump.gd")


## The highest bar that this take-off clears.
static func reach(speed: float, turn_error: float, toe_error: float, hold: float, arch_error: float) -> float:
	var event := HighJump.new()
	var j := Jumper.new()
	j.turn_d = HighJump.TURN_AT + turn_error
	j.toe_d = event.ideal_toe(j) + toe_error
	j.plant_speed = speed
	j.hold = hold
	j.height = 1.0
	j.flight = event.launch(j)
	if arch_error != INF:
		j.second = event.second_ideal(j) + arch_error
		j.flight = event.launch(j)
	var out: float = 1.0 + j.flight.spare
	event.free()
	j.pivot.free()
	return out


func test_heights_reward_skill() -> String:
	var perfect := reach(8.2, 0, 0, 0.2, 0)
	var good := reach(7.4, 0.4, -0.15, 0.24, 0.05)
	var plain := reach(6.0, 1.0, -0.3, 0.12, 0.15)
	print("  high jump: perfect %.2f, good %.2f, plain %.2f; 0.5 m early %.2f, 0.5 late %.2f, tap %.2f, no arch %.2f, curve 2 m early %.2f, late %.2f" % [perfect, good, plain,
		reach(8.2, 0, -0.5, 0.2, 0), reach(8.2, 0, 0.5, 0.2, 0), reach(8.2, 0, 0, 0, 0), reach(8.2, 0, 0, 0.2, INF), reach(8.2, -2, 0, 0.2, 0), reach(8.2, 2, 0, 0.2, 0)])
	if perfect < 2.2 or perfect > 2.42 or good < 1.9 or good > perfect - 0.1 or plain < 1.35 or plain > good - 0.15:
		return "perfect %.2f, good %.2f, plain %.2f" % [perfect, good, plain]
	for worse: float in [reach(8.2, 0, -0.5, 0.2, 0), reach(8.2, 0, 0.5, 0.2, 0), reach(8.2, 0, 0, 0.35, 0), reach(8.2, 0, 0, 0.2, 0.2)]:
		if worse > perfect - 0.05:
			return "a mistake costs nothing"
	return ""


func test_holding_a_button_runs_through_the_heights() -> String:
	var event := Shared.begin(HighJump)
	event.advance(0.6)
	var j: Jumper = event.jumpers[1]
	event.press(1, &"step_right", event.clock_s)
	var one := j.height
	for i in 60:
		event.advance(1.0 / 60.0)
	var many := j.height
	event.release(1, &"step_right", event.clock_s)
	for i in 60:
		event.advance(1.0 / 60.0)
	var after := j.height
	event.queue_free()
	return "" if many > one + 0.15 and after == many else "%.2f, %.2f, %.2f" % [one, many, after]


func test_three_misses_and_choosing() -> String:
	var event := Shared.begin(HighJump)
	event.advance(0.6)
	var j: Jumper = event.jumpers[1]
	for i in 3:
		event.press(1, &"step_right", event.clock_s)
	event.press(1, &"step_left", event.clock_s)
	if not is_equal_approx(j.height, 1.55):
		return "chose %.2f" % j.height
	event.press(1, &"action", event.clock_s)
	while event.results().is_empty() and event.clock_s < 300.0:
		event.advance(1.0 / 60.0)
	var lines := j.marks
	event.queue_free()
	return "" if lines.size() == 3 and event.results()[0].status == SportEvent.FOUL and is_equal_approx(lines[2].mark, 1.55) else str(lines)


func test_whole_contests() -> String:
	return whole(HighJump, 1.55, 2.4)


static func whole(script: GDScript, lowest: float, highest: float) -> String:
	var last := 0.0
	for skill: float in [0.3, 0.7, 1.0]:
		var out: Dictionary = Shared.play(script, skill, 20)
		var mine: Dictionary = out.results.filter(func(r: Dictionary) -> bool: return r.id == 1)[0] if not out.results.is_empty() else {}
		var card := " ".join(out.marks.map(func(m: Dictionary) -> String: return "%.2f%s" % [m.mark, "o" if m.status == SportEvent.OK else "x"]))
		print("  %s: skill %.1f made %s in %d tries, %.0f s; best %.2f; %s" % [script.get_global_name(), skill, mine.get("mark"), out.marks.size(), out.clock, out.results[0].mark, card])
		if out.results.size() != 21:
			return "%d results" % out.results.size()
		if skill > 0.5 and out.clock > 100.0:
			return "a contest takes %.0f s" % out.clock
		if mine.mark < last - 0.001:
			return "more skill did not help"
		last = mine.mark
		if skill > 0.5 and (last < lowest or last > highest):
			return "skill %.1f made %.2f" % [skill, last]
	return ""


func test_rivals_keep_to_their_cards() -> String:
	return cards(HighJump)


## Every rival's card ends at the best rung of its mark, and the jump that is shown does what the card says.
static func cards(script: GDScript) -> String:
	var event: BarJump = Shared.begin(script, 20)
	event.focus.height = 99.0
	for j: Jumper in event.jumpers.values():
		if j.kind != "rival":
			continue
		var card := event.rival_card(j)
		for line: Dictionary in card:
			j.reset_run(event.top_speed())
			if not event.prepare_rival(j) or (j.flight.spare >= 0.0) != (line.status == SportEvent.OK) or absf(j.flight.spare) > 0.12:
				return "%s at %.2f: %s, spare %.3f" % [j.called, line.mark, line.status, j.flight.spare]
			j.marks.append(line)
		if not is_equal_approx(j.best(), event.rival_best(j)) or event.misses_of(j) != 3:
			return "%s ends at %.2f, not %.2f" % [j.called, j.best(), event.rival_best(j)]
	event.queue_free()
	return ""


func test_other_computer_sees_the_same_jump() -> String:
	return Shared.mirror(HighJump)


func test_returning_player_carries_on() -> String:
	var event := Shared.begin(HighJump)
	event.apply_attempt(1, {"mark": 1.7, "status": "ok"})
	event.apply_attempt(1, {"mark": 1.75, "status": "foul"})
	event.advance(0.6)
	event.apply_attempt(1, {"mark": 1.75, "status": "foul"})
	var j: Jumper = event.jumpers[1]
	var right := j.attempt == 3 and is_equal_approx(j.height, 1.75) and j.phase == Jumper.Phase.READY
	event.queue_free()
	return "" if right else "try %d at %.2f" % [j.attempt, j.height]


func test_knocked_bar_falls() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var bar := JumpBar.new(2.0, 2.7)
	tree.root.add_child(bar)
	bar.set_up(1.9, true)
	for i in 20:
		await tree.physics_frame
	var held := bar.bar_height()
	bar.knock(Vector3(0, 0.5, -2.5), 0.3)
	for i in 60:
		await tree.physics_frame
	var fell := held - bar.bar_height()
	bar.queue_free()
	return "" if absf(held - 1.885) < 0.01 and fell > 0.5 else "held at %.2f, then fell %.2f" % [held, fell]
