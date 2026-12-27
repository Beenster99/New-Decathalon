extends RefCounted


static func race(steps_a_second: float, uneven := 0.0, first := 0.16) -> Array:
	var event := Sprint100m.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(event)
	event.setup([{"id": 1, "name": "A", "lane": 4, "kind": "local"}])
	event.start_at(-0.5)
	var next := first
	var count := 0
	while event.results().is_empty() and event.clock_s < 60.0:
		if event.clock_s + 1.0 / 120.0 >= next:
			event.press(1, &"step_left" if count % 2 == 0 else &"step_right", next)
			count += 1
			next += (1.0 + (uneven if count % 2 == 0 else -uneven)) / steps_a_second
		event.advance(1.0 / 120.0)
	var out := event.results()
	event.queue_free()
	return out


func test_times_make_sense() -> String:
	var best: float = race(8.5)[0].mark
	var usual: float = race(6.5)[0].mark
	var ragged: float = race(8.5, 0.35)[0].mark
	var mashing: float = race(14.0)[0].mark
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


func test_false_start() -> String:
	var early := race(8.0, 0.0, -0.1)
	return "" if early[0].status == SportEvent.FOUL and early[0].points == 0 else str(early)


func test_same_foot_does_not_run() -> String:
	var drive := RunDrive.new()
	for i in 40:
		drive.step(&"step_left", i * 0.1)
		drive.advance(0.1, i * 0.1)
	return "" if drive.speed < 1.0 else "one key alone reaches %.1f m/s" % drive.speed
