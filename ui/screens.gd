class_name Screens
extends CanvasLayer
## Every screen around the sport: title, set-up, joining, lobby, options, results and the pause, plus the Hud.
## The game calls open_title() at the start and event_opened() for each event, and gives keys to the event only while
## playing() is true. Everything else happens here, through Net.

const SETTLE_S := 0.8                  ## after an event, before a page takes a button
const FOLDER := "res://ui/screens/"

var hud := Hud.new()
var plan := {}                 ## what the host has chosen: {rivals, difficulty, seed, events}
var names := {}                ## entrant id -> {name, country, kit, mine}
var solo := true
var practice := ""             ## the event that is being practised, or ""
var coach: Coach               ## in practice
var coach_tries: Array = []    ## what the coach said about each try
var news := {}                 ## what the last result means for the records, from Records.take()
var message := ""              ## shown once by the next screen that opens
var podium: Ceremony           ## while the best three are being cheered
var _level := Levels.DEFAULT   ## of the event on show
var _easiest := ""             ## the easiest level in this contest so far, which its total counts for
var _jog: Jog                  ## behind the menus
var _root := Control.new()
var _toast := Toast.new()
var _screen: Page
var _name := ""
var _event: SportEvent
var _leaving := false
var _screen_next := 0
var _on_big_screen := []


## Set by the game: starts the replay and gives true if there is one. The game calls show_results() after it.
var before_results: Callable


func _init() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	add_child(hud)
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = Look.theme()
	add_child(_root)
	plan = {"rivals": Settings.get_value("contest/rivals"), "difficulty": Settings.get_value("contest/difficulty"), "seed": new_seed(), "events": []}
	Net.state_changed.connect(_on_state)
	Net.result_received.connect(_on_result)
	if Net.has_signal("event_cancelled"):
		Net.connect("event_cancelled", _on_cancelled)
	# The host went back to the lobby from the results. The state was "lobby" already, so only the contest tells.
	Net.contest_changed.connect(func() -> void:
		if Net.contest == null and not solo and not Net.is_host() and _name in ["results", "ceremony"]:
			show_page("lobby"))
	Pads.now.connection.connect(_pad_changed)
	_toast.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_toast)
	Net.join_failed.connect(func(reason: String) -> void:
		# Also says that the host has closed the game.
		if _name != "join":
			message = reason)


static func new_seed() -> int:
	return randi() & 0x7fffffff


# ---------------------------------------------------------------- What the game calls

func open_title() -> void:
	show_page("title")


## An event is set up and about to start.
func event_opened(event: SportEvent, entrants: Array) -> void:
	_event = event
	_close_podium()
	names = names_from(entrants)
	if Net.contest != null:
		names.merge(names_from(Net.contest.entrants()))
	close_page()
	_level = Levels.known(Settings.get_value("gameplay/level"))      # a change from here on counts from the next event
	if _easiest == "" or Levels.ALL.find(_level) < Levels.ALL.find(_easiest):
		_easiest = _level
	hud.open(event, names, _event_heading(event.event_id()))
	coach = Coach.attach(event, Net.local_entrant_id()) if practice != "" else null
	Audio.open(event)


## True while an event is being played, also with a page over it.
func event_is_on() -> bool:
	return _event != null and is_instance_valid(_event) and Net.get_state() in ["loading", "in_event"]


func event_on_show() -> String:
	return _event.event_id() if event_is_on() else ""


func playing() -> bool:
	return _screen == null and Net.get_state() == "in_event"


## The view while no event is on show, or {} to leave it to the event.
func view() -> Dictionary:
	if podium != null:
		return podium.view()
	return _jog.view() if _jog != null else {}


## Builds the podium in the stadium, for the page of that name.
func open_podium(best: Array) -> void:
	_close_podium()
	var looks := {}
	for entrant: Dictionary in Net.contest.entrants():
		looks[int(entrant.id)] = entrant.rival if entrant.kind == "rival" else entrant.get("look", {"country": entrant.get("country", "")})
	podium = Ceremony.new()
	get_parent().add_child(podium)
	podium.build(best, looks)


func _close_podium() -> void:
	if podium != null:
		podium.queue_free()
		podium = null


## Athletes jog behind the menus, but never while an event is on.
func _set_jog() -> void:
	var wanted := _event == null and podium == null and _name not in ["", "results", "tried", "pause", "ceremony"]
	if wanted and _jog == null:
		_jog = Jog.new()
		get_parent().add_child(_jog)
	elif not wanted and _jog != null:
		_jog.queue_free()
		_jog = null


