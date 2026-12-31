extends SceneTree
## One player in an automated online test, driven by net/tests/run_online.py through two text files.
## godot --headless --script res://net/tests/peer.gd -- --dir=<folder> --name=<name> --introducer=<url> --stun=<host:port>
## Plays the real events through EventLink, without the stadium and the screens, or with --whole-game the complete game. Scripts that use the autoloads are loaded late,
## because this one is compiled before they exist.

var net: Node
var dir := ""
var me := ""
var read_to := 0
var clock := 0.0
var event: SportEvent
var game: Node               # the complete game, with its menus
var running := false
var skill := 0.7
var fake := true             # the long jump is a stand-in whose marks are known
var plays := true            # false: stands still
var load_s := 0.2
var starts := 0
var states := {}             # entrant id -> how many came
var moments: Array = []
var gun_at := 0.0            # when this computer's gun went, by the clock on the wall
var watched := {}            # entrant id -> [[wall clock, distance], ...] as this computer shows it
var answers := {}


func _initialize() -> void:
	await process_frame
	net = root.get_node("Net")
	var args := {}
	for arg in OS.get_cmdline_user_args():
		args[arg.get_slice("=", 0).trim_prefix("--")] = arg.substr(arg.find("=") + 1)
	dir = args.dir
	me = args.name
	net.introducer.base_url = args.introducer
	net.finder.stun_servers = args.stun.split(",")
	net.finder.use_upnp = args.has("upnp")
	net.host_link_changed.connect(func(status: String, text: String) -> void:
		say({"link": status, "text": text, "long_code": net.get_host_link().long_code}))
	net.connection_check_changed.connect(func(report: Dictionary) -> void: say({"check": report}))
	net.state_changed.connect(func(s: String) -> void: say({"state": s, "code": net.get_join_code()}))
	net.join_failed.connect(func(r: String) -> void: say({"failed": r}))
	net.notice.connect(func(t: String) -> void: say({"notice": t}))
	net.connection_progress.connect(func(t: String) -> void: say({"progress": t}))
	net.join_requested.connect(func(id: int, called: String) -> void:
		say({"asks": called})
		if called in answers:
			await create_timer(1.0).timeout
			net.answer_join(id, answers[called]))
	if args.has("whole-game"):
		game = load("res://core/game.tscn").instantiate()
		root.add_child(game)
		game._auto = not args.has("as-played")   # it plays by itself, but only what the menus start
		net.event_starting.connect(func(_id: String, _options: Dictionary) -> void:
			starts += 1
			moments.clear()
			event = game._event
			event.moment.connect(func(called: StringName, data: Dictionary) -> void: moments.append([called, data.get("id", 0)])))
	else:
		net.event_starting.connect(_load_event)
		net.event_clock_set.connect(func(clock_s: float) -> void:
			event.start_at(clock_s)
			running = true
			say({"clock": clock_s}))
	net.event_cancelled.connect(func() -> void:
		running = false
		say({"cancelled": true}))
	net.entrant_state_received.connect(func(id: int, _s: Dictionary, _at: float) -> void: states[id] = states.get(id, 0) + 1)
	net.result_received.connect(func(id: String, results: Array) -> void: say({"result": id, "list": results}))
	say({"up": true})


func _load_event(event_id: String, options: Dictionary) -> void:
	starts += 1
	running = false
	if event != null:
		event.queue_free()
	event = load("res://net/tests/fake_field.gd" if fake and event_id == "long_jump" else load("res://core/game.gd").EVENTS[event_id]).new()
	root.add_child(event)
	event.setup(net.contest.field_for(event_id), options)
	event.add_child(load("res://net/event_link.gd").new(event))
	event.moment.connect(func(called: StringName, data: Dictionary) -> void: moments.append([called, data.get("id", 0)]))
	event.finished.connect(func(results: Array) -> void: net.send_result(event_id, results))
	moments.clear()
	watched.clear()
	states.clear()
	gun_at = 0.0
	await create_timer(load_s).timeout
	net.report_loaded()


