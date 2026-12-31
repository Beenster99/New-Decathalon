extends RefCounted
## Guards the balance of the whole decathlon. The limits are wide: they catch a change that upsets it, not every bit of
## tuning. When it fails, events/tests/balance_report.gd shows all the numbers.

const SEEDS := 2
const CONTESTS := 40


## Who should have a contest of it at each level: somewhere in the middle of eight, better or worse from day to day.
const MEANT_FOR := {"beginner": "novice", "easy": "new", "normal": "weak", "hard": "usual"}


## Each level's player does every event; then the average points meet that level's rivals in many contests.
func test_each_level_is_a_contest() -> String:
	for level: String in MEANT_FOR:
		var points := _points(MEANT_FOR[level], level)
		if points.has("stuck"):
			return "at %s somebody never finishes %s" % [level, points.stuck]
		var got := _places(points, level)
		print("  %s, for a %s player: average place %.1f of 8" % [level, MEANT_FOR[level], got[0]])
		if got[0] < 1.15 or got[0] > 7.4:
			return "at %s a %s player comes %.1f of 8 on average" % [level, MEANT_FOR[level], got[0]]
		# No event may decide the total.
		for id in Scoring.ORDER:
			var off: int = points[id] - _middle(id, level)
			if absi(off) > 380:
				return "%s at %s: a %s player scores %d, %d from the middle rival" % [id, level, MEANT_FOR[level], points[id], off]
	return ""


func test_skill_pays() -> String:
	var good := _points("good", "hard")
	var weak := _points("weak", "hard")
	for id in Scoring.ORDER:
		var span: int = good[id] - weak[id]
		if span < 100 or span > 560:
			return "%s: a good player scores %d more than a weak one" % [id, span]
	var wins: float = _places(good, "hard")[1]
	return "" if wins > 0.5 else "a good player wins only %d%% at hard" % (wins * 100.0)


## Average points of each event, or {stuck: the event}.
static func _points(player: String, level: String) -> Dictionary:
	var out := {}
	for id in Scoring.ORDER:
		var sum := 0
		for s in SEEDS:
			var one := BalanceSim.play(id, BalanceSim.PLAYERS[player], s + 1, level)
			if one.status == "stuck":
				return {"stuck": id}
			sum += one.points
		out[id] = sum / SEEDS
	return out


static func _middle(event_id: String, level: String) -> int:
	var all := []
	for s in SEEDS * 2:
		for rival: Dictionary in Rivals.all():
			all.append(BalanceSim.rival_points(rival, event_id, s + 1, level))
	all.sort()
	return all[all.size() / 2]


## [average place, share of wins, share of last places]
static func _places(points: Dictionary, level: String) -> Array:
	var out := [0.0, 0.0, 0.0]
	for s in CONTESTS:
		var place: int = BalanceSim.table(points, s + 1, level, 7).place
		out[0] += float(place) / CONTESTS
		out[1] += 1.0 / CONTESTS if place == 1 else 0.0
		out[2] += 1.0 / CONTESTS if place == 8 else 0.0
	return out


## Someone who will finish level with a rival should run near them all the way, and not alone behind until the end.
func test_rivals_run_beside_an_equal_player() -> String:
	for event: RaceEvent in [Sprint100m.new(), Hurdles110m.new(), Run400m.new()]:
		RaceSim.open(event)
		var covered := []
		while event.results().is_empty():
			event.autoplay(1, 0.7)
			event.advance(RaceSim.STEP)
			covered.append([event.race_clock(), event._runners[1].distance])
		var mark: float = event.results()[0].mark
		for share: float in [0.15, 0.3, 0.5]:
			var now: Array = covered[covered.bsearch_custom(mark * share, func(a: Array, t: float) -> bool: return a[0] < t)]
			var gap := 0.0
			for s in 20:
				gap += (RivalPace.new(event.event_id(), event.length_m, mark, s * 31 + 1).distance_at(now[0]) - now[1]) / 20.0
			if absf(gap) > event.length_m * 0.015 + 0.5:
				return "%s: after %d%% of the time equal rivals are %.1f m ahead" % [event.event_id(), share * 100.0, gap]
		event.queue_free()
	return ""
