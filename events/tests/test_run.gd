extends RefCounted


static func race(steps_a_second: Variant, uneven := 0.0, first := 0.16, at_action := Callable(), event: RaceEvent = null, level := "hard") -> Dictionary:
	var run := RaceSim.open(event if event != null else Sprint100m.new(), 0, 1, level)
	var out := RaceSim.run(run, steps_a_second, uneven, first, at_action)
	run.queue_free()
	return out


static func jump_at(share: float) -> Callable:
	return func(event: RaceEvent, runner: RaceRunner) -> void:
		if runner.next_hurdle < Hurdles110m.COUNT and not runner.in_air() \
				and Hurdles110m.hurdle_m(runner.next_hurdle) - runner.distance <= share * Hurdles110m.flight_m(runner.speed):
			event.press(1, &"action", event.clock_s)


static func act_at(metres: float) -> Callable:
	return func(event: RaceEvent, runner: RaceRunner) -> void:
		if runner.distance >= metres and runner.dip_at == INF and runner.kick_at == INF:
			event.press(1, &"action", event.clock_s)


func test_times_make_sense() -> String:
	var best: float = race(8.0).mark
	var usual: float = race(6.0).mark
	var ragged: float = race(8.0, 0.35).mark
	var mashing: float = race(14.0).mark
	print("  100 m: best %.2f, usual %.2f, ragged %.2f, 14 a second %.2f" % [best, usual, ragged, mashing])
	if best < 9.6 or best > 10.4:
		return "a perfect run takes %.2f s" % best
	if usual < best + 0.8:
		return "slower tapping is not slower running"
	if ragged < best + 0.15:
		return "rhythm does not matter"
	if mashing < best - 0.15:
		return "tapping past the best rate still pays"
	return ""


## The first time with a pad: three ragged taps a second and nothing else.
func test_a_beginner_gets_round() -> String:
	var got := {}
	for level in ["beginner", "easy", "normal"]:
		got[level] = [race(3.0, 0.25, 0.4, Callable(), null, level), race(3.0, 0.25, 0.4, Callable(), Hurdles110m.new(), level),
			race(3.0, 0.25, 0.4, Callable(), Run400m.new(), level), race(3.0, 0.25, 0.4, Callable(), Run1500m.new(), level)].map(
			func(one: Dictionary) -> float: return one.mark)
	print("  3 taps a second: beginner %s, easy %s, normal %s" % ["beginner", "easy", "normal"].map(func(level: String) -> Array:
		return got[level].map(func(mark: float) -> float: return snappedf(mark, 0.1))))
	var most := [12.2, 16.0, 53.0, 295.0]
	for i in 4:
		if got.beginner[i] == 0.0 or got.beginner[i] > most[i] or got.beginner[i] > got.easy[i] + (5.0 if i == 3 else 0.0) or got.easy[i] > got.normal[i]:
			return "race %d: beginner %.1f, easy %.1f, normal %.1f" % [i, got.beginner[i], got.easy[i], got.normal[i]]
	return ""


func test_mashing_costs_a_beginner_nothing() -> String:
	var lap: float = race(9.0, 0.3, 0.16, Callable(), Run400m.new(), "beginner").mark
	var calm: float = race(3.0, 0.0, 0.16, Callable(), Run400m.new(), "beginner").mark
	return "" if lap < calm + 1.0 else "mashing takes %.1f, tapping calmly %.1f" % [lap, calm]


func test_a_beginner_is_not_held_for_a_false_start() -> String:
	var early := race(3.0, 0.0, -0.4, Callable(), null, "beginner")
	return "" if early.runner.held_until == 0.0 and early.mark < 12.5 else "%.2f, held until %.2f" % [early.mark, early.runner.held_until]


func test_false_start_costs_time_not_the_race() -> String:
	var clean: float = race(8.0).mark
	var early := race(8.0, 0.0, -0.1)
	var lost: float = early.mark - clean
	return "" if early.status == SportEvent.OK and lost > 0.3 and lost < 0.9 else "lost %.2f s, %s" % [lost, early.status]


## Real thumbs and fingers: one hand a little later than the other, and no two steps quite alike.
func test_ordinary_hands_lose_little() -> String:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var wobbly: float = race(func(_m: float) -> float: return 7.5 * rng.randf_range(0.93, 1.07), 0.06).mark
	var exact: float = race(7.5).mark
	return "" if wobbly < exact + 0.12 else "with a wobble %.2f, without %.2f" % [wobbly, exact]


