extends Node
## Plays the real game with nothing but gamepad buttons, from the title to the ceremony, and fails when it gets stuck:
## xvfb-run -a godot --windowed --resolution 1920x1080 --fixed-fps 60 --audio-driver Dummy res://ui/tests/playthrough.tscn
## -- [folder for pictures or -] [practice] [level] [events ...]. It knows no event: it reads the meters, as a player does.

const TAP_S := 0.125
const STUCK_S := 420.0                 ## without a new page or event
const HELD := ["lift", "release", "angle"]
const AGAIN := ["reach", "arch", "push"]

var _folder := ""
var _game: Node
var _screens: Screens
var _down := {}
var _foot := false
var _tap_s := 0.0
var _wait_s := 0.0
var _clock := 0.0
var _since := 0.0
var _seen := ""
var _pictures := {}
var _log: Array = []
var _practice := false
var _practised := 0
var _events: Array = []
var _drawing := 0
var _said := {}                        ## line -> how often it was said


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	await get_tree().process_frame
	var args := Array(OS.get_cmdline_user_args())
	_folder = args.pop_front() if not args.is_empty() else "-"
	_practice = "practice" in args
	args.erase("practice")
	for level: String in Levels.ALL:
		if level in args:
			Settings.set_value("gameplay/level", level)
			Settings.set_value("contest/difficulty", level)
			args.erase(level)
	_events = args if not args.is_empty() else Array(Scoring.ORDER)
	_game = load("res://core/game.tscn").instantiate()
	get_tree().root.add_child(_game)
	_screens = _game._screens
	_screens.plan.rivals = 7
	_screens.plan.seed = 7
	Audio.cued.connect(func(cue: StringName, data: Dictionary) -> void:
		if cue in [&"finish", &"landing", &"clearance", &"foul"] and int(data.get("id", 0)) == 1:
			_log.append("%s %s" % [cue, data.get("mark", data.get("height", data.get("why", "")))]))
	Audio.speech.said.connect(func(line: String) -> void:
		_said[line] = _said.get(line, 0) + 1
		_log.append("    says " + line))
	if _folder != "-":
		RenderingServer.viewport_set_active(get_viewport().get_viewport_rid(), false)


func _process(delta: float) -> void:
	if _screens == null:
		return
	_clock += delta
	_wait_s -= delta
	var now := "%s/%s" % [_screens.page_name(), _screens.event_on_show()]
	if now != _seen:
		print("%6.1f  %s   %s" % [_clock, now, "\n        ".join(_log)])
		_log = []
		_seen = now
		_since = _clock
	elif _clock - _since > STUCK_S:
		print("PLAYTHROUGH STUCK at ", now)
		get_tree().quit(1)
		set_process(false)
	if _screens.page_name() != "":
		_let_go()
		if _clock - _since > 1.6 and _wait_s <= 0.0:
			_wait_s = 0.5
			_menu()
		return
	_play(delta)


func _menu() -> void:
	var page := _screens.page_name()
	var called: String = page + ("" if page not in ["results", "tried"] else "_" + str(Net.contest.done.keys()[-1]))
	if _folder != "-" and not _pictures.has(called):
		_picture(called)
		return
	match page:
		"title":
			if _practice:
				_choose("Practice")
			else:
				_choose("Compete")
		"setup":
			_screens.plan.events = _events
			_tap(JOY_BUTTON_A)
		"practice":
			if _practised == _events.size():
				_end()
			else:
				_choose(Look.event_name(_events[_practised]))
				_practised += 1 if not _down.has("moving") else 0
		"tried":
			for one: Dictionary in _screens.coach_tries:
				print("        tip  %s %s  %s" % [one.mark, one.status, one.tip])
			_tap(JOY_BUTTON_B)
		"results":
			if Net.contest.current_event() == "":
				_end()
			else:
				_tap(JOY_BUTTON_A)
		_:
			_tap(JOY_BUTTON_A)


## Down to the lane of that name with the D-pad, and A.
func _choose(text: String) -> void:
	var at := get_viewport().gui_get_focus_owner() as Button
	if at != null and at.text == text:
		_down.erase("moving")
		_tap(JOY_BUTTON_A)
	else:
		_down["moving"] = true
		_wait_s = 0.05
		_tap(JOY_BUTTON_DPAD_DOWN)


func _end() -> void:
	print("PLAYTHROUGH OK  ", [] if Net.contest == null else Net.contest.standings().filter(func(r: Dictionary) -> bool: return r.id == 1))
	print("Lines said: ", _said.size(), ". Said more than once: ", _said.keys().filter(func(line: String) -> bool: return _said[line] > 1).map(func(line: String) -> String: return "%s %d" % [line, _said[line]]))
	set_process(false)
	await get_tree().create_timer(0.5).timeout
	get_tree().quit()