func _physics_process(delta: float) -> bool:
	# As it is for a person, ghost included: the game doesn't know that nobody holds the pad.
	if game != null and not game._auto and plays and not paused and game._running and is_instance_valid(game._event) and net.get_state() in ["in_event", "reconnecting"]:
		game._event.autoplay(net.local_entrant_id(), skill)
	if not running or event == null:
		return false
	if plays and net.get_state() in ["in_event", "reconnecting"]:
		event.autoplay(net.local_entrant_id(), skill)
	event.advance(delta)
	if gun_at == 0.0 and event.clock_s >= 0.0:
		gun_at = Time.get_unix_time_from_system() - event.clock_s
	if event is RaceEvent and Engine.get_physics_frames() % 12 == 0:
		for id: int in event._runners:
			watched.get_or_add(id, []).append([Time.get_unix_time_from_system() - gun_at, event._runners[id].distance])
	return false


func say(what: Dictionary) -> void:
	what["at"] = snappedf(Time.get_ticks_msec() / 1000.0, 0.1)
	var path := dir.path_join(me + ".out")
	var file := FileAccess.open(path, FileAccess.READ_WRITE if FileAccess.file_exists(path) else FileAccess.WRITE)
	file.seek_end()
	file.store_line(JSON.stringify(what))


func _process(delta: float) -> bool:
	if net == null or dir.is_empty():
		return false
	clock -= delta
	if clock <= 0.0:
		clock = 0.1
		var path := dir.path_join(me + ".in")
		if FileAccess.file_exists(path):
			var lines := FileAccess.get_file_as_string(path).split("\n", false)
			while read_to < lines.size():
				obey(JSON.parse_string(lines[read_to]))
				read_to += 1
	return false


func obey(order: Dictionary) -> void:
	match order["do"]:
		"call":
			net.callv(order.method, order.get("args", []))
		"play":
			skill = order.get("skill", skill)
			plays = order.get("plays", plays)
			load_s = order.get("load_s", load_s)
			fake = order.get("fake", fake)
		"ui":  # what a press in the menus does. on: "screens" or "page"
			var screens: Node = game._screens
			for key: String in order.get("set", {}):
				screens.set(key, order.set[key])
			var on: Object = screens if order.on == "screens" else screens.page()
			if order.has("code"):
				on._code.text = order.code
				on._update()
			on.callv(order.call, order.get("args", []))
		"saved":
			say({"saved": net.saved_contests()})
		"claim":  # a mark nobody ran
			net.send_mark(order.mark, "ok")
		"setting":
			root.get_node("Settings").set_value(order.key, order.value)
		"answers":
			answers = order.names
		"mailbox":
			net.introducer.base_url = order.url
		"stop":
			OS.delay_msec(int(order.ms))
		"census":  # what is alive, to see whether it grows
			say({"census": order.id, "mb": snappedf(OS.get_static_memory_usage() / 1048576.0, 0.1), "objects": Performance.get_monitor(Performance.OBJECT_COUNT),
				"nodes": Performance.get_monitor(Performance.OBJECT_NODE_COUNT), "orphans": Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT),
				"resources": Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)})
		"quit":
			quit()
		"report":
			say({"report": order.id, "state": net.get_state(), "roster": net.get_roster(), "options": net.get_options(), "port": net._port,
				"id": net.local_entrant_id(), "starts": starts, "page": game._screens.page_name() if game != null else "", "playing": game != null and is_instance_valid(game._event), "states": states, "moments": moments, "gun": gun_at, "watched": watched,
				"paused": paused, "standings": net.contest.standings() if net.contest != null else [],
				"contest": net.contest.to_data() if net.contest != null else {},
				"levels": event.entrants.filter(func(e: Dictionary) -> bool: return e.kind != "rival").map(func(e: Dictionary) -> String: return e.level) if is_instance_valid(event) else [],
				"event_clock": event.clock_s if is_instance_valid(event) else 0.0,
				"attempts": event.attempts if is_instance_valid(event) and "attempts" in event else {}})
