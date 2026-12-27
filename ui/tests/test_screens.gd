extends RefCounted
## The screens without a picture: what they offer, how tables rank, and a whole solo contest driven by its buttons.


func test_offers() -> String:
	var all := Programme.offers(Array(Scoring.ORDER))
	if all.size() != 13 or all[0].name != "Decathlon" or all[1].name != "Day one":
		return "With all ten events there should be three contests and ten single events, got %s" % [all.map(func(o: Dictionary) -> String: return o.name)]
	var few := Programme.offers(["100m", "shot_put"])
	if few.size() != 3 or few[0].events != ["100m", "shot_put"]:
		return "Two events should be offered together and alone"
	return "" if Programme.offers(["100m"]).size() == 1 else "One event is one offer"


func test_words() -> String:
	var places := [1, 2, 3, 4, 11, 12, 13, 21, 22, 28].map(Look.place)
	if places != ["1st", "2nd", "3rd", "4th", "11th", "12th", "13th", "21st", "22nd", "28th"]:
		return "Places read %s" % [places]
	return "" if Look.thousands(8014) == "8,014" and Look.thousands(950) == "950" else "Thousands are wrong"


func test_equal_marks_share_a_place() -> String:
	var contest := Contest.create([{"id": 1, "name": "A", "kind": "local"}, {"id": 2, "name": "B", "kind": "remote"},
		{"id": 3, "name": "C", "kind": "remote"}, {"id": 4, "name": "D", "kind": "remote"}], 0, 1, "normal", PackedStringArray(["100m"]))
	contest.add_results("100m", [{"id": 1, "mark": 11.0, "status": "ok", "points": 861}, {"id": 2, "mark": 10.9, "status": "ok", "points": 883},
		{"id": 3, "mark": 11.0, "status": "ok", "points": 861}, {"id": 4, "mark": 0.0, "status": "foul", "points": 0}])
	var rows: Array = load("res://ui/screens/results.gd").event_rows(contest, "100m", Screens.names_from(contest.entrants()))
	var ranks := rows.map(func(r: Dictionary) -> String: return str(r.rank))
	return "" if ranks == ["1", "2", "2", ""] and rows[3].cells[0] == "False start" and rows[1].mine else "Ranks %s, last %s" % [ranks, rows[3].cells]


## Leaves a contest after one event and goes on with it from the menus, alone and then as a host.
func test_saved_contest_by_buttons() -> String:
	var usual := ContestStore.folder
	ContestStore.folder = "user://test_menu_contests"
	var screens := await _screens()
	var fault := await _go_on(screens)
	Net.leave_session()
	for save: Dictionary in Net.saved_contests():
		Net.forget_contest(save.file)
	ContestStore.folder = usual
	screens.free()
	return fault


func _go_on(screens: Screens) -> String:
	screens.solo = true
	screens.plan.rivals = 5
	screens.plan.events = ["100m", "shot_put"]
	screens.start_contest()
	Net.report_loaded()
	Net.send_result("100m", [{"id": 1, "mark": 11.0, "status": "ok", "points": 861}])
	screens.leave()
	await _press(screens, "Compete")
	await _press(screens, "Go on with a saved contest")
	if screens.page_name() != "saved":
		return "The saved contests did not open"
	await _press(screens, "2 events, 1 of 2 done")
	if Net.get_state() != "loading" or Net.contest.done.size() != 1 or Net.contest.current_event() != "shot_put":
		return "The contest did not go on with the shot put"
	screens.leave()
	await _press(screens, "Host friends")
	await _press(screens, "Go on with a saved contest")
	await _press(screens, "2 events, 1 of 2 done")
	if screens.page_name() != "lobby" or not Net.is_host() or Net.contest == null:
		return "The host did not get to the lobby with the contest"
	# Opening the game to friends would use the network, so this only looks at what is offered.
	var offered := screens.find_children("*", "Button", true, false).map(func(b: Button) -> String: return b.text)
	return "" if "Go on with the contest" in offered and "Change the contest" not in offered else "The lobby offers %s" % [offered]


func test_saved_contest_reads_well() -> String:
	var page: GDScript = load("res://ui/screens/saved.gd")
	var title: String = page.title_of({"events": 10, "events_done": 4})
	return "" if title == "Decathlon, 4 of 10 done" and page.when_text(0).contains("1970") == false and page.when_text(86400 * 40).begins_with("on ") else title