# ---------------------------------------------------------------- Playing by the display

func _play(delta: float) -> void:
	var event: SportEvent = _game._event
	if event == null or not is_instance_valid(event) or Net.get_state() != "in_event":
		if _game._replaying() and _wait_s <= 0.0:
			_picture("replay_" + event.event_id())
			_wait_s = 4.0
			if _clock - _since > 3.0:
				_tap(JOY_BUTTON_A)
		return
	var told := event.hud(1)
	var meters := {}
	for meter: Dictionary in told.get("meters", []):
		meters[str(meter.id)] = meter
	if meters.is_empty() or told.has("watching") or event.clock_s < 0.2:
		_let_go()
		if event.clock_s > 0.5 and _wait_s <= 0.0 and not Scoring.is_race(event.event_id()):
			_wait_s = 0.7
			_picture("%s_%s" % [event.event_id(), "watch" if told.has("watching") else "ready"])
			# A step starts the run, or raises a bar; the action takes a height or ends the watching.
			if told.has("watching") or str(told.get("hint", "")).containsn("{action} jump"):
				_tap(JOY_BUTTON_A)
			elif str(told.get("hint", "")).contains("{step_left}"):
				_tap(JOY_BUTTON_LEFT_SHOULDER)
		if not told.has("watching") and _screens.hud.tip != "":
			_picture("%s_tip" % event.event_id())
		return
	for id: String in meters:
		var meter: Dictionary = meters[id]
		if not meter.has("good_from"):
			continue
		var middle: float = (meter.good_from + meter.good_to) / 2.0
		if id in HELD:
			if meter.value >= middle:
				_let_go()
			elif str(told.get("hint", "")).contains("Hold {action}") and meter.value > meter.good_from - 0.32:
				_button(JOY_BUTTON_A, true)
			return
		if id in AGAIN:
			_let_go()
			if meter.value >= middle and not _down.has("again"):
				_down["again"] = true
				_tap(JOY_BUTTON_A)
			return
		if id == "beat":
			if meter.value >= middle - 0.04 and meter.value <= meter.good_to and _wait_s <= 0.0:
				_wait_s = 0.2
				_step()
			return
		if id in ["turn", "take_off", "board", "plant", "runway", "jump"] and meter.value >= lerpf(meter.good_from, meter.good_to, 0.3) and _wait_s <= 0.0:
			_down.erase("again")
			_wait_s = 0.3
			if id in ["turn", "jump"]:
				_tap(JOY_BUTTON_A)
			else:
				_picture("%s_action" % event.event_id())
				_button(JOY_BUTTON_A, true)
	if not meters.has("speed") and meters.has("power"):
		var hold: bool = str(told.get("hint", "")).contains("Hold {action}")
		if hold and (meters.power.value > 0.8 or _clock - _down.get("power_at", _clock) > 4.0):
			_down.erase("power_at")
			_button(JOY_BUTTON_A, true)
			return
		_down.get_or_add("power_at", _clock)
	_tap_s -= delta
	if _tap_s <= 0.0:
		_tap_s += TAP_S if _tap_s > -TAP_S else -_tap_s + TAP_S
		if _energy_is_fine(meters):
			_step()
	if meters.has("speed") and meters.speed.value > 0.7:
		_picture("%s_run" % event.event_id())


## Eases off below the marked range.
func _energy_is_fine(meters: Dictionary) -> bool:
	return not meters.has("energy") or meters.energy.value > meters.energy.good_from + 0.03 or meters.speed.value < 0.45


func _step() -> void:
	_foot = not _foot
	_tap(JOY_BUTTON_LEFT_SHOULDER if _foot else JOY_BUTTON_RIGHT_SHOULDER)


func _tap(index: JoyButton) -> void:
	_button(index, true)
	_button(index, false)


func _let_go() -> void:
	if _down.get(JOY_BUTTON_A, false):
		_button(JOY_BUTTON_A, false)


func _button(index: JoyButton, pressed: bool) -> void:
	if _down.get(index, false) == pressed:
		return
	_down[index] = pressed
	var event := InputEventJoypadButton.new()
	event.button_index = index
	event.pressed = pressed
	Input.parse_input_event(event)


## Frames that nobody looks at are not drawn, which makes this many times quicker.
func _picture(called: String) -> void:
	if _folder == "-" or _pictures.has(called):
		return
	_pictures[called] = true
	_drawing += 1
	RenderingServer.viewport_set_active(get_viewport().get_viewport_rid(), true)
	for i in 2:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg(_folder.path_join(called + ".jpg"), 0.88)
	_drawing -= 1
	if _drawing == 0:
		RenderingServer.viewport_set_active(get_viewport().get_viewport_rid(), false)
