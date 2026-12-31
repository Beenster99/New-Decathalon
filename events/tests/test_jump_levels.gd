extends RefCounted
## A first-time player at each level: slow, uneven taps, and every press a good deal early or late.

const Shared := preload("res://events/tests/test_long_jump.gd")


## taps a second, how uneven they are, and by how many seconds the presses miss.
class Novice:
	var taps := 3.0
	var wobble := 0.25
	var off := 0.15
	var forgets := false
	var next := 0.0
	var steps := 0
	var luck := RandomNumberGenerator.new()
	var _down_at := -1.0
	var _was := Jumper.Phase.REST
	var _miss := 0.0
	var _done := false

	func play(event: JumpEvent, j: Jumper) -> void:
		var now := event.clock_s
		if j.phase != _was:
			_was = j.phase
			_done = false
			_miss = off * (1.0 if luck.randf() < 0.5 else -1.0)
			if j.phase == Jumper.Phase.READY:
				next = now + 0.5
				_down_at = -1.0
		match j.phase:
			Jumper.Phase.CHOOSE:
				if now - j.phase_at > 1.0:
					event.press(j.id, &"action", now)
					event.release(j.id, &"action", now)
			Jumper.Phase.READY, Jumper.Phase.RUN:
				if now >= next:
					steps += 1
					event.press(j.id, &"step_left" if steps % 2 else &"step_right", now)
					next = now + 1.0 / taps * (1.0 + luck.randf_range(-wobble, wobble))
				if j.phase != Jumper.Phase.RUN or forgets:
					return
				var turning := event is HighJump and j.turn_d < 0.0
				if turning and j.ease.curve:
					return
				var spot := HighJump.TURN_AT if turning else event.ideal_toe(j)
				if not _done and j.drive.distance >= spot + _miss * j.drive.speed:
					event.press(j.id, &"action", now)
					if turning:
						event.release(j.id, &"action", now)
						_miss = off * (1.0 if luck.randf() < 0.5 else -1.0)
					else:
						_done = true
						_down_at = now
			Jumper.Phase.PLANT:
				if _down_at < 0.0 and j.slept and not forgets and now - j.plant_at >= off - 0.05:
					event.press(j.id, &"action", now)
					_down_at = now
				if _down_at >= 0.0 and j.held and (now - j.plant_at) * j.ease.pace >= event.hold_ideal() + _miss * j.ease.pace:
					event.release(j.id, &"action", now)
			Jumper.Phase.AIR:
				if j.second < 0.0 and not forgets and not _done and (now - j.plant_at) * j.ease.pace >= event.second_ideal(j) + _miss * j.ease.pace:
					_done = true
					event.press(j.id, &"action", now)
					event.release(j.id, &"action", now)


static func contest(script: GDScript, level: String, the_seed: int, change := {}) -> Dictionary:
	var event: JumpEvent = script.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(event)
	event.setup([{"id": 1, "name": "A", "lane": 1, "kind": "local", "level": level}], {"seed": the_seed})
	event.start_at(-0.5)
	var hands := Novice.new()
	hands.luck.seed = the_seed
	for key: String in change:
		hands.set(key, change[key])
	var j: Jumper = event.jumpers[1]
	while event.results().is_empty() and event.clock_s < 900.0:
		hands.play(event, j)
		event.advance(1.0 / 120.0)
	var out := {"marks": j.marks.duplicate(), "best": j.best(), "clock": event.clock_s}
	event.queue_free()
	return out


static func report(script: GDScript, named: String) -> Dictionary:
	var out := {}
	for level: String in Levels.ALL:
		var best := 0.0
		var fouls := 0
		var lines := 0
		var least := INF
		var clock := 0.0
		for s in 4:
			var got := contest(script, level, s + 1)
			best += got.best / 4.0
			least = minf(least, got.best)
			clock = maxf(clock, got.clock)
			lines += got.marks.size()
			fouls += got.marks.filter(func(m: Dictionary) -> bool: return m.status != SportEvent.OK).size()
		out[level] = {"best": best, "least": least, "fouls": fouls, "clock": clock}
		print("  %s, a novice at %s: %.2f m, worst %.2f, %d of %d failed, %.0f s" % [named, level, best, least, fouls, lines, clock])
	return out


func test_a_novice_long_jumps() -> String:
	var got := report(LongJump, "long jump")
	return "" if got.beginner.fouls == 0 and got.beginner.least > 4.5 and got.beginner.best > got.easy.best and got.easy.best > got.normal.best else str(got)


func test_a_novice_high_jumps() -> String:
	var got := report(HighJump, "high jump")
	return "" if got.beginner.least >= 1.6 and got.beginner.clock < 240.0 and got.beginner.best > got.easy.best and got.easy.best > got.normal.best else str(got)


func test_a_novice_vaults() -> String:
	var got := report(PoleVault, "pole vault")
	return "" if got.beginner.least >= 3.2 and got.beginner.clock < 300.0 and got.beginner.best > got.easy.best and got.easy.best > got.normal.best else str(got)


## Somebody who only taps still gets over the sand and sees what was missing.
func test_a_beginner_who_never_presses_still_jumps() -> String:
	var got := contest(LongJump, "beginner", 1, {"forgets": true})
	var plain := contest(LongJump, "beginner", 1)
	return "" if got.marks.size() == 3 and got.best > 2.0 and got.best < plain.best - 0.4 else "%s against %s" % [got, plain]
