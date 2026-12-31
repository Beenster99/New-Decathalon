class_name Page
extends Control
## What every screen shares: a sheet of paper for reading, the stadium behind it, a heading and a column of lanes.

const POOR := 500                      ## points in an event below which an easier level is suggested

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


## Opens a sheet over this page. The page gets the focus back when it closes.
func open(overlay: Overlay) -> void:
	add_child(overlay)


## With a gamepad, the main button on a line of text opens the grid of letters.
func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_A:
		var field := get_viewport().gui_get_focus_owner() as LineEdit
		if field != null and field.has_meta("write"):
			get_viewport().set_input_as_handled()
			(field.get_meta("write") as Callable).call()


## Up from the first line leads to the last one, and down from the last to the first.
func join_ends() -> void:
	var stops := find_children("*", "Control", true, false).filter(func(c: Control) -> bool: return c.focus_mode == FOCUS_ALL and not c is ScrollContainer and not c is Label)
	if stops.size() > 1:
		stops[0].focus_neighbor_top = stops[0].get_path_to(stops[-1])
		stops[-1].focus_neighbor_bottom = stops[-1].get_path_to(stops[0])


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
	var field := entry(column, "Your name", "" if known == "Player" else known, 16, func(text: String) -> void:
		var clean := text.strip_edges()
		Settings.set_value("multiplayer/player_name", clean if clean != "" else "Player"))
	field.placeholder_text = "Player"
	field.set_meta("write", func() -> void: open(LetterGrid.for_name(field.text, 16, write_in.bind(field))))


func write_in(text: String, field: LineEdit) -> void:
	field.text = text
	field.text_changed.emit(text)


## Which nation this player runs for.
func nation_entry(column: Container) -> void:
	var codes := Flags.codes()
	var row := choice(column, "Your nation", codes.map(Flags.name_of), maxi(codes.find(Settings.get_value("multiplayer/country")), 0), func(i: int) -> void:
		Settings.set_value("multiplayer/country", codes[i]))
	row.flags = codes
	row.asked.connect(func() -> void: open(NationPicker.new(codes[row.index], row.pick)))


## What the last result means for the player's records.
func record_line(column: Container, key: String) -> void:
	var news: Dictionary = screens.news.get(key, {})
	if not news.is_empty():
		var words := Records.news_text(key, news)
		column.add_child(Look.label(words, 34, "strong" if news.new else "text", Look.CORAL if news.new else Look.QUIET))


## How hard the game is for this player, with a sentence about each level.
func level_entry(column: Container, title := "Level", do := Callable(), before := "") -> ChoiceRow:
	var note := Look.note(before + Levels.ABOUT[Settings.get_value("gameplay/level")] + ".", 0, 26)
	var row := choice(column, title, Levels.ALL.map(func(id: String) -> String: return Levels.NAMES[id]), Levels.ALL.find(Settings.get_value("gameplay/level")), func(i: int) -> void:
		screens.set_level(Levels.ALL[i])
		note.text = before + Levels.ABOUT[Levels.ALL[i]] + "."
		if do.is_valid():
			do.call())
	var indent := MarginContainer.new()
	indent.add_theme_constant_override("margin_left", 28)
	indent.add_theme_constant_override("margin_top", 4)
	indent.add_theme_constant_override("margin_bottom", 12)
	indent.add_child(note)
	column.add_child(indent)
	return row


## After a poor event an easier level is suggested. points are the event's.
func easier(column: Container, points: int) -> void:
	var at := Levels.ALL.find(Settings.get_value("gameplay/level"))
	if at > 0 and points < POOR:
		column.add_child(Look.note("Too hard? %s may be more fun." % Levels.NAMES[Levels.ALL[at - 1]], 0, 30, Look.CORAL))


## The line at the foot that says which buttons do what.
func keys(column: Container, text: String) -> void:
	column.add_child(PromptLine.new(text))