## The big screen in the stadium shows the same table as the display, or the standings after an event.
func _process(_delta: float) -> void:
	hud.tip = coach.tip if coach != null and is_instance_valid(coach) else ""
	if Time.get_ticks_msec() < _screen_next:
		return
	_screen_next = Time.get_ticks_msec() + 500
	var title := str(ProjectSettings.get_setting("application/config/name"))
	var rows := []
	if _screen == null and _event != null and is_instance_valid(_event):
		title = Look.event_name(_event.event_id())
		rows = big_screen_rows(hud.board_rows())
	elif _name == "results" and Net.contest != null:
		title = "Overall"
		rows = big_screen_rows(load(FOLDER + "results.gd").total_rows(Net.contest, names))
	if [title, rows] != _on_big_screen:
		_on_big_screen = [title, rows]
		get_tree().call_group("stadium", "show_on_screen", title, rows)


static func big_screen_rows(rows: Array) -> Array:
	return rows.slice(0, 8).map(func(row: Dictionary) -> String:
		return ("%s  %s  %s" % [row.rank, str(row.name).get_slice(" ", str(row.name).get_slice_count(" ") - 1), row.cells[-1]]).strip_edges())


# ---------------------------------------------------------------- Pages

func show_page(page: String) -> void:
	_drop_page()
	_name = page
	_screen = load(FOLDER + page + ".gd").new()
	_screen.screens = self
	_screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(_screen)
	var over_event := page in ["pause", "help", "controls"] and event_is_on()
	hud.visible = page == "pause"
	Pads.now.in_menus = true
	get_tree().paused = solo and over_event
	if page not in ["ceremony", "results", "tried"]:
		_close_podium()
	_screen.build()
	_screen.join_ends()
	_set_jog()
	if not over_event:
		var late := Net.contest != null and Net.contest.done.size() >= 5
		Audio.music({"results": "music_day_two" if late else "music_results", "tried": "music_results", "ceremony": "music_podium"}.get(page, "music_title"))
	message = ""
	if page in ["results", "tried", "ceremony"]:
		# The player may still be hammering the buttons, and must not press on by accident.
		var opened := _screen.get_instance_id()      # it may have closed by then
		get_tree().create_timer(SETTLE_S).timeout.connect(func() -> void:
			if _screen != null and _screen.get_instance_id() == opened:
				_screen.focus_first())
	else:
		_screen.focus_first()


func close_page() -> void:
	_drop_page()
	_name = ""
	_set_jog()
	Audio.music("")
	hud.visible = true
	Pads.now.in_menus = false


## A gamepad came or went. Alone, the event waits when it is lost.
func _pad_changed(text: String, lost: bool) -> void:
	_toast.say(text)
	if lost and playing():
		message = text + ("." if solo else ". The event goes on.")
		show_page("pause")


func page_name() -> String:
	return _name


func page() -> Page:
	return _screen


func _drop_page() -> void:
	get_tree().paused = false
	if _screen != null:
		_root.remove_child(_screen)
		_screen.queue_free()
		_screen = null


func _unhandled_input(event: InputEvent) -> void:
	if event.is_echo():
		return
	if _screen == null:
		if event.is_action_pressed("menu") and Net.get_state() in ["in_event", "loading"]:
			show_page("pause")
			get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_cancel") or event.is_action_pressed("menu") and (_name == "pause" or not event is InputEventJoypadButton):
		Audio.cue(&"ui_back")
		_screen.back()
		get_viewport().set_input_as_handled()


# ---------------------------------------------------------------- Playing

## Begins a contest with what is planned.
func start_contest() -> void:
	practice = ""
	Settings.set_value("contest/rivals", plan.rivals)
	Settings.set_value("contest/difficulty", plan.difficulty)
	_begin(plan)


## One event alone, with a coach. What is planned for a contest stays as it is.
func start_practice(event_id: String) -> void:
	solo = true
	practice = event_id
	_begin({"rivals": 0, "difficulty": plan.difficulty, "seed": new_seed(), "events": [event_id]})


func _begin(what: Dictionary) -> void:
	_easiest = ""
	if solo and Net.get_state() in ["loading", "in_event"]:      # from the pause: what is on now is thrown away
		_leaving = true
		_event = null
		Net.leave_session()
		_leaving = false
	if solo and Net.get_state() == "offline":
		Net.host_session({"solo": true})
	Net.start_contest(what)
	Net.start_event()


func has_saved() -> bool:
	return Net.get_state() == "offline" and Net.has_method("saved_contests") and not Net.call("saved_contests").is_empty()


