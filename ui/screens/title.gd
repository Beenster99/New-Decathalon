extends Page
## The first screen.


func build() -> void:
	var column := panel(0.45, 0.9)
	var words := str(ProjectSettings.get_setting("application/config/name")).to_upper().split(" ")
	gap(column, 24)
	if words.size() > 1:
		column.add_child(Look.label(" ".join(words.slice(0, -1)), 60, "display", Look.QUIET))
	column.add_child(Look.label(words[-1], 138, "display"))
	var told := screens.message != ""
	column.add_child(Look.note(screens.message if told else "Ten events. Two days. One total.", 0, 32, Look.CHALK if told else Look.QUIET))
	gap(column, 46)
	lane(column, "Compete", _set_up.bind(true), 1)
	lane(column, "Host friends", _set_up.bind(false), 2)
	lane(column, "Join friends", func() -> void: screens.show_page("join"), 3)
	lane(column, "Options", func() -> void: screens.show_page("options"), 4)
	lane(column, "Quit", func() -> void: get_tree().quit(), 5)
	spring(column)
	keys(column, "Version %s" % ProjectSettings.get_setting("application/config/version", ""))


func _set_up(alone: bool) -> void:
	screens.solo = alone
	screens.show_page("setup")


func back() -> void:
	pass
