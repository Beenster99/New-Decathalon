extends Node3D
## The main scene: opens the stadium, runs an event from start to result, and starts it again.
## Arguments after "--": --smoke (runs one race by itself, prints a line and quits), --auto (the same, but stays open),
## --shot=<file> --after=<seconds> (saves a picture and quits).

const EVENTS := {"100m": "res://events/running/sprint_100m.gd"}

var _hud := Hud.new()
var _camera := Camera3D.new()
var _event: SportEvent
var _running := false
var _tick_at_usec := 0
var _auto := false
var _smoke := false
var _auto_next := 0.18
var _auto_left := true


func _ready() -> void:
	add_child(load("res://stadium/stadium.tscn").instantiate())
	add_child(_camera)
	add_child(_hud)
	Net.event_starting.connect(_load_event)
	Net.event_clock_set.connect(_begin)
	Net.result_received.connect(_show_results)
	var shot := ""
	var after := 3.0
	for arg in OS.get_cmdline_user_args():
		_smoke = _smoke or arg == "--smoke"
		_auto = _auto or arg in ["--auto", "--smoke"]
		if arg.begins_with("--shot="):
			shot = arg.get_slice("=", 1)
		elif arg.begins_with("--after="):
			after = float(arg.get_slice("=", 1))
	Net.host_session({"solo": true})
	if _auto:
		Net.start_event("100m")
	else:
		_load_event("100m", {}, false)
		_hud.say(str(ProjectSettings.get_setting("application/config/name")), "First build, version %s.  Press Enter to run 100 metres" % _version())
	if shot != "":
		_take_shot(shot, after)


static func _version() -> String:
	return str(ProjectSettings.get_setting("application/config/version", ""))


func _load_event(event_id: String, options: Dictionary, then_report := true) -> void:
	if _event != null:
		_event.queue_free()
	_running = false
	_event = load(EVENTS[event_id]).new()
	add_child(_event)
	var entrants := []
	for seat: Dictionary in Net.get_roster():
		entrants.append({"id": seat.id, "name": seat.name, "lane": seat.lane, "kind": "local" if seat.is_local else "remote"})
	_event.setup(entrants, options)
	_event.moment.connect(_on_moment)
	_event.finished.connect(func(results: Array) -> void: Net.send_result(event_id, results))
	_aim_camera(1.0)
	if then_report:
		Net.report_loaded()


func _begin(event_clock_s: float) -> void:
	_event.start_at(event_clock_s)
	_tick_at_usec = Time.get_ticks_usec()
	_running = true


func _physics_process(delta: float) -> void:
	if not _running:
		return
	if _auto and Net.get_state() == "in_event" and _event.clock_s >= _auto_next:
		_event.press(Net.local_entrant_id(), &"step_left" if _auto_left else &"step_right", _auto_next)
		_auto_left = not _auto_left
		_auto_next += 1.0 / 7.5
	_event.advance(delta)
	_tick_at_usec = Time.get_ticks_usec()
	if Net.get_state() == "in_event":
		if _event.clock_s < -1.6:
			_hud.say("On your marks", "Tap Left and Right in turn. An even rhythm is a fast one")
		elif _event.clock_s < 0.0:
			_hud.say("Set")
		else:
			_hud.say("%.1f" % _event.clock_s)
		_hud.show_speed(_event.call("speed_of", Net.local_entrant_id()) if _event.has_method("speed_of") else 0.0, _event.clock_s > 0.0)


func _process(delta: float) -> void:
	if _event != null:
		_aim_camera(1.0 - exp(-delta * 9.0))


func _aim_camera(share: float) -> void:
	var wanted := _event.camera()
	var there := Transform3D(Basis(), wanted.position).looking_at(wanted.look_at)
	_camera.transform = there if share >= 1.0 else _camera.transform.interpolate_with(there, share)
	_camera.fov = wanted.fov


func _unhandled_input(event: InputEvent) -> void:
	if event.is_echo():
		return
	if event.is_action_pressed("start") and Net.get_state() == "lobby":
		Net.start_event("100m")
	elif event.is_action_pressed("menu"):
		get_tree().quit()
	elif _running and not _auto:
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


func _show_results(event_id: String, results: Array) -> void:
	var mine: Dictionary = results.filter(func(r: Dictionary) -> bool: return r.id == Net.local_entrant_id())[0]
	_hud.show_speed(0.0, false)
	if mine.status == SportEvent.OK:
		_hud.say(Scoring.mark_text(event_id, mine.mark), "%d points.  Press Enter to run again" % mine.points)
	else:
		_hud.say("False start", "Wait for the time to start.  Press Enter to try again")
	if _smoke:
		var good: bool = mine.status == SportEvent.OK and mine.mark > 9.0 and mine.mark < 13.0
		print("SMOKE %s 100m %.2f s, %d points" % ["OK" if good else "BAD", mine.mark, mine.points])
		get_tree().quit(0 if good else 1)


func _take_shot(path: String, after: float) -> void:
	await get_tree().create_timer(after).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	get_tree().quit()
