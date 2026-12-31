extends Page
## What to play, against how many rivals and how good they are.

var _offers: Array
var _board := Board.new()


func build() -> void:
	_offers = Programme.offers(Programme.playable())
	var column := panel(0.56)
	heading(column, "Set up your contest" if screens.solo else "Set up for friends")
	if screens.solo:
		screens.plan.difficulty = Settings.get_value("gameplay/level")
	level_entry(column, "Level" if screens.solo else "Your level").big = true
	var chosen := 0
	for i in _offers.size():
		if _offers[i].events == screens.plan.events:
			chosen = i
	screens.plan.events = _offers[chosen].events
	choice(column, "Contest", _offers.map(func(o: Dictionary) -> String: return o.name), chosen, func(i: int) -> void: screens.plan.events = _offers[i].events)
	choice(column, "Computer rivals", range(Rivals.MOST + 1), screens.plan.rivals, func(i: int) -> void:
		screens.plan.rivals = i
		_show_field(), true)
	if not screens.solo:
		choice(column, "Rivals' level", Levels.ALL.map(func(id: String) -> String: return Levels.NAMES[id]), maxi(Levels.ALL.find(screens.plan.difficulty), 0), func(i: int) -> void: screens.plan.difficulty = Levels.ALL[i])
	name_entry(column)
	nation_entry(column)
	gap(column, 34)
	_first = lane(column, "Start" if screens.solo else "Open the lobby", _go, 0, 48)
	lane(column, "Draw other rivals", func() -> void:
		screens.plan.seed = Screens.new_seed()
		_show_field(), 0, 34)
	if screens.has_saved():
		lane(column, "Go on with a saved contest", func() -> void: screens.show_page("saved"), 0, 34)
	lane(column, "Back", back, 0, 34)
	if screens.message != "":
		gap(column, 16)
		column.add_child(Look.note(screens.message, 0, 28, Look.BAD))
	spring(column)
	keys(column, "{accept} choose   {back} back")

	var side := plate(0.6)
	side.add_child(Look.label("Your rivals", 38, "strong"))
	_board.size_flags_vertical = SIZE_EXPAND_FILL
	_board.row_most = 44
	_board.empty_text = "Nobody else. It is you against the tables." if screens.solo else "No computer rivals, only your friends."
	side.add_child(_board)
	_show_field()


func _show_field() -> void:
	var rivals := Rivals.pick(screens.plan.rivals, screens.plan.seed)
	_board.show_rows(rivals.map(func(r: Dictionary) -> Dictionary:
		return {"name": r.name, "country": r.country, "cells": [strength(r)]}), [] if rivals.is_empty() else [{"title": "Best at", "width": 170}])


static func strength(rival: Dictionary) -> String:
	var best := "sprint"
	for skill: String in ["jump", "throw", "stamina"]:
		if rival[skill] > rival[best]:
			best = skill
	return {"sprint": "Sprints", "jump": "Jumps", "throw": "Throws", "stamina": "Distance"}[best]


func _go() -> void:
	if screens.solo:
		screens.start_contest()
		return
	if Net.get_state() == "offline":
		var error: int = Net.host_session({})
		if error != OK:
			screens.message = "Playing online is not in this version yet." if error == ERR_UNAVAILABLE else "Hosting did not start. Another program may be using the game's port."
			screens.show_page("setup")
			return
	if screens.page_name() != "lobby":
		screens.show_page("lobby")


func back() -> void:
	screens.show_page("title" if Net.get_state() == "offline" else "lobby")
