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


func test_prompts_show_the_device() -> String:
	if Pads.brand("Sony DualSense") != "playstation" or Pads.brand("Nintendo Switch Pro Controller") != "nintendo" or Pads.brand("XInput Gamepad") != "xbox":
		return "Gamepads are not told apart"
	var parts := Prompts.parts("Hold {action} at {place}, {step_left}")
	return "" if Array(parts) == ["Hold ", "{action}", " at {place}", ", ", "{step_left}"] else str(parts)


## The name, the nation, an event, the pause and a room code with a gamepad alone.
func test_everything_by_gamepad() -> String:
	var name_before: String = Settings.get_value("multiplayer/player_name")
	var nation_before: String = Settings.get_value("multiplayer/country")
	Settings.set_value("multiplayer/player_name", "Player")
	Settings.set_value("multiplayer/country", "GBR")
	var screens := await _screens()
	var fault := await _by_gamepad(screens)
	Net.leave_session()
	screens.free()
	Settings.set_value("multiplayer/player_name", name_before)
	Settings.set_value("multiplayer/country", nation_before)
	return fault


func _by_gamepad(screens: Screens) -> String:
	const UP := JOY_BUTTON_DPAD_UP
	const DOWN := JOY_BUTTON_DPAD_DOWN
	const RIGHT := JOY_BUTTON_DPAD_RIGHT
	const A := JOY_BUTTON_A
	const B := JOY_BUTTON_B
	screens.open_title()
	await _pad(screens, [A])
	if screens.page_name() != "setup" or Prompts.kind() != "xbox":
		return "A did not open the set-up page"
	screens.plan.rivals = 3
	screens.plan.events = ["100m"]
	# Up from Start: the nation, then the name.
	await _pad(screens, [UP, UP, A, RIGHT, A, DOWN, A, JOY_BUTTON_START])
	if Settings.get_value("multiplayer/player_name") != "Bl":
		return "Writing a name gave '%s'" % Settings.get_value("multiplayer/player_name")
	await _pad(screens, [DOWN, A, JOY_BUTTON_RIGHT_SHOULDER, RIGHT, A])
	var nation := Flags.name_of(Settings.get_value("multiplayer/country"))
	if nation == "Great Britain" or not nation.begins_with("H"):
		return "The next letter after Great Britain led to %s" % nation
	await _pad(screens, [DOWN, A])
	if Net.get_state() != "loading":
		return "Start did not start"
	var event := SportEvent.new()
	screens.add_child(event)
	event.setup(Net.contest.field_for("100m"), {})
	screens.event_opened(event, event.entrants)
	Net.report_loaded()
	await _pad(screens, [JOY_BUTTON_START])
	if screens.page_name() != "pause":
		return "Start on the gamepad does not pause"
	await _pad(screens, [B])
	if not screens.playing():
		return "B does not carry on"
	await _pad(screens, [B])
	if not screens.playing():
		return "B is for running during an event"
	Input.joy_connection_changed.emit(0, false)
	if screens.page_name() != "pause" or not screens.get_tree().paused:
		return "The event does not wait when the gamepad is lost"
	await _pad(screens, [UP, A])
	if screens.page_name() != "title":
		return "Up from the first line of the pause should come to Leave, not %s" % screens.page_name()
	await _pad(screens, [DOWN, DOWN, DOWN, A, A, A, RIGHT, A, JOY_BUTTON_X, B])
	if screens.page_name() != "join":
		return "Join friends did not open"
	var code := RoomCode.generate().text
	var field := screens.page().find_children("*", "LineEdit", true, false)[-1] as LineEdit
	await _pad(screens, [A])
	var grid := screens.page().get_child(-1) as LetterGrid
	if grid == null:
		return "A on the room code does not open the letters"
	for letter in code.replace("-", ""):
		grid.at = RoomCode.ALPHABET.find(letter)
		await _pad(screens, [A])
	await _pad(screens, [A])
	if RoomCode.from_text(field.text) == null or RoomCode.from_text(field.text).text != code:
		return "The room code %s came out as %s" % [code, field.text]
	await _pad(screens, [B])
	return "" if screens.page_name() == "title" else "B did not go back"


func _pad(screens: Screens, buttons: Array) -> void:
	for index: JoyButton in buttons:
		for down: bool in [true, false]:
			var event := InputEventJoypadButton.new()
			event.button_index = index
			event.pressed = down
			Input.parse_input_event(event)
			await screens.get_tree().process_frame


