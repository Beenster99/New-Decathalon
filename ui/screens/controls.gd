extends Page
## Which buttons run, jump and open the menu. Choosing a place and pressing a button puts it there.

const ASK_S := 6.0                      ## without an answer nothing changes
const ACTIONS := ["step_left", "step_right", "action", "menu"]

var _device := "pad"
var _cells := {}                        ## [action, place] -> Cell
var _asking: Cell
var _left_s := 0.0
var _quiet_s := 0.0
var _which: ChoiceRow
var _notice: PromptLine


func build() -> void:
	_device = "keys" if Prompts.kind() == "keyboard" else "pad"
	var column := panel(0.66)
	heading(column, "Buttons", "Choose a place, then press the button you want there.")
	_which = choice(column, "Change", ["Gamepad", "Keyboard"], 1 if _device == "keys" else 0, func(i: int) -> void:
		_device = ["pad", "keys"][i]
		_fill())
	gap(column, 16)
	for action: String in ACTIONS:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 18)
		var name_label := Look.label(Settings.ACTION_NAMES[action], 34, "strong")
		name_label.custom_minimum_size = Vector2(360, 92)
		name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row.add_child(name_label)
		for place in Settings.MOST_BUTTONS:
			var cell := Cell.new()
			cell.action = action
			cell.place = place
			cell.pressed.connect(_ask.bind(cell))
			_cells[[action, place]] = cell
			row.add_child(cell)
		column.add_child(row)
	_first = _cells[["step_left", 0]]
	_which.focus_neighbor_bottom = _which.get_path_to(_first)
	for place in Settings.MOST_BUTTONS:
		_cells[["step_left", place]].focus_neighbor_top = _cells[["step_left", place]].get_path_to(_which)
	gap(column, 14)
	_notice = PromptLine.new("", 32, Look.CORAL)
	column.add_child(_notice)
	gap(column, 10)
	lane(column, "Back to the usual buttons", _reset, 0, 36)
	lane(column, "Back", back, 0, 36)
	spring(column)
	keys(column, "{accept} change   {remove} take away   {back} back")
	_fill()


func _fill() -> void:
	for at: Array in _cells:
		var list: Array = Settings.buttons(_device, at[0])
		var cell: Cell = _cells[at]
		cell.device = _device
		cell.code = list[at[1]] if at[1] < list.size() else -1
		cell.queue_redraw()


func _say(text: String) -> void:
	_notice.text = text


func _reset() -> void:
	Settings.set_value("controls/" + _device, (Settings.PAD if _device == "pad" else Settings.KEYS).duplicate(true))
	_fill()
	_say("The usual buttons are back.")


func _ask(cell: Cell) -> void:
	if cell.code == Settings.FIXED[_device]:
		_say("That button always opens the menu.")
		return
	_asking = cell
	_left_s = ASK_S
	cell.asking = true
	cell.queue_redraw()
	Pads.now.in_menus = false              # the D-pad is an answer now, not a way about
	_say("Press the button you want. {#%d} leaves it as it is." % Settings.FIXED[_device] if (_device == "keys") == (Prompts.kind() == "keyboard") else "Press the %s you want." % ("key" if _device == "keys" else "gamepad button"))


func _answer(code: int) -> void:
	if code != Settings.FIXED[_device]:
		_say(Settings.bind(_device, _asking.action, _asking.place, code))
	else:
		_say("")
	_stop()
	Audio.cue(&"ui_choose")


func _stop() -> void:
	_asking.asking = false
	_asking = null
	_quiet_s = 0.4
	_fill()


func _process(delta: float) -> void:
	if _asking != null:
		_left_s -= delta
		if _left_s <= 0.0:
			_say("")
			_stop()
	elif _quiet_s > 0.0:                   # until the finger is off the D-pad again
		_quiet_s -= delta
		if _quiet_s <= 0.0:
			Pads.now.in_menus = true


func _exit_tree() -> void:
	Pads.now.in_menus = true


func _input(event: InputEvent) -> void:
	if _asking == null:
		var wanted: bool = event is InputEventKey and event.keycode == KEY_DELETE and not event.echo or event is InputEventJoypadButton and event.button_index == JOY_BUTTON_X
		var at := get_viewport().gui_get_focus_owner() as Cell
		if wanted and event.is_pressed() and at != null and at.code >= 0:
			get_viewport().set_input_as_handled()
			_say(Settings.unbind(_device, at.action, at.place))
			_fill()
		return
	get_viewport().set_input_as_handled()
	if event is InputEventKey and event.pressed and not event.echo:
		if _device == "keys":
			_answer(event.physical_keycode if event.physical_keycode != 0 else event.keycode)
		elif event.keycode == KEY_ESCAPE:
			_say("")
			_stop()
	elif event is InputEventJoypadButton and event.pressed:
		if _device == "pad":
			_answer(event.button_index)
		elif event.button_index == JOY_BUTTON_START:
			_say("")
			_stop()
	elif event is InputEventJoypadMotion and _device == "pad" and event.axis in Pads.TRIGGERS and event.axis_value > 0.6:
		_answer(Settings.TRIGGER + event.axis)


func back() -> void:
	screens.show_page("pause" if screens.event_is_on() else "options")


## One place for a button.
class Cell extends Button:
	var action := ""
	var place := 0
	var code := -1
	var device := "pad"
	var asking := false

	func _init() -> void:
		custom_minimum_size = Vector2(190, 84)
		size_flags_vertical = SIZE_SHRINK_CENTER
		for state: String in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
			add_theme_stylebox_override(state, StyleBoxEmpty.new())
		mouse_entered.connect(grab_focus)
		focus_entered.connect(func() -> void:
			Audio.cue(&"ui_move")
			queue_redraw())
		focus_exited.connect(queue_redraw)

	func _ready() -> void:
		Pads.now.changed.connect(queue_redraw)

	func _draw() -> void:
		var fill := Look.CORAL if asking else (Look.SUN if has_focus() else Color.WHITE)
		Look.inked(self, Look.squared(Rect2(3, 3, size.x - 6, size.y - 6)), fill, 3 + place, 3.0)
		var middle := size.y / 2.0
		if asking:
			Look.write(self, "Press", size.x / 2.0, middle, 32, Color.WHITE, "strong", HORIZONTAL_ALIGNMENT_CENTER)
		elif code >= 0:
			var wide := Prompts.device_button_width(device, code, 52)
			Prompts.device_button(self, device, code, size.x / 2.0 - wide / 2.0, middle, 52)
