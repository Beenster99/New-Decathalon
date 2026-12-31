extends Page
## Where friends gather: the room code, who is here, and what will be played.

var _board := Board.new()
var _code: Label
var _link: Label
var _plan: Label
var _go: LaneButton
var _start := ""               ## what the host's first button says when all are ready
var _ready_now := false
var _shown_code := ""
var _notice: Label
var _out: HBoxContainer        ## one button for each guest, for the host only


func build() -> void:
	var host: bool = Net.is_host()
	var column := panel(0.46)
	column.add_child(Look.label("Lobby", 88, "display"))
	if host:
		column.add_child(Look.label("Give friends this room code", 30, "text", Look.QUIET))
		_code = Look.label("", 96, "strong")
		column.add_child(_code)
		_link = Look.note("", 0, 26)
		column.add_child(_link)
	else:
		column.add_child(Look.note("You are in. The host starts the contest when everyone is ready."))
	gap(column, 22)
	_plan = Look.note("", 0, 32, Look.INK)
	column.add_child(_plan)
	gap(column, 22)
	if host:
		var begun: bool = Net.contest != null
		_start = "Go on with the contest" if begun else "Start the contest"
		_go = lane(column, _start, screens.next_event if begun else screens.start_contest, 0, 48)
		lane(column, "Copy the room code", _copy.bind(false), 0, 34)
		if Net.has_method("get_host_link"):
			lane(column, "Copy the long code", _copy.bind(true), 0, 34)
		if not begun:
			lane(column, "Change the contest", func() -> void: screens.show_page("setup"), 0, 34)
	else:
		_go = lane(column, "I'm ready", _toggle_ready, 0, 48)
	level_entry(column, "Your level")
	lane(column, "Leave", screens.leave, 0, 34)
	if host and Net.has_method("remove_player"):
		_out = HBoxContainer.new()
		column.add_child(_out)
	gap(column, 14)
	_notice = Look.note(screens.message, 0, 26)
	column.add_child(_notice)

	var side := plate(0.5)
	_board.size_flags_vertical = SIZE_EXPAND_FILL
	_board.row_most = 74
	side.add_child(_board)

	Net.roster_changed.connect(_refresh)
	if Net.has_signal("host_link_changed"):
		Net.connect("host_link_changed", _link_changed)
	if Net.has_signal("options_changed"):
		Net.connect("options_changed", _refresh)
	if Net.has_signal("notice"):
		Net.connect("notice", _tell)
	if host and Net.has_method("set_options"):
		Net.call("set_options", screens.plan)
	_refresh()


func _link_changed(_status: String, _text: String) -> void:
	_refresh()


func _tell(text: String) -> void:
	_notice.text = text


func _refresh() -> void:
	if not is_inside_tree():
		return                     # closed, and gone at the end of this frame
	var seats: Array = Net.get_roster()
	var rows := []
	for i in Net.MAX_PLAYERS:
		if i < seats.size():
			var seat: Dictionary = seats[i]
			var state := "Host" if seat.is_host else ("Ready" if seat.ready else "Not ready")
			if not seat.connected:
				state = "Coming back"
			elif seat.get("waiting", false):
				state = "Joins next"
			rows.append({"rank": i + 1, "name": seat.name, "country": seat.get("country", ""), "mine": seat.is_local, "faint": not seat.connected,
				"cells": [Levels.NAMES[Levels.of(seat)], "%d ms" % seat.ping_ms if int(seat.get("ping_ms", 0)) > 0 else "", state]})
		else:
			rows.append({"rank": i + 1, "name": "Free lane", "faint": true})
	_board.show_rows(rows, [{"title": "Level", "width": 130}, {"title": "Delay", "width": 115}, {"title": "", "width": 170}])
	var plan: Dictionary = screens.plan
	if not Net.is_host() and Net.has_method("get_options"):
		plan = Net.call("get_options")
	_plan.text = describe(plan)
	if Net.contest != null and not Net.contest.done.is_empty():
		_plan.text += "\n%d of %d events done. Next: %s" % [Net.contest.done.size(), Net.contest.events.size(), Look.event_name(Net.contest.current_event())]
	if _code != null:
		_shown_code = str(Net.call("get_join_code")) if Net.has_method("get_join_code") else ""
		_code.text = _shown_code if _shown_code != "" else "One moment"
		if Net.has_method("get_host_link"):
			_link.text = Net.call("get_host_link").get("text", "")
		var waiting := seats.filter(func(s: Dictionary) -> bool: return s.connected and not s.is_host and not s.ready).size()
		_go.text = _start if waiting == 0 else "Start without waiting for %d" % waiting
		_go.queue_redraw()
	if _out != null:
		var guests := seats.filter(func(s: Dictionary) -> bool: return not s.is_host)
		var shown := _out.get_children().map(func(b: Node) -> int: return b.get_meta("id"))
		if shown != guests.map(func(s: Dictionary) -> int: return s.id):
			for old in _out.get_children():
				_out.remove_child(old)
				old.queue_free()
			for seat: Dictionary in guests:
				var button := LaneButton.new("Remove " + Look.fit(seat.name, Look.font("strong"), 24, 130), 0, 24)
				button.custom_minimum_size.x = 0
				button.size_flags_horizontal = SIZE_EXPAND_FILL
				button.set_meta("id", seat.id)
				button.pressed.connect(func() -> void: Net.call("remove_player", seat.id))
				_out.add_child(button)


static func describe(plan: Dictionary) -> String:
	if plan.get("events", []).is_empty():
		return ""
	var many := int(plan.get("rivals", 0))
	var others := "no computer rivals" if many == 0 else "%d computer rival%s at %s level" % [many, "" if many == 1 else "s", Levels.known(plan.get("difficulty"))]
	return "%s, %s" % [Programme.name_of(Array(plan.events)), others]


func _copy(long: bool) -> void:
	var text := str(Net.call("get_host_link").get("long_code", "")) if long else _shown_code
	if text == "":
		_notice.text = "The code is not ready yet."
		return
	DisplayServer.clipboard_set(text)
	_notice.text = "Copied. The long code holds this computer's address, so give it only to friends." if long else "Copied."


func _toggle_ready() -> void:
	_ready_now = not _ready_now
	if Net.has_method("set_ready"):
		Net.call("set_ready", _ready_now)
	_go.text = "Wait, I'm not ready" if _ready_now else "I'm ready"
	_go.queue_redraw()


## Leaving a lobby full of friends by a slip of Esc would be a pity, so Esc only moves to Leave.
func back() -> void:
	for button in find_children("*", "Button", true, false):
		if button.text == "Leave":
			button.grab_focus()
