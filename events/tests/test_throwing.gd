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


## Smooths between two states as net/ does: numbers in both are blended, and the rest is taken from the earlier one.
static func blend(a: Dictionary, b: Dictionary, share: float) -> Dictionary:
	var out := a.duplicate()
	for key: String in a:
		if b.has(key) and (a[key] is float or a[key] is Vector3):
			out[key] = lerp(a[key], b[key], share)
	return out


## One computer throws, another draws it from states sent 20 times a second, a third of them lost, shown a little late.
func test_other_computers_see_the_same() -> String:
	for id: String in events():
		var here := make(id, field(3))
		var there := make(id, field(3, "remote") + [{"id": 2, "name": "B", "lane": 2, "kind": "local"}])
		var post := []
		var attempts := []
		var rng := RandomNumberGenerator.new()
		rng.seed = 4
		var told := [0]
		var largest := [0]
		var flights := {}
		here.attempt_ended.connect(func(who: int, attempt: Dictionary) -> void:
			if who == 1:
				attempts.append([here.clock_s + 0.15, attempt]))
		there.moment.connect(func(_what: StringName, data: Dictionary) -> void:
			if data.get("id") == 1:
				told[0] += 1)
		there.attempt_ended.connect(func(who: int, _attempt: Dictionary) -> void:
			if who == 1:
				told[0] += 1)
		var step := 0
		while step < 120 * 240 and (here.results().size() < 4 or there._throwers[1].tries.size() < 3 or there._throwers[2].tries.size() < 3):
			here.autoplay(1, 0.7)
			there.autoplay(2, 0.6)
			here.advance(1.0 / 120.0)
			if step % 6 == 0 and rng.randf() > 0.33:
				var state := here.entrant_state(1)
				largest[0] = maxi(largest[0], var_to_bytes(state).size())
				post.append([here.clock_s, bytes_to_var(var_to_bytes(state))])
			var now := here.clock_s - 0.15
			while post.size() > 2 and post[1][0] <= now:
				post.pop_front()
			if post.size() > 1 and post[0][0] <= now:
				there.apply_entrant_state(1, blend(post[0][1], post[1][1], inverse_lerp(post[0][0], post[1][0], now)), now)
			while not attempts.is_empty() and attempts[0][0] <= here.clock_s:
				there.apply_attempt(1, attempts.pop_front()[1])
			there.advance(1.0 / 120.0)
			var remote: Thrower = there._throwers[1]
			if not remote.flight.is_empty():
				flights[remote.attempt] = remote.flight.land
				var made: Thrower = here._throwers[1]
				if made.attempt == remote.attempt and (made.flight.land as Vector3).distance_to(remote.flight.land) > 0.05:
					return "%s: the throw lands %.2f m away on the other computer" % [id, made.flight.land.distance_to(remote.flight.land)]
			step += 1
		var a: Array = here._throwers[1].tries
		var b: Array = there._throwers[1].tries
		here.queue_free()
		there.queue_free()
		for i in 3:
			if b.size() < 3 or a[i].mark != b[i].mark or a[i].status != b[i].status:
				return "%s: %s here, %s there" % [id, a, b]
		if flights.size() != 3:
			return "%s: %d of 3 throws were seen" % [id, flights.size()]
		if told[0] != 0:
			return "%s tells of another computer's throws itself" % id
		if largest[0] > 200:
			return "%s sends %d bytes" % [id, largest[0]]
	return ""


## Someone who left after two throws comes back and has one left.
func test_coming_back() -> String:
	for id: String in events():
		for made in [2, 3]:
			for late: bool in [false, true]:
				var event := make(id, field(5))
				if late:
					while event.clock_s < 1.0:
						event.advance(1.0 / 120.0)
				for i in made:
					event.apply_attempt(1, {"mark": 10.0 + i, "status": "ok", "attempt": i + 1})
				while event.results().size() < 6 and event.clock_s < 100.0:
					event.autoplay(1, 0.0)
					event.advance(1.0 / 120.0)
				var tries: Array = event._throwers[1].tries
				var done := event.results().size()
				event.queue_free()
				if tries.size() != 3 or done != 6 or tries[1].mark != 11.0:
					return "%s after %d: %s, %d finished" % [id, made, tries, done]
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