func test_triggers_and_rumble() -> String:
	var heard := []
	var ear := func(event: InputEvent) -> void:
		if event is InputEventAction:
			heard.append([event.action, event.pressed])
	var root := (Engine.get_main_loop() as SceneTree).root
	root.window_input.connect(ear)
	for value: float in [0.2, 0.7, 0.9, 0.6, 0.1]:
		var pull := InputEventJoypadMotion.new()
		pull.axis = JOY_AXIS_TRIGGER_RIGHT
		pull.axis_value = value
		Input.parse_input_event(pull)
		await root.get_tree().process_frame
	await root.get_tree().process_frame
	root.window_input.disconnect(ear)
	if heard != [[&"action", true], [&"action", false]]:
		return "One pull of a trigger gave %s" % [heard]
	Pads.now.in_menus = false
	Pads.now.last_shake = []
	Audio.cue(&"foul", {"id": 99})
	var others: Array = Pads.now.last_shake
	Audio.cue(&"gun")
	Pads.now.in_menus = true
	return "" if others.is_empty() and Pads.now.last_shake.size() == 3 else "Rumble: %s then %s" % [others, Pads.now.last_shake]


func test_records() -> String:
	var path := "user://test_records.cfg"
	DirAccess.remove_absolute(path)
	Records.open(path)
	var steps := [Records.offer("100m", 11.0, "easy"), Records.offer("100m", 11.2, "easy"), Records.offer("100m", 10.9, "easy"), Records.offer("javelin", 50.0, "easy"), Records.offer("javelin", 49.0, "easy"), Records.offer("discus", 0.0, "easy")]
	var new := steps.map(func(s: Dictionary) -> bool: return s.new)
	Records.open(path)                       # as after a restart
	var kept: Array = [Records.best("100m", "easy").get("mark"), Records.best("javelin", "easy").get("mark"), Records.best("discus", "easy")]
	Records.open("")
	DirAccess.remove_absolute(path)
	return "" if new == [true, false, true, true, false, false] and kept == [10.9, 50.0, {}] else "New: %s, kept: %s" % [new, kept]


## A whole practice from the title: the event, the page with the tips, again, and back to the list.
func test_practice_by_buttons() -> String:
	Records.open("")
	var screens := await _screens()
	var fault := await _practise(screens)
	Net.leave_session()
	Records.open("")
	screens.free()
	return fault


func _practise(screens: Screens) -> String:
	screens.open_title()
	screens.plan.rivals = 6
	await _press(screens, "Practice")
	await _press(screens, "Long jump")
	for round_number in 2:
		if Net.get_state() != "loading" or Array(Net.contest.events) != ["long_jump"] or not Net.contest.rivals.is_empty():
			return "Practice did not start the long jump alone"
		var event: SportEvent = load("res://events/jumping/long_jump.gd").new()
		screens.add_child(event)
		event.setup(Net.contest.field_for("long_jump"), {})
		screens.event_opened(event, event.entrants)
		Net.report_loaded()
		event.finished.connect(func(results: Array) -> void: Net.send_result("long_jump", results))
		while Net.get_state() == "in_event" and event.clock_s < 200.0:
			event.autoplay(1, 0.3)
			event.advance(1.0 / 60.0)
			screens.coach.step()
		if screens.page_name() != "tried" or screens.coach_tries.size() != 3 or screens.coach_tries.any(func(t: Dictionary) -> bool: return t.tip == ""):
			return "After practice: page %s, tips %s" % [screens.page_name(), screens.coach_tries]
		event.free()
		await _press(screens, "Try again" if round_number == 0 else "Another event")
	return "" if screens.page_name() == "practice" and Net.get_state() == "offline" and screens.practice == "" and screens.plan.rivals == 6 else "Another event led to %s" % screens.page_name()


func test_saved_contest_reads_well() -> String:
	var page: GDScript = load("res://ui/screens/saved.gd")
	var title: String = page.title_of({"events": 10, "events_done": 4})
	return "" if title == "Decathlon, 4 of 10 done" and page.when_text(0).contains("1970") == false and page.when_text(86400 * 40).begins_with("on ") else title


## What version 0.2.0 saved: a nation nobody chose becomes Great Britain, a chosen one stays, and everyone starts as a beginner.
func test_old_settings() -> String:
	var path := "user://test_old.cfg"
	var usual: String = load("res://ui/settings.gd").nation_of(OS.get_locale())
	for pair: Array in [[usual, "GBR"], ["", "GBR"], ["BRA" if usual != "BRA" else "KEN", "BRA" if usual != "BRA" else "KEN"]]:
		var file := ConfigFile.new()
		file.set_value("multiplayer", "country", pair[0])
		file.set_value("contest", "difficulty", "normal")
		file.save(path)
		var settings: Node = load("res://ui/settings.gd").new()
		settings.load_from(path)
		var got: Array = [settings.get_value("multiplayer/country"), settings.get_value("gameplay/level"), settings.get_value("contest/difficulty")]
		# Picked now, saved and read again: it stays, even if it is the region's own.
		settings._values["multiplayer/country_chosen"] = true
		settings._values["multiplayer/country"] = usual
		settings.save_to(path)
		settings.load_from(path)
		var again: String = settings.get_value("multiplayer/country")
		settings.free()
		DirAccess.remove_absolute(path)
		if got != [pair[1], "beginner", "beginner"] or again != usual:
			return "%s became %s, then %s" % [pair[0], got, again]
	return ""


