extends Node3D
## The simulation runs in 3D metres with Jolt. The picture is flat: FlatView places everything, and 3D drawing is off.
## The main scene: opens the stadium and runs events. Screens has the menus around them and the display during them.
## Arguments after "--": --event=<id> (100m unless given), --rivals=<0 to 20>, --smoke (plays it by itself, prints a line and quits),
## --auto (the same, but stays open),
## --shot=<file> --after=<seconds> (saves a picture and quits).

## Where each event is, or will be. An event can be played as soon as its file exists.
const EVENTS := {
	"100m": "res://events/running/sprint_100m.gd", "long_jump": "res://events/jumping/long_jump.gd",
	"shot_put": "res://events/throwing/shot_put.gd", "high_jump": "res://events/jumping/high_jump.gd",
	"400m": "res://events/running/run_400m.gd", "110m_hurdles": "res://events/running/hurdles_110m.gd",
	"discus": "res://events/throwing/discus.gd", "pole_vault": "res://events/jumping/pole_vault.gd",
	"javelin": "res://events/throwing/javelin.gd", "1500m": "res://events/running/run_1500m.gd"}

var _screens := Screens.new()
var _view := FlatView.new()
var _event: SportEvent
var _replay: Replay
var _running := false
var _tick_at_usec := 0
var _auto := false
var _smoke := false
var _chosen := "100m"
var _rivals := 0


func _ready() -> void:
	get_viewport().disable_3d = true
	add_child(_view)
	add_child(load("res://stadium/stadium.tscn").instantiate())
	add_child(_screens)
	_screens.before_results = _start_replay
	Net.event_starting.connect(_load_event)
	Net.event_clock_set.connect(_begin)
	Net.result_received.connect(_on_result)
	Net.state_changed.connect(_on_state)
	var shot := ""
	var after := 3.0
	var friends := 0
	var host := ""
	for arg in OS.get_cmdline_user_args():
		_smoke = _smoke or arg == "--smoke"
		_auto = _auto or arg in ["--auto", "--smoke"]
		if arg.begins_with("--event="):
			_chosen = arg.get_slice("=", 1)
		elif arg.begins_with("--rivals="):
			_rivals = int(arg.get_slice("=", 1))
		elif arg.begins_with("--shot="):
			shot = arg.get_slice("=", 1)
		elif arg.begins_with("--after="):
			after = float(arg.get_slice("=", 1))
		elif arg.begins_with("--friends="):
			friends = int(arg.get_slice("=", 1))
		elif arg.begins_with("--join="):
			host = arg.get_slice("=", 1)
	if not ResourceLoader.exists(EVENTS.get(_chosen, "")):
		print("SMOKE BAD there is no event ", _chosen)
		get_tree().quit(1)
		return
	if _auto and (friends > 0 or host != ""):
		_smoke_online(friends, host)
	elif _auto:
		Net.host_session({"solo": true})
		Net.start_contest({"rivals": _rivals, "seed": 1, "events": [_chosen]})
		Net.start_event(_chosen)
	else:
		_screens.open_title()
	if shot != "":
		_take_shot(shot, after)


## --smoke between several copies: one has --friends=<how many it waits for>, and the others --join=<its address or room code>.
func _smoke_online(friends: int, host: String) -> void:
	Net.join_failed.connect(func(reason: String) -> void:
		print("SMOKE BAD ", reason)
		get_tree().quit(1))
	if host != "":
		Net.join_session(host)
		return
	Net.host_session({})
	while Net.get_state() != "lobby":
		await get_tree().process_frame
	# As an error, because a released game keeps what it prints until it closes.
	printerr("HOST %s port %d" % [Net.get_join_code(), Net._port])
	while Net.get_roster().size() <= friends:
		await get_tree().process_frame
	Net.start_contest({"rivals": _rivals, "seed": 1, "events": [_chosen]})
	Net.start_event(_chosen)


