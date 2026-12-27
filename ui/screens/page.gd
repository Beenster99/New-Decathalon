class_name Page
extends Control
## What every screen shares: a sheet of paper for reading, the stadium behind it, a heading and a column of lanes.

var screens: Screens
var _first: Control


## Each screen fills itself here.
func build() -> void:
	pass


## Esc, or B on a gamepad.
func back() -> void:
	screens.show_page("title")


func focus_first() -> void:
	if _first != null:
		_first.grab_focus()


## A panel at the left, share of the screen wide, with a slanted right edge. Returns the column to fill.
func panel(share := 0.44) -> VBoxContainer:
	var shade := SlantPanel.new()
	shade.set_anchors_preset(PRESET_FULL_RECT)
	shade.anchor_right = share
	add_child(shade)
	var edges := MarginContainer.new()
	edges.set_anchors_preset(PRESET_FULL_RECT)
	edges.add_theme_constant_override("margin_left", 96)
	edges.add_theme_constant_override("margin_top", 64)
	edges.add_theme_constant_override("margin_bottom", 56)
	edges.add_theme_constant_override("margin_right", 96 if share >= 1.0 else 130)
	shade.add_child(edges)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 0)
	edges.add_child(column)
	return column


## A second sheet at the right for a table. Returns the column to fill.
func plate(from: float) -> VBoxContainer:
	var back_plate := SlantPanel.new()
	back_plate.lean = 0.0
	back_plate.set_anchors_preset(PRESET_FULL_RECT)
	back_plate.anchor_left = from
	back_plate.offset_top = 48
	back_plate.offset_bottom = -48
	back_plate.offset_right = -40
	add_child(back_plate)
	var column := VBoxContainer.new()
	column.set_anchors_preset(PRESET_FULL_RECT)
	column.offset_left = 28
	column.offset_right = -28
	column.offset_top = 22
	column.offset_bottom = -22
	back_plate.add_child(column)
	return column


func heading(column: Container, text: String, under := "") -> void:
	column.add_child(Look.label(text, 88, "display"))
	if under != "":
		column.add_child(Look.note(under))
	gap(column, 28)


func gap(column: Container, tall: float) -> void:
	var space := Control.new()
	space.custom_minimum_size.y = tall
	column.add_child(space)


## Pushes what follows to the bottom of the column.
func spring(column: Container) -> void:
	var space := Control.new()
	space.size_flags_vertical = SIZE_EXPAND_FILL
	column.add_child(space)


func lane(column: Container, text: String, do: Callable, number := 0, size_px := 44) -> LaneButton:
	var out := LaneButton.new(text, number, size_px)
	out.pressed.connect(do)
	column.add_child(out)
	if _first == null:
		_first = out
	return out


func choice(column: Container, text: String, options: Array, at: int, do: Callable, pips := false) -> ChoiceRow:
	var out := ChoiceRow.new(text, options, at, pips)
	out.picked.connect(do)
	column.add_child(out)
	if _first == null:
		_first = out
	return out


func entry(column: Container, title: String, value: String, most: int, do: Callable) -> LineEdit:
	var row := HBoxContainer.new()
	row.custom_minimum_size.y = 74
	row.add_theme_constant_override("separation", 0)
	var title_label := Look.label(title, 32, "text", Look.QUIET)
	title_label.size_flags_horizontal = SIZE_EXPAND_FILL
	title_label.size_flags_stretch_ratio = 0.38
	var indent := Control.new()
	indent.custom_minimum_size.x = 28
	row.add_child(indent)
	row.add_child(title_label)
	var field := LineEdit.new()
	field.text = value
	field.max_length = most
	field.add_theme_font_override("font", Look.font("strong"))
	field.add_theme_font_size_override("font_size", 34)
	field.size_flags_horizontal = SIZE_EXPAND_FILL
	field.size_flags_stretch_ratio = 0.6
	field.size_flags_vertical = SIZE_SHRINK_CENTER
	field.text_changed.connect(do)
	row.add_child(field)
	column.add_child(row)
	if _first == null:
		_first = field
	return field


func name_entry(column: Container) -> void:
	var known: String = Settings.get_value("multiplayer/player_name")
	entry(column, "Your name", "" if known == "Player" else known, 16, func(text: String) -> void:
		var clean := text.strip_edges()
		Settings.set_value("multiplayer/player_name", clean if clean != "" else "Player")).placeholder_text = "Player"


## Which nation this player runs for.
func nation_entry(column: Container) -> void:
	var codes := Flags.codes()
	var row := choice(column, "Your nation", codes.map(Flags.name_of), maxi(codes.find(Settings.get_value("multiplayer/country")), 0), func(i: int) -> void:
		Settings.set_value("multiplayer/country", codes[i]))
	row.flags = codes


## The line at the foot that says which keys do what.
func keys(column: Container, text: String) -> void:
	column.add_child(Look.label(text, 24, "text", Look.QUIET))
