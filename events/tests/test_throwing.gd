extends RefCounted

const FILES := {"shot_put": "shot", "discus": "discus", "javelin": "javelin"}
## The marks wanted from a poor, a fair and a faultless player.
const WANTED := {"shot_put": [9.0, 13.5, 17.0, 19.5], "discus": [20.0, 38.0, 52.0, 62.0], "javelin": [30.0, 50.0, 70.0, 85.0]}


static func events() -> Array:
	return FILES.keys().filter(func(id: String) -> bool: return ResourceLoader.exists("res://events/throwing/%s.gd" % id))


static func make(id: String, entrants: Array, options := {}) -> ThrowEvent:
	var event: ThrowEvent = load("res://events/throwing/%s.gd" % id).new()
	(Engine.get_main_loop() as SceneTree).root.add_child(event)
	event.setup(entrants, options)
	event.start_at(-0.5)
	return event


static func field(rivals: int, kind := "local") -> Array:
	var out := [{"id": 1, "name": "A", "lane": 1, "kind": kind}]
	for rival: Dictionary in Rivals.pick(rivals, 3):
		out.append({"id": rival.id, "name": rival.name, "lane": 1, "kind": "rival", "rival": rival})
	return out


static func play(id: String, skill: float, rivals := 0, contest_seed := 1) -> Array:
	var event := make(id, field(rivals), {"seed": contest_seed})
	while event.results().size() < event.entrants.size() and event.clock_s < 300.0:
		event.autoplay(1, skill)
		event.advance(1.0 / 120.0)
	var out := event.results()
	event.queue_free()
	return out


func test_marks_follow_skill() -> String:
	for id: String in events():
		var marks := []
		for skill: float in [0.1, 0.6, 1.0]:
			var total := 0.0
			for s in 4:
				total += play(id, skill, 0, s)[0].mark / 4.0
			marks.append(total)
		print("  %s: poor %.2f, fair %.2f, faultless %.2f" % [id, marks[0], marks[1], marks[2]])
		var w: Array = WANTED[id]
		if marks[0] > w[1] or marks[1] < w[0] or marks[1] > w[2] or marks[2] < w[2] or marks[2] > w[3] or marks[0] > marks[1] * 0.93:
			return "%s gives %s" % [id, marks]
	return ""


func test_flight_reaches_the_mark_asked_for() -> String:
	for id: String in events():
		var event := make(id, field(0))
		for mark: float in [Rivals.RANGE[id][0] * 0.8, Rivals.RANGE[id][0], Rivals.RANGE[id][1] * 1.05]:
			var from := Vector3(0.2, 2.0, -0.8)
			var speed := ThrowFlight.speed_for(id, mark, event._usual_lift(), 5.0, from, event.ground)
			var land: Vector3 = ThrowFlight.fly(id, speed, event._usual_lift(), 5.0, from).land
			if absf(event.ground.measure(land) - mark) > 0.02:
				return "%s asked for %.2f and got %.2f" % [id, mark, event.ground.measure(land)]
			# The stadium measures the same.
			var place := event.to_global(land)
			if absf(TrackPlan.throw_mark(StringName(FILES[id]), place) - mark) > 0.02 or not TrackPlan.in_sector(StringName(FILES[id]), place):
				return "%s: the stadium measures %.2f, not %.2f" % [id, TrackPlan.throw_mark(StringName(FILES[id]), place), mark]
		event.queue_free()
	return ""


func test_sector_lines_agree_with_the_stadium() -> String:
	for id: String in events():
		var event := make(id, field(0))
		for side: float in [-1.02, -0.98, 0.98, 1.02]:
			var land := event.ground.spot(30.0, side * event.ground.half_angle)
			if event.ground.is_inside(land) != TrackPlan.in_sector(StringName(FILES[id]), event.to_global(land)):
				return "%s differs at %.2f of the half angle" % [id, side]
		event.queue_free()
	return ""


