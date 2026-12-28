extends Page
## The first screen.


func build() -> void:
	var column := panel(0.45)
	gap(column, 8)
	column.add_child(TitleSign.new())
	gap(column, 14)
	var told := screens.message != ""
	column.add_child(Look.note(screens.message if told else "Ten events. Two days. One total.", 0, 32, Look.INK if told else Look.QUIET))
	gap(column, 36)
	lane(column, "Compete", _set_up.bind(true), 1, 40)
	lane(column, "Practice", screens.show_page.bind("practice"), 2, 40)
	lane(column, "Host friends", _set_up.bind(false), 3, 40)
	lane(column, "Join friends", screens.show_page.bind("join"), 4, 40)
	lane(column, "How to play", screens.show_page.bind("help"), 5, 40)
	lane(column, "Options", screens.show_page.bind("options"), 6, 40)
	lane(column, "Credits", screens.show_page.bind("credits"), 7, 40)
	lane(column, "Quit", func() -> void: get_tree().quit(), 8, 40)
	spring(column)
	var foot := HBoxContainer.new()
	column.add_child(foot)
	var prompt := PromptLine.new("{accept} choose")
	prompt.size_flags_horizontal = SIZE_EXPAND_FILL
	foot.add_child(prompt)
	foot.add_child(Look.label("Version %s" % ProjectSettings.get_setting("application/config/version", ""), 24, "text", Look.QUIET))


func _set_up(alone: bool) -> void:
	screens.solo = alone
	screens.show_page("setup")


func back() -> void:
	pass


## The game's name, lettered by hand.
class TitleSign extends Control:
	func _init() -> void:
		custom_minimum_size = Vector2(640, 216)

	func _draw() -> void:
		var words := str(ProjectSettings.get_setting("application/config/name")).to_upper().split(" ")
		var first := " ".join(words.slice(0, -1))
		var face := Look.font("display")
		if first != "":
			var wide := face.get_string_size(first, HORIZONTAL_ALIGNMENT_LEFT, -1, 58).x
			Look.inked(self, Look.slanted(Rect2(4, 4, wide + 46, 66)), Look.SUN, 21, 4.0)
			Look.write(self, first, 32, 37, 58, Look.INK, "display")
		var last := words[-1]
		var size_px := 150
		while face.get_string_size(last, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x > size.x - 14 and size_px > 40:
			size_px -= 2
		var line := 78.0 + face.get_ascent(size_px) * 0.86
		draw_string_outline(face, Vector2(-4, line + 9), last, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, 18, Look.INK)
		draw_string_outline(face, Vector2(4, line), last, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, 18, Look.INK)
		draw_string(face, Vector2(4, line), last, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, Look.CORAL)
