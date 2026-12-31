class_name BalanceSim
extends RefCounted
## Whole decathlons without a screen: a player of a given skill does every event by autoplay, and the points are compared
## with those of the rivals. test_balance.gd guards the result; events/tests/balance_report.gd prints all of it.

const STEP := 1.0 / 120.0
## What autoplay's skill stands for: someone with a pad for the first time (3 taps a second, ragged, presses 0.18 s off), a beginner, someone who has played an evening, a practised player, and one who hardly errs.
const PLAYERS := {"novice": -0.5, "new": 0.0, "weak": 0.3, "usual": 0.6, "good": 0.8, "near perfect": 0.95}


## The player's result, alone in the event because rivals' marks don't depend on them.
static func play(event_id: String, skill: float, contest_seed: int, level := Levels.UNSAID) -> Dictionary:
	var game: GDScript = load("res://core/game.gd")
	var event: SportEvent = load(game.EVENTS[event_id]).new()
	(Engine.get_main_loop() as SceneTree).root.add_child(event)
	var contest := Contest.create([{"id": 1, "name": "A", "kind": "local", "look": {}, "level": level}], 0, contest_seed)
	event.setup(contest.field_for(event_id), contest.options_for(event_id))
	event.start_at(-0.5)
	while event.results().is_empty() and event.clock_s < 900.0:
		event.autoplay(1, skill)
		event.advance(STEP)
	var out: Dictionary = event.results()[0] if not event.results().is_empty() else {"id": 1, "mark": 0.0, "status": "stuck", "points": 0}
	event.queue_free()
	return out


## A rival's points, as the event would give them: the best of three where there are three tries.
static func rival_points(rival: Dictionary, event_id: String, contest_seed: int, level: String) -> int:
	var tries := 3 if event_id in ["long_jump", "shot_put", "discus", "javelin"] else 1
	var best := 0
	for attempt in range(1, tries + 1):
		best = maxi(best, Scoring.points(event_id, Scoring.rounded(event_id, Rivals.mark(rival, event_id, contest_seed, level, attempt))))
	return best


## points: event id -> the player's points. Returns {total, place, best: the best rival's total, middle: the rivals' middle total}.
static func table(points: Dictionary, contest_seed: int, level: String, rivals: int) -> Dictionary:
	var totals := []
	for rival: Dictionary in Rivals.pick(rivals, contest_seed):
		var total := 0
		for id: String in Scoring.ORDER:
			total += rival_points(rival, id, contest_seed, level)
		totals.append(total)
	totals.sort()
	var mine := 0
	for id: String in points:
		mine += points[id]
	return {"total": mine, "place": 1 + totals.filter(func(t: int) -> bool: return t > mine).size(), "best": totals[-1], "middle": totals[totals.size() / 2]}