## Plays one attempt by hand: presses is a list of [seconds, action, down], timed from the first key.
static func attempt_by_hand(id: String, presses: Array) -> Dictionary:
	var event := make(id, field(0))
	var out := {}
	event.attempt_ended.connect(func(_who: int, attempt: Dictionary) -> void:
		if out.is_empty():
			out.merge(attempt))
	var waiting := presses.duplicate()
	while event.clock_s < 14.0 and out.is_empty():
		while not waiting.is_empty() and event.clock_s >= 1.0 + waiting[0][0]:
			var next: Array = waiting.pop_front()
			if next[2]:
				event.press(1, next[1], 1.0 + next[0])
			else:
				event.release(1, next[1], 1.0 + next[0])
		event.advance(1.0 / 120.0)
	event.queue_free()
	return out


static func turn(release_at: float, held := Discus.BEST_HOLD_S, rate := 1.0) -> Dictionary:
	var keys := [[0.0, &"step_left", true]]
	for i in Discus.STEPS.size():
		keys.append([Discus.STEPS[i] * rate, &"step_right" if i % 2 == 0 else &"step_left", true])
	keys.append([release_at - held, &"action", true])
	keys.append([release_at, &"action", false])
	return attempt_by_hand("discus", keys)


func test_discus_direction_and_steps() -> String:
	var clean := turn(Discus.BEST_AT_S)
	var late := turn(Discus.BEST_AT_S + 0.08)
	var wide := turn(Discus.BEST_AT_S + 0.18)
	var net := turn(Discus.BEST_AT_S - 0.35)
	var never := turn(Discus.TOO_LATE_S + 0.2)
	var flat := turn(Discus.BEST_AT_S, 0.05)
	var rushed := turn(Discus.BEST_AT_S, Discus.BEST_HOLD_S, 0.85)
	if clean.get("status") != "ok" or late.get("status") != "ok" or late.mark >= clean.mark or late.side > -4.0:
		return "a clean throw gives %s and a late one %s" % [clean, late]
	var pad := turn(Discus.BEST_AT_S + 0.04)          # a pad's lag costs only what the longer lift does
	if pad.side != clean.side or pad.mark < clean.mark * 0.97:
		return "clean %s, 0.04 s late %s" % [clean, pad]
	if wide.get("why") != "sector" or net.get("why") != "cage" or never.get("why") != "step":
		return "wide %s, early %s, never %s" % [wide, net, never]
	if flat.mark > clean.mark * 0.8 or rushed.mark > clean.mark * 0.9:
		return "clean %.1f, flat %.1f, rushed %.1f" % [clean.mark, flat.mark, rushed.mark]
	# Hammering the keys must not pay.
	var keys := []
	for i in 40:
		keys.append([i * 0.06, &"step_left" if i % 2 else &"step_right", true])
	keys.append_array([[2.4, &"action", true], [Discus.BEST_AT_S, &"action", false]])
	var hammered := attempt_by_hand("discus", keys)
	return "" if hammered.mark < clean.mark * 0.8 else "hammering gives %.1f against %.1f" % [hammered.mark, clean.mark]


## A foot over the line is forgiven for as long as a pad may lag, and measured from the line.
func test_javelin_line_forgives_a_late_pad() -> String:
	var event := make("javelin", field(0))
	var out := {}
	event.attempt_ended.connect(func(_who: int, attempt: Dictionary) -> void: out.merge(attempt))
	while event.clock_s < 20.0 and out.is_empty():
		var me := event._mine
		if me.phase in [&"ready", &"build"] and me.way < 26.0:
			event._auto_taps(me, 8.0)
		elif me.phase == &"build":
			event.press(1, &"action", event.clock_s)
		elif me.phase == &"go" and me.way >= Javelin.START_M:
			event.release(1, &"action", event.clock_s)
		event.advance(1.0 / 120.0)
	event.queue_free()
	return "" if out.get("status") == "ok" else str(out)


func test_javelin_line_and_angle() -> String:
	var tried := {}
	for hold: float in [0.05, 0.35, 0.8, 9.0]:
		var event := make("javelin", field(0))
		var out := {}
		event.attempt_ended.connect(func(_who: int, attempt: Dictionary) -> void:
			if out.is_empty():
				out.merge(attempt))
		while event.clock_s < 20.0 and out.is_empty():
			var me := event._mine
			if me.phase in [&"ready", &"build"] and me.way < 20.0:
				event._auto_taps(me, 8.0)
			elif me.phase == &"build":
				event.press(1, &"action", event.clock_s)
			elif me.phase == &"go" and me.t >= hold:
				event.release(1, &"action", event.clock_s)
			event.advance(1.0 / 120.0)
		event.queue_free()
		tried[hold] = out
	if tried[9.0].get("why") != "line":
		return "running on gives %s" % tried[9.0]
	return "" if tried[0.35].mark > tried[0.05].mark * 1.15 and tried[0.35].mark > tried[0.8].mark * 1.1 else str(tried)