## Goes on where a saved contest stopped: alone at once, with friends from the lobby.
func resume_contest(file: String) -> void:
	var error: int = Net.host_session({"resume": file, "solo": true} if solo else {"resume": file})
	if error != OK or Net.contest == null:
		if Net.get_state() != "offline":
			Net.leave_session()
		message = "That contest could not be opened."
		show_page("saved")
		return
	practice = ""
	_easiest = Levels.known(Net.contest.difficulty) if solo else ""
	plan = {"rivals": Net.contest.rivals.size(), "difficulty": Net.contest.difficulty, "seed": Net.contest.contest_seed, "events": Array(Net.contest.events)}
	if solo:
		Net.start_event()
	else:
		show_page("lobby")


## The player's own level. Alone it is the rivals' as well, also in the middle of a contest.
func set_level(level: String) -> void:
	Settings.set_value("gameplay/level", level)
	if solo:
		plan.difficulty = level
		Settings.set_value("contest/difficulty", level)
		if Net.contest != null:
			Net.contest.difficulty = level


func next_event() -> void:
	Net.start_event()


## The same contest from the start, on a new day: the same rivals, with new form.
func again() -> void:
	if practice != "":
		start_practice(practice)
	else:
		start_contest()


func leave(to := "title") -> void:
	_leaving = true
	Audio.leave()
	_event = null
	Net.leave_session()
	_leaving = false
	practice = ""
	show_page(to)


func _on_state(state: String) -> void:
	match state:
		"offline":
			if not _leaving and _name not in ["title", "setup", "saved", "join", "options", "check", "practice"]:
				_event = null
				Audio.leave()
				if message == "":
					message = "The connection to the host was lost."
				show_page("title")
		"lobby":
			# Results arrive just after this, and bring their own page.
			if not solo and _name in ["join", "setup", "results"] and Net.contest == null:
				show_page("lobby")


func _on_result(event_id: String, _results: Array) -> void:
	news = Records.take(Net.contest, event_id, Net.local_entrant_id(), _level, _easiest) if Net.contest != null else {}
	if coach != null and is_instance_valid(coach):
		coach_tries = coach.tries
	if practice != "":
		show_results()
	elif not (before_results.is_valid() and before_results.call()):
		show_results()


func show_results() -> void:
	hud.close()
	Audio.close(Net.contest)
	for key: String in news:
		if news[key].new and news[key].before > 0.0:
			Audio.cue(&"record", {"id": Net.local_entrant_id(), "total": key == "total"})
	var contest: Contest = Net.contest
	var ends: bool = contest.current_event() == "" and contest.events.size() > 1 and contest.entrants().size() > 1
	if practice != "":
		show_page("tried")
	else:
		show_page("ceremony" if ends else "results")


## The host called the event off, or ended the contest.
func _on_cancelled(_why: Variant = null) -> void:
	hud.close()
	Audio.close()
	_event = null
	message = "The host called the event off."
	show_page("lobby" if Net.contest == null or Net.contest.done.is_empty() else "results")


func _event_heading(event_id: String) -> String:
	if practice != "":
		return "Practice: " + Look.event_name(event_id)
	if Net.contest == null or Net.contest.events.size() < 2:
		return Look.event_name(event_id)
	return "%s   Event %d of %d" % [Look.event_name(event_id), Net.contest.events.find(event_id) + 1, Net.contest.events.size()]


static func names_from(entrants: Array) -> Dictionary:
	var out := {}
	var players := 0
	for entrant: Dictionary in entrants:
		var kit := Look.PLAYER_KIT[players % Look.PLAYER_KIT.size()]
		if entrant.kind == "rival":
			kit = Color(str(entrant.get("rival", {}).get("kit", "#aab6c8")))
		else:
			players += 1
		out[int(entrant.id)] = {"name": entrant.name, "country": entrant.get("country", ""), "kit": kit, "mine": entrant.kind == "local"}
	return out


## A line at the top right that goes away by itself.
class Toast extends Control:
	var _text := ""
	var _left_s := 0.0

	func _init() -> void:
		mouse_filter = MOUSE_FILTER_IGNORE

	func say(text: String) -> void:
		_text = text
		_left_s = 4.0
		queue_redraw()

	func _process(delta: float) -> void:
		if _left_s > 0.0:
			_left_s -= delta
			modulate.a = clampf(_left_s * 3.0, 0.0, 1.0)

	func _draw() -> void:
		if _text == "":
			return
		var wide := Look.font("strong").get_string_size(_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 32).x
		Look.sheet(self, Look.slanted(Rect2(size.x - wide - 100, 24, wide + 130, 56)), 61, Look.SUN)
		Look.write(self, _text, size.x - wide - 40, 52, 32, Look.INK, "strong")
