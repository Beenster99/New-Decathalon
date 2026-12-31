extends Node
## Pictures of every screen, for looking at: xvfb-run -a godot --windowed --resolution 1920x1080 --audio-driver Dummy
## res://ui/tests/gallery.tscn -- <folder> [names]. Online screens are filled with invented players.

var _folder := ""
var _wanted: PackedStringArray
var _game: Node
var _screens: Node
var _net: Node


func _ready() -> void:
	var root := get_tree().root
	await get_tree().process_frame
	var args := OS.get_cmdline_user_args()
	_folder = args[0]
	_wanted = args.slice(1)
	_net = root.get_node("Net")
	_game = load("res://core/game.tscn").instantiate()
	root.add_child(_game)
	_screens = _game._screens
	_screens.plan.seed = 7
	await _take("title")
	_screens.solo = true
	_screens.plan.rivals = 12
	await _page("setup")
	_screens.plan.rivals = 0
	await _page("setup", "setup_alone")
	await _page("options")
	Pads.now.kind = "xbox"
	await _page("controls")
	if "controls" in _wanted or _wanted.is_empty():
		_screens.page()._ask(_screens.page()._cells[["action", 1]])
		await _take("controls_ask")
	await _page("help")
	await _page("credits")
	if "saved" in _wanted:
		_net.host_session({"solo": true})
		_net.start_contest({"rivals": 7, "seed": 4})
		_net.contest.add_results("100m", [{"id": 1, "mark": 11.0, "status": "ok", "points": 861}])
		_net._save_contest()
		_net.leave_session()
		await _page("saved")
		_net.forget_contest(_net.saved_contests()[0].file)
	Records.offer("100m", 10.87, "beginner")
	Records.offer("pole_vault", 4.9, "beginner")
	Records.offer("total/Day one", 4212.0, "beginner")
	await _page("practice")
	if _wanted.is_empty() or "tried" in _wanted:
		_net.host_session({"solo": true})
		_net.start_contest({"rivals": 0, "seed": 4, "events": ["pole_vault"]})
		_net.contest.add_results("pole_vault", [{"id": 1, "mark": 5.0, "status": "ok", "points": 910}])
		_screens.news = Records.take(_net.contest, "pole_vault", 1, "beginner", "beginner")
		_screens.coach_tries = [[2.8, "ok", Coach.GOOD_TRY], [4.6, "ok", Coach.FAULTS.push[0]], [5.0, "ok", Coach.MISSED.push], [5.2, "foul", Coach.FAULTS.plant[0]],
			[5.2, "foul", "3 cm short. A faster run-up carries you higher"], [5.2, "foul", Coach.FAULTS.lift[1]]].map(func(t: Array) -> Dictionary: return {"mark": t[0], "status": t[1], "tip": t[2]})
		await _page("tried")
		_net.leave_session()
	await _page("join")
	for sheet: Array in [["nation_sheet", "xbox"], ["name_sheet", "playstation"], ["code_sheet", "nintendo"], ["help_xbox", "xbox"], ["help_playstation", "playstation"]]:
		if _wanted.is_empty() or sheet[0] in _wanted:
			_screens.show_page("help" if sheet[0].begins_with("help") else "join")
			Pads.now.kind = sheet[1]
			match sheet[0]:
				"nation_sheet":
					_screens.page().open(NationPicker.new("GBR", func(_i: int) -> void: pass))
				"name_sheet":
					_screens.page().open(LetterGrid.for_name("Jo", 16, func(_t: String) -> void: pass))
				"code_sheet":
					_screens.page().open(LetterGrid.for_code("ABCDE-23", func(_t: String) -> void: pass))
				_:
					_screens.page()._show("high_jump")
			await _take(sheet[0])
	Pads.now.kind = "keyboard"
	await _page("check")
	_screens.page().show_report({"running": false, "verdict": "You can join friends. Hosting may need a change on your router.", "rows": [
		{"name": "Game traffic", "state": "good", "text": "Game traffic gets out and answers come back."},
		{"name": "Introductions", "state": "fair", "text": "The service that introduces friends answered in 5.1 seconds.", "fix": "Joining may take a little longer. Nothing to do."},
		{"name": "Router", "state": "poor", "text": "Your router did not open the game's port by itself.", "fix": "Let a friend host, or open UDP port 24652 on the router."}]})
	await _take("check_report")

	# Eight players, some with awkward names.
	var seats := []
	var people := ["Host Player", "Åke Ødegård", "WWWWWWWWWWWWWWWW", "Jo", "Friend Four", "Maximilian Longo", "Z", "Ola"]
	for i in 8:
		seats.append({"id": i + 1, "name": people[i], "lane": i + 1, "country": ["GBR", "SWE", "USA", "KEN", "", "ARG", "JPN", "POL"][i], "is_local": i == 0, "is_host": i == 0, "connected": i != 4, "ready": i % 3 != 1, "ping_ms": 0 if i == 0 else 23 * i})
	_net._roster = seats.slice(0, 5)
	_net._state = "lobby"
	_screens.solo = false
	_screens.plan.rivals = 20
	_screens.plan.events = ["100m"]
	await _page("lobby")

	# A race with a full track, stopped part way.
	_screens.solo = true
	_net._roster = []
	_net._state = "offline"
	_screens.plan.rivals = 7
	_screens.start_contest()
	await _wait(2.0)
	await _take("marks")
	var event: SportEvent = _game._event
	while event != null and event.clock_s < 6.0:
		event.autoplay(1)
		event.advance(1.0 / 120.0)
	await _take("race")
	var hud: CanvasLayer = _screens.hud
	_game.set_physics_process(false)
	hud.show_event({"title": "7.42 m", "hint": "Hold {action}, and let go in the green", "attempt": 2, "attempts": 3, "height": 2.05, "watching": "Tobenna Adikwere",
		"marks": [{"mark": 7.42, "status": "ok"}, {"mark": 0.0, "status": "foul"}],
		"meters": [{"id": "speed", "value": 0.82}, {"id": "angle", "value": 0.44, "good_from": 0.4, "good_to": 0.55, "text": "Angle 22°"}]})
	await _take("field")
	await _page("pause")
	await _page("help", "help_pause")
	_net.leave_session()

	# Results: one event, then a whole decathlon between 8 players and 20 rivals.
	_net._roster = seats.slice(0, 1)
	_net._state = "lobby"
	for many: int in [7, 20]:
		if many == 20:
			_net._roster = seats
		var players := seats.slice(0, _net._roster.size()).map(func(seat: Dictionary) -> Dictionary:
			return {"id": seat.id, "name": seat.name, "country": seat.country, "kind": "local" if seat.is_local else "remote", "away": false})
		_net.contest = Contest.create(players, many, 4, "normal", PackedStringArray(["100m"] if many == 7 else Scoring.ORDER))
		var contest: Contest = _net.contest
		_screens.names = Screens.names_from(contest.entrants())
		var events := ["100m"] if many == 7 else Array(Scoring.ORDER)
		for event_id: String in events:
			var results := []
			for player: Dictionary in contest.players:
				var bad: bool = player.id == 3 and event_id == "100m"
				var mark := Scoring.rounded(event_id, lerpf(Rivals.RANGE[event_id][0], Rivals.RANGE[event_id][1], fposmod(player.id * 0.37 + 0.2, 1.0)))
				results.append({"id": player.id, "mark": mark, "status": "foul" if bad else "ok", "points": 0 if bad else Scoring.points(event_id, mark)})
			contest.add_results(event_id, results)
			if event_id == "100m":
				_screens.news = Records.take(contest, event_id, 1, "beginner", "beginner")
			if many == 20 and event_id == "100m":
				_screens.solo = false
				await _page("results", "results_28")
		if many == 20 and (_wanted.is_empty() or "ceremony" in _wanted or "ceremony_early" in _wanted):
			_screens.show_page("ceremony")
			_screens.podium.clock = 2.0
			await _take("ceremony_early")
			_screens.podium.clock = 7.6
			await _take("ceremony")
		_screens.news = Records.take(contest, events[-1], 1, "beginner", "beginner")
		await _page("results", "results_solo" if many == 7 else "final_28")
	get_tree().quit()


func _page(page: String, picture := "") -> void:
	picture = page if picture == "" else picture
	if _wanted.is_empty() or picture in _wanted or page == "check":
		_screens.show_page(page)
		await _take(picture)


func _take(picture: String) -> void:
	if not _wanted.is_empty() and picture not in _wanted:
		return
	await _wait(0.35)
	for i in 3:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg(_folder.path_join(picture + ".jpg"), 0.9)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout
	await get_tree().process_frame
	await get_tree().process_frame
