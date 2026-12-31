extends Page
## The official result of the event just finished, and the standing of the contest.

var _event_id := ""
var _totals := false
var _board := Board.new()
var _title: Label
var _turn: LaneButton


func build() -> void:
	var contest: Contest = Net.contest
	_event_id = contest.done.keys()[-1]
	var over := contest.current_event() == ""
	var several := contest.events.size() > 1
	var column := panel(1.0)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 80)
	row.size_flags_vertical = SIZE_EXPAND_FILL
	column.add_child(row)

	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 0)
	left.custom_minimum_size.x = 620
	row.add_child(left)
	left.add_child(Look.label(Look.event_name(_event_id), 44, "strong", Look.QUIET))
	var rows := event_rows(contest, _event_id, screens.names)
	var mine := {}
	for each: Dictionary in rows:
		if each.id == Net.local_entrant_id():
			mine = each
	if mine.is_empty():
		left.add_child(Look.label("No result", 100, "display"))
	elif mine.good:
		left.add_child(Look.label(Scoring.mark_text(_event_id, mine.mark), 128, "display"))
		left.add_child(Look.label("%d points" % mine.points if rows.size() == 1 else "%s of %d with %d points" % [Look.place(mine.rank), rows.size(), mine.points], 40, "strong"))
	else:
		left.add_child(Look.label(mine.cells[0], 100, "display"))
		left.add_child(Look.label("0 points this time", 40, "strong"))
	record_line(left, _event_id)
	if screens.news.has("total"):
		record_line(left, "total")
	if several:
		for standing: Dictionary in contest.standings():
			if standing.id == Net.local_entrant_id():
				left.add_child(Look.label("%s overall, %s points after %d of %d" % [Look.place(standing.place), Look.thousands(standing.total), contest.done.size(), contest.events.size()], 32, "text", Look.QUIET))
	easier(left, mine.get("points", 0))
	gap(left, 34)
	if not (screens.solo or Net.is_host()):
		left.add_child(Look.note("The host decides what comes next." if over else "The host starts the next event."))
		gap(left, 20)
	elif over:
		lane(left, "Go again", screens.again)
		lane(left, "Change the contest", _change, 0, 36)
	else:
		lane(left, "Next: " + Look.event_name(contest.current_event()), screens.next_event)
	if not screens.solo and Net.is_host() and Net.has_method("return_to_lobby"):
		lane(left, "Back to the lobby", _to_lobby, 0, 36)
	if several:
		_turn = lane(left, "Show the overall standings", _swap, 0, 36)
	level_entry(left, "Level")
	lane(left, "Leave", screens.leave, 0, 36)

	var right := VBoxContainer.new()
	right.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(right)
	_title = Look.label("", 38, "strong")
	right.add_child(_title)
	_board.size_flags_vertical = SIZE_EXPAND_FILL
	right.add_child(_board)
	_totals = over and several
	_fill()


func _swap() -> void:
	_totals = not _totals
	_fill()


func _fill() -> void:
	if _turn != null:
		_turn.text = "Show this event" if _totals else "Show the overall standings"
		_turn.queue_redraw()
	if _totals:
		_title.text = "Final standings" if Net.contest.current_event() == "" else "Overall standings"
		_board.show_rows(total_rows(Net.contest, screens.names), [{"title": "Behind", "width": 150}, {"title": "Total", "width": 150}])
	else:
		_title.text = "Results"
		_board.show_rows(event_rows(Net.contest, _event_id, screens.names), [{"title": "Mark", "width": 190}, {"title": "Points", "width": 130}])


func _to_lobby() -> void:
	Net.call("return_to_lobby")
	screens.show_page("lobby")


func _change() -> void:
	if screens.solo:
		screens.leave("setup")
	else:
		screens.show_page("setup")


## Esc does nothing here, because leaving throws the contest away.
func back() -> void:
	pass


## The rows of one event. Equal marks share a place, and somebody without a mark has none.
static func event_rows(contest: Contest, event_id: String, names: Dictionary) -> Array:
	var out := []
	for result: Dictionary in contest.done[event_id]:
		var good: bool = result.status == SportEvent.OK
		var rank := out.size() + 1
		if good and not out.is_empty() and out[-1].mark == result.mark:
			rank = out[-1].rank
		var who: Dictionary = names.get(int(result.id), {"name": "Athlete", "country": "", "kit": Look.QUIET, "mine": false})
		out.append({"id": result.id, "rank": rank if good else "", "mark": result.mark, "good": good, "points": result.points, "name": who.name,
			"country": who.country, "mine": who.mine, "faint": not good,
			"cells": [Scoring.mark_text(event_id, result.mark) if good else no_mark(event_id, result.status), str(result.points)]})
	return out


static func total_rows(contest: Contest, names: Dictionary) -> Array:
	var out := []
	var best := 0
	for standing: Dictionary in contest.standings():
		best = maxi(best, standing.total)
		var who: Dictionary = names.get(int(standing.id), {"kit": Look.QUIET, "mine": false})
		out.append({"id": standing.id, "rank": standing.place, "name": standing.name, "country": standing.country, "mine": who.mine, "faint": standing.get("away", false),
			"cells": ["" if standing.total == best else "−" + Look.thousands(best - standing.total), Look.thousands(standing.total)]})
	return out


static func no_mark(event_id: String, status: String) -> String:
	if status == SportEvent.DID_NOT_FINISH:
		return "Did not finish"
	return "False start" if Scoring.is_race(event_id) else "No mark"