## Hitting both buttons together must not count as twice the steps.
func test_both_at_once_is_one_step() -> String:
	var drive := RunDrive.new()
	for i in 40:
		drive.step(&"step_left", i * 0.22)
		drive.step(&"step_right", i * 0.22 + 0.01)
		drive.advance(0.22, i * 0.22 + 0.02)
	return "" if drive.speed < RunDrive.TOP_SPEED * 0.62 else "both together reach %.1f m/s" % drive.speed


func test_same_foot_does_not_run() -> String:
	var drive := RunDrive.new()
	for i in 40:
		drive.step(&"step_left", i * 0.1)
		drive.advance(0.1, i * 0.1)
	return "" if drive.speed < 1.0 else "one key alone reaches %.1f m/s" % drive.speed


func test_lighter_tapping_asks_for_less() -> String:
	var was: Variant = Engine.get_main_loop().root.get_node("Settings").get_value("gameplay/light_tapping")
	var settings: Node = Engine.get_main_loop().root.get_node("Settings")
	settings.set_value("gameplay/light_tapping", true)
	var light: float = race(5.25).mark
	settings.set_value("gameplay/light_tapping", was)
	return "" if absf(light - race(8.1).mark) < 0.25 else "light tapping gives %.2f" % light


func test_dip_pays_only_on_the_line() -> String:
	var none: float = race(8.0).mark
	var good: float = race(8.0, 0.0, 0.16, act_at(98.6)).mark
	var early: float = race(8.0, 0.0, 0.16, act_at(85.0)).mark
	if good > none - 0.015 or good < none - 0.06:
		return "a good dip changes %.3f s" % (good - none)
	return "" if early > none + 0.03 else "an early dip changes %.3f s" % (early - none)


func test_400_rewards_an_even_pace() -> String:
	var even: float = race(4.3, 0.0, 0.16, Callable(), Run400m.new()).mark
	var careful: float = race(3.4, 0.0, 0.16, Callable(), Run400m.new()).mark
	var flat_out: float = race(9.0, 0.0, 0.16, Callable(), Run400m.new()).mark
	if even < 46.0 or even > 49.0:
		return "a well judged lap takes %.2f" % even
	return "" if careful > even + 4.0 and flat_out > even + 2.5 else "careful %.2f, even %.2f, flat out %.2f" % [careful, even, flat_out]


func test_1500_rewards_pace_and_kick() -> String:
	var even: float = race(2.36, 0.0, 0.16, act_at(1310.0), Run1500m.new()).mark
	var no_kick: float = race(2.36, 0.0, 0.16, Callable(), Run1500m.new()).mark
	var early_kick: float = race(2.36, 0.0, 0.16, act_at(300.0), Run1500m.new()).mark
	var flat_out: float = race(9.0, 0.0, 0.16, act_at(1310.0), Run1500m.new()).mark
	if even < 245.0 or even > 270.0:
		return "a well judged race takes %.1f" % even
	if no_kick < even + 1.0 or early_kick < even + 1.0:
		return "kick at the end %.1f, none %.1f, early %.1f" % [even, no_kick, early_kick]
	return "" if flat_out > even + 12.0 else "flat out takes %.1f, even %.1f" % [flat_out, even]


func test_hurdles_reward_timing() -> String:
	var clean := race(6.5, 0.0, 0.16, jump_at(0.6), Hurdles110m.new())
	var early := race(6.5, 0.0, 0.16, jump_at(0.8), Hurdles110m.new())
	var late := race(6.5, 0.0, 0.16, jump_at(0.3), Hurdles110m.new())
	var never := race(6.5, 0.0, 0.16, Callable(), Hurdles110m.new())
	if clean.mark < 12.9 or clean.mark > 14.5 or clean.runner.downed != 0:
		return "clean run %.2f, down %d" % [clean.mark, clean.runner.downed]
	if early.mark < clean.mark + 0.3 or late.mark < clean.mark + 1.0 or late.runner.downed == 0:
		return "early %.2f, late %.2f, clean %.2f" % [early.mark, late.mark, clean.mark]
	return "" if never.status == SportEvent.OK and never.mark > late.mark else "no jumps %.2f, late %.2f" % [never.mark, late.mark]


func test_hit_hurdles_fall() -> String:
	var event := RaceSim.open(Hurdles110m.new()) as Hurdles110m
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = WorldBoundaryShape3D.new()
	ground.add_child(shape)
	event.add_child(ground)
	RaceSim.run(event, 6.5)
	for i in 240:
		await (Engine.get_main_loop() as SceneTree).physics_frame
	var lane: int = event._runners[1].lane
	var lying := 0
	for body: RigidBody3D in event._hurdles[lane]:
		lying += 1 if body.global_basis.y.y < 0.5 else 0
	var standing: RigidBody3D = event._hurdles[lane % 8 + 1][0]
	var upright := standing.global_basis.y.y > 0.99
	event.queue_free()
	return "" if lying >= 8 and upright else "%d of 10 fell, untouched one upright: %s" % [lying, upright]


