extends RefCounted
## Guards the balance of the whole decathlon. The limits are wide: they catch a change that upsets it, not every bit of
## tuning. When it fails, events/tests/balance_report.gd shows all the numbers.

const SEEDS := 2
const CONTESTS := 40


## Everybody plays every event; then the average points meet the rivals of many contests.
func test_places_follow_skill() -> String:
	var points := {}
	for player: String in ["weak", "usual", "good"]:
		points[player] = {}
		for id in Scoring.ORDER:
			var sum := 0
			for s in SEEDS:
				var one := BalanceSim.play(id, BalanceSim.PLAYERS[player], s + 1)
				if one.status == "stuck":
					return "a %s player never finishes %s" % [player, id]
				sum += one.points
			points[player][id] = sum / SEEDS
	var middle := {}
	for id in Scoring.ORDER:
		var all := []
		for s in SEEDS * 2:
			for rival: Dictionary in Rivals.all():
				all.append(BalanceSim.rival_points(rival, id, s + 1, "normal"))
		all.sort()
		middle[id] = all[all.size() / 2]
	var usual := _places(points.usual, "normal")
	var good := _places(points.good, "normal")
	var weak := _places(points.weak, "easy")
	print("  average place among 8: usual %.1f, good %.1f, weak at the easy level %.1f" % [usual[0], good[0], weak[0]])
	if usual[0] < 2.5 or usual[0] > 6.5:
		return "a usual player comes %.1f of 8 on average" % usual[0]
	if good[1] < 0.75:
		return "a good player wins only %d%%" % (good[1] * 100.0)
	if weak[2] > 0.75:
		return "a weak player is last in %d%% at the easy level" % (weak[2] * 100.0)
	# No event may decide the total, nor count for nothing.
	for id in Scoring.ORDER:
		var off: int = points.usual[id] - middle[id]
		var span: int = points.good[id] - points.weak[id]
		if absi(off) > 260:
			return "%s: a usual player scores %d, the middle rival %d" % [id, points.usual[id], middle[id]]
		if span < 100 or span > 560:
			return "%s: a good player scores %d more than a weak one" % [id, span]
	return ""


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
