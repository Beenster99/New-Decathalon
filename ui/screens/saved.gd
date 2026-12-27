extends Page
## Contests that were left before the end: the saves at the left, and who was in the chosen one at the right.

const MOST := 8

var _saves: Array = []
var _at := 0
var _title: Label
var _about: Label
var _board: Board


func build() -> void:
	_saves = Net.call("saved_contests").slice(0, MOST) if screens.has_saved() else []
	var column := panel(0.52)
	heading(column, "Saved contests")
	for i in _saves.size():
		var button := lane(column, title_of(_saves[i]), _go_on.bind(i), 0, 38)
		button.focus_entered.connect(func() -> void: _show(i))
	if _saves.is_empty():
		column.add_child(Look.note("Nothing is saved now."))
	gap(column, 20)
	lane(column, "Back", back, 0, 36)
	if screens.message != "":
		gap(column, 16)
		column.add_child(Look.note(screens.message, 0, 28, Look.BAD))
	spring(column)
	keys(column, "{accept} go on   {remove} delete for good   {back} back")
	if _saves.is_empty():
		return
	var side := plate(0.57)
	_title = Look.label("", 38, "strong")
	_about = Look.note("", 0, 30)
	_board = Board.new()
	side.add_child(_title)
	side.add_child(_about)
	gap(side, 16)
	_board.size_flags_vertical = SIZE_EXPAND_FILL
	_board.row_most = 60
	side.add_child(_board)
	_show(0)


func _show(at: int) -> void:
	_at = at
	var save: Dictionary = _saves[at]
	_title.text = "Next: " + Look.event_name(str(save.next_event))
	var many := int(save.get("rivals", 0))
	_about.text = "Last played %s, with %s" % [when_text(save.when), "no computer rivals" if many == 0 else "%d computer rival%s" % [many, "" if many == 1 else "s"]]
	_board.show_rows(Array(save.players).map(func(player: String) -> Dictionary: return {"name": player}))


## "Decathlon, 4 of 10 done"
static func title_of(save: Dictionary) -> String:
	var all := int(save.events)
	return "%s, %d of %d done" % ["Decathlon" if all == Scoring.ORDER.size() else "%d events" % all, save.events_done, all]


## when is in seconds since 1970.
static func when_text(when: float) -> String:
	var local := int(when) + int(Time.get_time_zone_from_system().bias) * 60
	var at := Time.get_datetime_dict_from_unix_time(local)
	const MONTHS := ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]
	return "on %d %s at %02d:%02d" % [at.day, MONTHS[at.month - 1], at.hour, at.minute]


func _go_on(at: int) -> void:
	screens.resume_contest(_saves[at].file)


func _input(event: InputEvent) -> void:
	var wanted: bool = event is InputEventKey and event.keycode == KEY_DELETE and not event.echo or event is InputEventJoypadButton and event.button_index == JOY_BUTTON_X
	if wanted and event.is_pressed() and not _saves.is_empty():
		get_viewport().set_input_as_handled()
		Net.call("forget_contest", _saves[_at].file)
		screens.show_page("saved")


func back() -> void:
	screens.show_page("setup")
