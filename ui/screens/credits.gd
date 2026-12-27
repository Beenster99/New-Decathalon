extends Page
## What the game is made with, and the licences that must come with it. CREDITS.md has the full list for the code.

const WITH := [
	["Engine", "Godot Engine with Jolt Physics, MIT licence"],
	["Flags", "The country-flags project, from Wikimedia Commons, public domain"],
	["Figures", "Movement worked out on the MakeHuman base mesh, CC0"],
	["Lettering", "Barlow Condensed, Oswald and Inter, SIL Open Font Licence"],
	["Voices, crowd and gun", "Made with ElevenLabs, with stock voices"],
	["Music and other sounds", "Composed for this game"],
	["Pictures", "Drawn for this game"]]

var _scroll := ScrollContainer.new()


func build() -> void:
	var column := panel(0.5)
	heading(column, "Credits")
	for row: Array in WITH:
		column.add_child(Look.label(row[0], 32, "strong"))
		column.add_child(Look.note(row[1], 0, 28))
		gap(column, 12)
	column.add_child(Look.note("The athletes, stadium and sponsors are invented. The nations and their flags are real.", 0, 28, Look.INK))
	spring(column)
	lane(column, "Back", back, 0, 40)
	keys(column, "Up and Down move through the licences.")

	var right := plate(0.56)
	right.add_child(Look.label("Licences", 38, "strong"))
	_scroll.size_flags_vertical = SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right.add_child(_scroll)
	var text := Label.new()
	text.text = _licences()
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.size_flags_horizontal = SIZE_EXPAND_FILL
	text.add_theme_font_size_override("font_size", 22)
	_scroll.add_child(text)


static func _licences() -> String:
	var out := "Godot Engine\n\n" + Engine.get_license_text().strip_edges() + "\n\n\nParts of the engine\n\n"
	for part: Dictionary in Engine.get_copyright_info():
		for piece: Dictionary in part.parts:
			out += "%s: %s. %s\n" % [part.name, ", ".join(piece.copyright), piece.license]
	var texts := Engine.get_license_info()
	for title: String in texts:
		out += "\n\n%s\n\n%s\n" % [title, str(texts[title]).strip_edges()]
	return out + "\n\nBarlow Condensed\n\n" + FileAccess.get_file_as_string("res://ui/fonts/OFL.txt").strip_edges()


func _input(event: InputEvent) -> void:
	var way := Input.get_axis("ui_up", "ui_down") if event.is_action_pressed("ui_up", true) or event.is_action_pressed("ui_down", true) else 0.0
	if way != 0.0:
		_scroll.scroll_vertical += int(signf(way) * 120.0)
		get_viewport().set_input_as_handled()
