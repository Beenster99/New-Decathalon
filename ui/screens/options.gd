extends Page
## Sound, picture and play.


func build() -> void:
	var column := panel(0.56)
	heading(column, "Options")
	for pair: Array in [["All sound", "audio/everything"], ["Effects", "audio/effects"], ["Crowd", "audio/crowd"], ["Voices", "audio/voices"], ["Music", "audio/music"]]:
		choice(column, pair[0], range(11), Settings.get_value(pair[1]), func(i: int) -> void: Settings.set_value(pair[1], i), true)
	choice(column, "Rumble", range(11), Settings.get_value("gameplay/rumble"), func(i: int) -> void:
		Settings.set_value("gameplay/rumble", i)
		Pads.now.shake([0.5, 0.8, 0.25]), true)
	_switch(column, "Full screen", "video/fullscreen")
	_switch(column, "V-Sync, for a steady picture", "video/vsync")
	_switch(column, "Lighter tapping", "gameplay/light_tapping")
	_switch(column, "Race your best run", "gameplay/show_ghost")
	gap(column, 8)
	var row := MarginContainer.new()
	row.add_theme_constant_override("margin_left", 28)
	row.add_child(Look.note("Lighter tapping reaches full speed with fewer taps a second.", 0, 26))
	column.add_child(row)
	gap(column, 20)
	lane(column, "Back", back, 0, 40)
	spring(column)
	keys(column, "{back} back")


func _switch(column: Container, title: String, key: String) -> void:
	choice(column, title, ["Off", "On"], 1 if Settings.get_value(key) else 0, func(i: int) -> void: Settings.set_value(key, i == 1))
