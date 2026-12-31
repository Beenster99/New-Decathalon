extends Page
## Typing a friend's room code, and what is happening while the two computers find each other.

var _code: LineEdit
var _tell: Label
var _join: LaneButton


func build() -> void:
	var column := panel(0.52)
	heading(column, "Join friends", "Ask the host for the room code on their screen. Capital letters and dashes don't matter.")
	name_entry(column)
	nation_entry(column)
	level_entry(column, "Your level")
	_code = entry(column, "Room code", "", 400, func(_text: String) -> void: _update())
	_code.placeholder_text = "Ten letters and numbers"
	_code.set_meta("write", func() -> void: open(LetterGrid.for_code(_code.text, func(text: String) -> void:
		write_in(text.left(5) + "-" + text.substr(5) if text.length() == RoomCode.LENGTH else text, _code)
		if not _join.disabled:
			_join.grab_focus())))
	_code.text_submitted.connect(func(_text: String) -> void: _go())
	_first = _code
	gap(column, 30)
	_join = lane(column, "Join", _go, 0, 48)
	lane(column, "Test my connection", func() -> void: screens.show_page("check"), 0, 34)
	lane(column, "Back", back, 0, 34)
	gap(column, 24)
	_tell = Look.note(screens.message, 0, 30, Look.INK)
	column.add_child(_tell)
	spring(column)
	keys(column, "{accept} choose   {back} back")
	Net.join_failed.connect(_failed)
	if Net.has_signal("connection_progress"):
		Net.connect("connection_progress", _progress)
	_update()


func _busy() -> bool:
	return Net.get_state() == "joining"


func _update() -> void:
	_join.disabled = _busy() or _code.text.strip_edges() == ""
	_join.queue_redraw()


func _go() -> void:
	if _join.disabled:
		return
	screens.solo = false
	_say("Looking for the host", Look.INK)
	Net.join_session(_code.text.strip_edges())
	_update()


func _progress(text: String) -> void:
	_say(text, Look.INK)


func _failed(reason: String) -> void:
	_say(reason, Look.BAD)
	_update()


func _say(text: String, colour: Color) -> void:
	_tell.text = text
	_tell.add_theme_color_override("font_color", colour)


func back() -> void:
	if _busy():
		Net.leave_session()
	screens.show_page("title")
