extends SceneTree
## Prints the balance of the whole decathlon. Each event can run on its own, side by side with the others:
##   godot --headless --script res://events/tests/balance_report.gd -- --level=beginner --event=100m --seeds=8 --out=/tmp/balance_beginner_100m.json
## and then, with every event's file there:
##   godot --headless --script res://events/tests/balance_report.gd -- --level=beginner --read=/tmp/balance_beginner_


func _initialize() -> void:
	await process_frame
	var told := {"seeds": "8", "level": "normal"}
	for arg in OS.get_cmdline_user_args():
		told[arg.get_slice("=", 0).trim_prefix("--")] = arg.get_slice("=", 1)
	var sim: GDScript = load("res://events/tests/balance_sim.gd")   # not earlier: it needs the autoloads
	if told.has("event"):
		var out := {}
		for player: String in sim.PLAYERS:
			out[player] = []
			for s in int(told.seeds):
				out[player].append(sim.play(told.event, sim.PLAYERS[player], s + 1, told.level))
		FileAccess.open(told.out, FileAccess.WRITE).store_string(JSON.stringify(out))
	else:
		_report(sim, told.read, told.level)
	quit()


func _report(sim: GDScript, path: String, level: String) -> void:
	var played := {}
	for id in Scoring.ORDER:
		played[id] = JSON.parse_string(FileAccess.get_file_as_string("%s%s.json" % [path, id]))
	var seeds: int = played["100m"].usual.size()
	print("Points, with the average mark. Rivals: lower quarter, middle, upper quarter and best of all 20.")
	for id in Scoring.ORDER:
		var line := id.rpad(13)
		for player: String in sim.PLAYERS:
			var points := 0.0
			var mark := 0.0
			for one: Dictionary in played[id][player]:
				points += one.points / seeds
				mark += one.mark / seeds
			line += ("%s %d (%.2f)" % [player, points, mark]).rpad(27)
		var all := []
		for s in seeds:
			for rival: Dictionary in Rivals.all():
				all.append(sim.rival_points(rival, id, s + 1, level))
		all.sort()
		line += "  %s %d %d %d %d" % [level, all[all.size() / 4], all[all.size() / 2], all[all.size() * 3 / 4], all[-1]]
		print(line)
	for rivals in [7, 20]:
		for player: String in sim.PLAYERS:
			var places := []
			var sums := [0.0, 0.0, 0.0]
			for s in seeds:
				var points := {}
				for id in Scoring.ORDER:
					points[id] = int(played[id][player][s].points)
				var row: Dictionary = sim.table(points, s + 1, level, rivals)
				places.append(row.place)
				sums[0] += float(row.total) / seeds
				sums[1] += float(row.middle) / seeds
				sums[2] += float(row.best) / seeds
			print("%d rivals, %s, %s: places %s, total %d, rivals' middle %d, best %d" % [rivals, level.rpad(6), player.rpad(12), places, sums[0], sums[1], sums[2]])