func test_settings_survive_a_bad_file() -> String:
	var path := "user://test_settings.cfg"
	var file := ConfigFile.new()
	file.set_value("audio", "crowd", 3)
	file.set_value("audio", "music", "loud")
	file.set_value("strange", "thing", 1)
	file.save(path)
	var settings: Node = load("res://ui/settings.gd").new()
	settings.load_from(path)
	var good: bool = settings.get_value("audio/crowd") == 3 and settings.get_value("audio/music") == 6 and settings.get_value("strange/thing") == null
	settings.free()
	DirAccess.remove_absolute(path)
	return "" if good else "A wrong value was taken from the file"


func test_every_page_opens() -> String:
	var screens := await _screens()
	for page: String in ["title", "setup", "help", "options", "credits", "saved", "join", "check"]:
		screens.show_page(page)
		await screens.get_tree().process_frame
		if screens.page_name() != page or screens.get_viewport().gui_get_focus_owner() == null:
			screens.free()
			return "%s opened without anything chosen" % page
	screens.free()
	return ""


## Title, set-up, two events with their results, the final table, once more, and out: with the keyboard alone.
func test_solo_contest_by_buttons() -> String:
	var screens := await _screens()
	var fault := await _play(screens)
	Net.leave_session()
	screens.free()
	return fault


func _play(screens: Screens) -> String:
	screens.open_title()
	await _press(screens, "Compete")
	if screens.page_name() != "setup":
		return "Compete led to '%s'" % screens.page_name()
	screens.plan.rivals = 9
	screens.plan.events = ["100m", "shot_put"]
	await _press(screens, "Start")
	for event_id: String in ["100m", "shot_put"]:
		if Net.get_state() != "loading" or Net.contest.current_event() != event_id:
			return "%s did not start" % event_id
		var event := SportEvent.new()
		screens.add_child(event)
		event.setup(Net.contest.field_for(event_id), {})
		screens.event_opened(event, event.entrants)
		Net.report_loaded()
		if not screens.playing() or not screens.hud.visible:
			return "Keys do not reach %s" % event_id
		screens.show_page("pause")
		if screens.playing() or not screens.get_tree().paused:
			return "The pause does not hold the event"
		await _press(screens, "How to play")
		if not screens.get_tree().paused:
			return "Help does not hold the event"
		await _press(screens, "Back")
		await _press(screens, "Carry on")
		if not screens.playing() or screens.get_tree().paused:
			return "Carrying on does not"
		Net.send_result(event_id, [{"id": 1, "mark": 11.0 if event_id == "100m" else 12.0, "status": "ok", "points": 800}])
		if event_id == "shot_put":
			if screens.page_name() != "ceremony" or screens.podium.figures.size() != 3:
				return "There is no podium after the last event"
			await _press(screens, "See all standings")
		if screens.page_name() != "results":
			return "No results after %s" % event_id
		if event_id == "100m":
			await _press(screens, "Next: Shot put")
	await _press(screens, "Go again")
	if Net.get_state() != "loading" or not Net.contest.done.is_empty():
		return "Going again did not start afresh"
	screens.leave()
	return "" if screens.page_name() == "title" and Net.get_state() == "offline" else "Leaving did not lead to the title"


func test_board_keeps_the_player_in_sight() -> String:
	var hud := Hud.new()
	var event := SportEvent.new()
	var entrants := [{"id": 1, "name": "Me", "kind": "local", "lane": 1}]
	for i in 20:
		entrants.append({"id": 101 + i, "name": "R", "kind": "rival", "lane": i + 2})
	event.setup(entrants)
	hud.open(event, Screens.names_from(entrants), "Shot put")
	event.attempt_ended.emit(1, {"mark": 0.0, "status": "foul", "attempt": 1})
	event.attempt_ended.emit(105, {"mark": 12.5, "status": "ok", "attempt": 1})
	event.attempt_ended.emit(105, {"mark": 9.5, "status": "ok", "attempt": 2})
	var rows := hud.board_rows()
	event.free()
	hud.free()
	return "" if rows.size() == Hud.BOARD_MOST and rows[-1].mine and rows[-1].cells[0] == "Foul" else "The last row is %s" % rows[-1]


func _screens() -> Screens:
	var out := Screens.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(out)
	await out.get_tree().process_frame
	return out


func _press(screens: Screens, text: String) -> void:
	for button: Button in screens.find_children("*", "Button", true, false):
		if button.text == text:
			button.grab_focus()
			for down: bool in [true, false]:
				var key := InputEventKey.new()
				key.keycode = KEY_ENTER
				key.physical_keycode = KEY_ENTER
				key.pressed = down
				Input.parse_input_event(key)
				await screens.get_tree().process_frame
			return
	push_error("There is no button " + text)