func test_everyone_finishes_and_rivals_repeat() -> String:
	for id: String in events():
		var one := play(id, 0.7, 20)
		var two := play(id, 0.2, 20)
		if one.size() != 21 or two.size() != 21:
			return "%s ended with %d and %d of 21" % [id, one.size(), two.size()]
		var marks := {}
		for row: Dictionary in one:
			marks[row.id] = row.mark
		for row: Dictionary in two:
			if row.id != 1 and (marks[row.id] != row.mark or row.mark <= 0.0):
				return "%s: rival %d has %.2f and %.2f" % [id, row.id, marks[row.id], row.mark]
	return ""


func test_doing_nothing_runs_out_of_time() -> String:
	for id: String in events():
		var event := make(id, field(2))
		while event.results().size() < 3 and event.clock_s < 200.0:
			event.advance(1.0 / 120.0)
		var mine := event.results().filter(func(r: Dictionary) -> bool: return r.id == 1)
		event.queue_free()
		if mine.is_empty() or mine[0].status != SportEvent.FOUL or mine[0].points != 0 or event.clock_s > 150.0:
			return "%s: %s after %.0f s" % [id, mine, event.clock_s]
	return ""


## One computer throws, another draws it from states that come 20 times a second, late, and with a third of them lost.
func test_other_computers_see_the_same() -> String:
	for id: String in events():
		var here := make(id, field(3))
		var there := make(id, field(3, "remote") + [{"id": 2, "name": "B", "lane": 2, "kind": "local"}])
		var post := []
		var rng := RandomNumberGenerator.new()
		rng.seed = 4
		var seen := {"release": 0}
		there.moment.connect(func(what: StringName, data: Dictionary) -> void:
			if data.get("id") == 1 and what == &"release":
				seen.release += 1)
		var step := 0
		while step < 120 * 240 and (here.results().size() < 4 or there.results().size() < 5):
			here.autoplay(1, 0.7)
			there.autoplay(2, 0.6)
			here.advance(1.0 / 120.0)
			there.advance(1.0 / 120.0)
			if step % 6 == 0 and rng.randf() > 0.33:
				post.append([step + 14, bytes_to_var(var_to_bytes(here.entrant_state(1))), here.clock_s])
			while not post.is_empty() and post[0][0] <= step:
				var letter: Array = post.pop_front()
				there.apply_entrant_state(1, letter[1], letter[2])
			step += 1
		var a := here.results().filter(func(r: Dictionary) -> bool: return r.id == 1)
		var b := there.results().filter(func(r: Dictionary) -> bool: return r.id == 1)
		var largest := var_to_bytes(here.entrant_state(1)).size()
		here.queue_free()
		there.queue_free()
		if a.is_empty() or b.is_empty() or a[0].mark != b[0].mark or a[0].status != b[0].status:
			return "%s: %s here, %s there" % [id, a, b]
		if seen.release != 3:
			return "%s: %d releases of 3 were seen" % [id, seen.release]
		if largest > 500:
			return "%s sends %d bytes" % [id, largest]
	return ""


func test_shot_release_matters() -> String:
	var best := ShotPut.speed_for(0.9, ShotPut.BEST_AT_S)
	if ShotPut.speed_for(0.9, 0.5) > best * 0.8 or ShotPut.speed_for(0.4, ShotPut.BEST_AT_S) > best * 0.85:
		return "timing or power hardly matters"
	# Holding on too long steps out.
	var event := make("shot_put", field(0))
	var why := [""]
	event.moment.connect(func(what: StringName, data: Dictionary) -> void:
		if what == &"foul":
			why[0] = data.why)
	while event.clock_s < 6.0 and why[0] == "":
		if event._mine.phase == &"build" and event._mine.t > 2.0:
			event.press(1, &"action", event.clock_s)
		elif event._mine.phase != &"go":
			event.autoplay(1, 1.0)
		event.advance(1.0 / 120.0)
	event.queue_free()
	return "" if why[0] == "step" else "holding on gave '%s'" % why[0]
