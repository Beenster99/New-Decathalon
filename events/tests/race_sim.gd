class_name RaceSim
extends RefCounted
## Runs a race without a screen, as fast as it will go, with a pretend player tapping.

const STEP := 1.0 / 120.0


static func open(event: RaceEvent, rivals := 0, seed_value := 1, level := "hard") -> RaceEvent:
	(Engine.get_main_loop() as SceneTree).root.add_child(event)
	var contest := Contest.create([{"id": 1, "name": "A", "kind": "local", "level": level}], rivals, seed_value)
	event.setup(contest.field_for(event.event_id()), contest.options_for(event.event_id()))
	event.start_at(-0.5)
	return event


## rate is steps a second, or a function from metres run to steps a second. at_action(event, runner) may press the action key.
static func run(event: RaceEvent, rate: Variant, uneven := 0.0, first := 0.16, at_action := Callable()) -> Dictionary:
	var next := first
	var count := 0
	var runner: RaceRunner = event._runners[1]
	while not runner.done and event.clock_s < 300.0:
		if event.clock_s + STEP >= next:
			event.press(1, &"step_left" if count % 2 == 0 else &"step_right", next)
			count += 1
			var now: float = rate.call(runner.distance) if rate is Callable else rate
			next += (1.0 + (uneven if count % 2 == 0 else -uneven)) / now
		if at_action.is_valid():
			at_action.call(event, runner)
		event.advance(STEP)
	return {"mark": runner.mark, "status": runner.status, "energy": runner.energy, "runner": runner}
