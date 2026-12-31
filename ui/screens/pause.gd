extends Page
## Over the event. Alone the event stands still; with friends it goes on.


func build() -> void:
	var column := panel(0.42)
	heading(column, "Paused" if screens.solo else "Menu", "" if screens.solo else "The event goes on while this is open.")
	lane(column, "Carry on", back)
	lane(column, "How to play", func() -> void: screens.show_page("help"), 0, 44 if screens.solo else 36)
	lane(column, "Change the buttons", func() -> void: screens.show_page("controls"), 0, 44 if screens.solo else 36)
	if screens.solo:
		lane(column, "Start again" if screens.practice != "" else "Start the contest again", screens.again)
	elif Net.is_host() and Net.has_method("cancel_event"):
		lane(column, "Stop waiting for the others", _do.bind("end_waiting"), 0, 36)
		lane(column, "Call this event off", _do.bind("cancel_event"), 0, 36)
		lane(column, "End the contest for everyone", _do.bind("return_to_lobby"), 0, 36)
	level_entry(column, "Level", Callable(), "From the next event on. ")
	lane(column, "Leave", screens.leave, 0, 44 if screens.solo else 36)
	if screens.message != "":
		gap(column, 24)
		column.add_child(Look.note(screens.message, 0, 32, Look.BAD))
	spring(column)
	keys(column, "{accept} choose   {back} carry on")


func _do(what: String) -> void:
	screens.close_page()
	Net.call(what)


func back() -> void:
	screens.close_page()