func _load_event(event_id: String, options: Dictionary) -> void:
	if _event != null:
		_event.queue_free()
	_running = false
	_event = load(EVENTS[event_id]).new()
	add_child(_event)
	var entrants: Array = Net.contest.field_for(event_id)
	_event.setup(entrants, options)
	if ResourceLoader.exists("res://net/event_link.gd"):
		_event.add_child(load("res://net/event_link.gd").new(_event))
	_replay = Replay.attach(_event, Net.local_entrant_id())
	_replay.ended.connect(_screens.show_results)
	if not _auto:
		Ghost.attach(_event, Net.local_entrant_id(), Settings.get_value("gameplay/show_ghost") != false)
	_event.moment.connect(_on_moment)
	_event.finished.connect(func(results: Array) -> void: Net.send_result(event_id, results))
	_screens.event_opened(_event, entrants)
	_aim(1.0)
	Net.report_loaded()


func _begin(event_clock_s: float) -> void:
	_event.start_at(event_clock_s)
	_tick_at_usec = Time.get_ticks_usec()
	_running = true


func _physics_process(delta: float) -> void:
	if not _running:
		return
	if _auto and Net.get_state() == "in_event":
		_event.autoplay(Net.local_entrant_id())
	_event.advance(delta)
	_tick_at_usec = Time.get_ticks_usec()
	if Net.get_state() == "in_event":
		_screens.hud.show_event(_event.hud(Net.local_entrant_id()))
	elif _replaying():
		_screens.hud.show_event(_replay.hud())


## The player's best attempt again, before the results.
func _start_replay() -> bool:
	if _smoke or _event == null or not _replay.play():
		return false
	# The replay moves things once a picture, not once a step, so there is nothing to smooth.
	_event.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	return true


func _replaying() -> bool:
	return _event != null and _replay.playing


func _process(delta: float) -> void:
	_aim(1.0 - exp(-delta * 9.0))


func _aim(share: float) -> void:
	var wanted := _screens.view()
	if wanted.is_empty():
		if _event == null:
			return
		wanted = _replay.view() if _replay.playing else _event.view()
	_view.aim(wanted, share, get_viewport().get_visible_rect().size)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_echo():
		return
	if _replaying():
		if event.is_action_pressed("action") or event.is_action_pressed("menu"):
			_replay.stop()
			get_viewport().set_input_as_handled()
		return
	if _running and not _auto and _screens.playing():
		for action: StringName in [&"step_left", &"step_right", &"action"]:
			if event.is_action(action):
				# When the key went down, not when the next step of the game notices it.
				var at := _event.clock_s + minf((Time.get_ticks_usec() - _tick_at_usec) / 1e6, 0.05)
				if event.is_pressed():
					_event.press(Net.local_entrant_id(), action, at)
				else:
					_event.release(Net.local_entrant_id(), action, at)


func _on_moment(moment_name: StringName, data: Dictionary) -> void:
	Audio.cue(moment_name, data)


## Back at the menus: the event goes, so that it can't report a result to nobody.
func _on_state(state: String) -> void:
	if state == "offline" and _event != null:
		_running = false
		_event.queue_free()
		_event = null


func _on_result(event_id: String, results: Array) -> void:
	if not _smoke:
		return
	var mine: Dictionary = results.filter(func(r: Dictionary) -> bool: return r.id == Net.local_entrant_id())[0]
	var good: bool = mine.status == SportEvent.OK and mine.points > 400 and mine.points < 1300
	print("SMOKE %s %s %s, %d points" % ["OK" if good else "BAD", event_id, Scoring.mark_text(event_id, mine.mark), mine.points])
	if Net.is_online():
		print("LIST ", JSON.stringify(results))
		# The host stays until everybody has the list.
		for i in 100:
			if not Net.is_host() or Net.get_roster().size() == 1:
				break
			await get_tree().create_timer(0.1).timeout
	get_tree().quit(0 if good else 1)


## tools/shot.sh runs with --fixed-fps 60, so the wait is game time and passes quickly.
func _take_shot(path: String, after: float) -> void:
	# The frames nobody sees are not drawn: without a graphics card each takes up to a twentieth of a second.
	RenderingServer.viewport_set_active(get_viewport().get_viewport_rid(), false)
	await get_tree().create_timer(after).timeout
	RenderingServer.viewport_set_active(get_viewport().get_viewport_rid(), true)
	for i in 4:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	get_tree().quit()