func test_rivals_run_their_marks() -> String:
	for event: RaceEvent in [Sprint100m.new(), Run400m.new(), Hurdles110m.new(), Run1500m.new()]:
		RaceSim.open(event, 7)
		for runner: RaceRunner in event._running_order:
			if runner.kind != "rival":
				continue
			var pace := runner.pace
			var last := 0.0
			for i in 400:
				var t := pace.mark * (i + 1) / 400.0
				var d := pace.distance_at(t)
				if d < last or pace.speed_at(t) > 12.6:
					return "%s: %s goes backwards or at %.1f m/s" % [event.event_id(), runner.name, pace.speed_at(t)]
				last = d
			if absf(last - event.length_m) > 0.01 or pace.distance_at(pace.mark - 0.02) >= event.length_m:
				return "%s: %s is at %.2f m on their mark" % [event.event_id(), runner.name, last]
		event.queue_free()
	return ""


func test_whole_field_finishes() -> String:
	for event: RaceEvent in [Sprint100m.new(), Run1500m.new()]:
		RaceSim.open(event, 20)
		var said := {}
		event.moment.connect(func(what: StringName, _data: Dictionary) -> void: said[what] = int(said.get(what, 0)) + 1)
		var closest := 9.0
		while event.results().size() < event.entrants.size() and event.clock_s < 300.0:
			event.autoplay(1)
			event.advance(RaceSim.STEP)
			if event is Run1500m and event.clock_s > 12.0 and fmod(event.clock_s, 1.0) < RaceSim.STEP:
				for a: RaceRunner in event._running_order:
					for b: RaceRunner in event._running_order:
						if a.id < b.id and not a.done and not b.done:
							closest = minf(closest, a.figure.position.distance_to(b.figure.position))
		var results := event.results()
		event.queue_free()
		if results.size() != event.entrants.size() or said.get(&"finish", 0) != results.size() or said.get(&"gun", 0) != 1:
			return "%s: %d results, %s" % [event.event_id(), results.size(), said]
		if closest < 0.3:
			return "two runners stood %.2f m apart" % closest
	return ""


## A race seen from another computer: states 20 times a second, 120 ms late, one in five lost.
func test_remote_runner_is_smooth_and_ends_alike() -> String:
	for id: String in ["100m", "110m_hurdles", "1500m"]:
		var make := func() -> RaceEvent:
			return Sprint100m.new() if id == "100m" else (Hurdles110m.new() if id == "110m_hurdles" else Run1500m.new())
		var here: RaceEvent = RaceSim.open(make.call())
		var there: RaceEvent = make.call()
		here.add_sibling(there)
		there.setup([{"id": 1, "name": "A", "lane": here.entrants[0].lane, "kind": "remote"}])
		there.start_at(-0.5)
		var post := []
		var rng := RandomNumberGenerator.new()
		rng.seed = 4
		var worst := 0.0
		var step := 0
		var last := 0.0
		while there.results().is_empty() and there.clock_s < 200.0:
			here.autoplay(1)
			here.advance(RaceSim.STEP)
			step += 1
			if step % 6 == 0 and rng.randf() > 0.2:
				post.append([here.clock_s, here.entrant_state(1)])
			while not post.is_empty() and post[0][0] < there.clock_s - 0.12:
				var news: Array = post.pop_front()
				there.apply_entrant_state(1, news[1], news[0])
			there.advance(RaceSim.STEP)
			var a: RaceRunner = here._runners[1]
			var b: RaceRunner = there._runners[1]
			if b.distance < last - 0.0001 or b.distance - last > 0.25:
				return "%s: moved %.2f m in one step" % [id, b.distance - last]
			last = b.distance
			if there.clock_s > 1.0:
				worst = maxf(worst, absf(a.distance - b.distance))
		var same: bool = not here.results().is_empty() and here.results() == there.results()
		var hits_alike: bool = here._runners[1].downed == there._runners[1].downed
		here.queue_free()
		there.queue_free()
		if not same or not hits_alike or worst > 0.8:
			return "%s: %.2f m apart at worst, same result: %s, same hurdles: %s" % [id, worst, same, hits_alike]
	return ""


func test_nobody_waits_for_ever() -> String:
	var event := RaceSim.open(Sprint100m.new(), 3)
	while event.results().size() < 4 and event.clock_s < 60.0:
		event.advance(RaceSim.STEP)
	var last: Dictionary = event.results()[-1]
	event.queue_free()
	return "" if last.id == 1 and last.status == SportEvent.DID_NOT_FINISH and last.points == 0 else str(last)