## Alone, one choice is the player's level and the rivals', and every page shows it. Records are kept for each level.
func test_levels() -> String:
	var before := [Settings.get_value("gameplay/level"), Settings.get_value("contest/difficulty"), Records._best]
	Records._best = {}
	Settings.set_value("gameplay/level", "beginner")
	var screens := await _screens()
	screens.solo = true
	var fault := ""
	screens.show_page("setup")
	await screens.get_tree().process_frame
	var row: ChoiceRow = screens.find_children("*", "ChoiceRow", true, false).filter(func(r: ChoiceRow) -> bool: return r.title == "Level")[0]
	row.pick(row.index + 1)
	if Settings.get_value("gameplay/level") != "easy" or screens.plan.difficulty != "easy":
		fault = "Easy was chosen, and it is %s with rivals at %s" % [Settings.get_value("gameplay/level"), screens.plan.difficulty]
	Net.contest = Contest.new()
	screens.set_level("hard")
	if Net.contest.difficulty != "hard":
		fault = "The rivals stay at %s in the middle of a contest" % Net.contest.difficulty
	Net.contest = null
	Records.offer("100m", 10.5, "beginner")
	if not Records.best("100m", "hard").is_empty() or Records.best("100m", "beginner").get("mark") != 10.5:
		fault = "A beginner's record counts at another level"
	screens.free()
	Settings.set_value("gameplay/level", before[0])
	Settings.set_value("contest/difficulty", before[1])
	Records._best = before[2]
	return fault


func test_buttons_can_change() -> String:
	var before: Dictionary = Settings.get_value("controls/pad").duplicate(true)
	Settings.set_value("controls/pad", Settings.PAD.duplicate(true))
	var screens := await _screens()
	var fault := await _change_buttons(screens)
	screens.free()
	Settings.set_value("controls/pad", before)
	return fault


func _change_buttons(screens: Screens) -> String:
	const A := JOY_BUTTON_A
	const X := JOY_BUTTON_X
	Pads.now.kind = "xbox"                 # another test may have pressed a key
	screens.show_page("controls")
	await _pad(screens, [JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN, A, X])            # the left foot's first place gets X
	if Settings.buttons("pad", "step_left")[0] != X or Prompts.shown("step_left") != ["face", "X"]:
		return "The left foot has %s" % [Settings.buttons("pad", "step_left")]
	var press := InputEventJoypadButton.new()
	press.button_index = X
	press.pressed = true
	if not press.is_action("step_left"):
		return "X does not run"
	if Settings.bind("pad", "action", 0, X) == "" or Settings.buttons("pad", "step_left")[0] != A or Settings.buttons("pad", "action")[0] != X:
		return "A button in use does not change places"
	if Settings.bind("pad", "step_left", 0, JOY_BUTTON_START) == "" or Settings.buttons("pad", "menu") != [JOY_BUTTON_START]:
		return "Start can be taken from the menu"
	Settings.unbind("pad", "step_left", 1)
	if Settings.unbind("pad", "step_left", 0) == "" or Settings.buttons("pad", "step_left").size() != 1:
		return "An action can lose all its buttons"
	# In the menus A and B are what they always were.
	var page := screens.page()
	page._reset()
	if Settings.buttons("pad", "step_left") != Settings.PAD.step_left:
		return "The usual buttons did not come back"
	Settings.bind("pad", "step_right", 0, Settings.TRIGGER + JOY_AXIS_TRIGGER_RIGHT)
	var heard := []
	var ear := func(event: InputEvent) -> void:
		if event is InputEventAction and event.pressed:
			heard.append(event.action)
	screens.get_tree().root.window_input.connect(ear)
	for value: float in [0.9, 0.0]:
		var pull := InputEventJoypadMotion.new()
		pull.axis = JOY_AXIS_TRIGGER_RIGHT
		pull.axis_value = value
		Input.parse_input_event(pull)
		await screens.get_tree().process_frame
		await screens.get_tree().process_frame
	screens.get_tree().root.window_input.disconnect(ear)
	if heard != [&"step_right"]:
		return "The right trigger made %s" % [heard]
	await screens.get_tree().create_timer(0.5).timeout
	await _pad(screens, [JOY_BUTTON_B])
	return "" if screens.page_name() == "options" and Pads.now.in_menus else "B led to %s" % screens.page_name()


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
	for page: String in ["title", "setup", "practice", "controls", "help", "options", "credits", "saved", "join", "check"]:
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
