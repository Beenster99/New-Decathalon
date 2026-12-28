class_name Hud
extends CanvasLayer
## What a player sees during an event: its name and attempt, one large line, a hint, meters, and how the others stand.
## It draws SportEvent.hud() and never asks which event is running. say() shows two lines without any event.

const BOARD_MOST := 8

var _face := Face.new()


func _ready() -> void:
	if Net.has_signal("attempt_received"):
		Net.connect("attempt_received", func(id: int, attempt: Dictionary) -> void:
			if _face.event != null:
				_face._on_attempt(id, attempt))
	_face.set_anchors_preset(Control.PRESET_FULL_RECT)
	_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_face)


## A coach's tip, shown under the hint until it is "".
var tip := "":
	set(value):
		if value != tip:
			tip = value
			_face.tip = value
			_face.queue_redraw()


func say(big: String, small := "") -> void:
	_face.told = {"title": big, "hint": small}
	_face.queue_redraw()


## Draws SportEvent.hud(). Called every frame.
func show_event(told: Dictionary) -> void:
	_face.told = told
	_face.queue_redraw()


## A new event begins. names comes from Screens.names_from().
func open(event: SportEvent, names: Dictionary, heading: String) -> void:
	_face.open(event, names, heading)


## The event is over, and its display goes.
func close() -> void:
	_face.event = null
	_face.told = {}
	_face.queue_redraw()


func board_rows() -> Array:
	return _face.board_rows()


class Face extends Control:
	var told := {}
	var tip := ""
	var event: SportEvent
	var names := {}
	var heading := ""
	var _best := {}          # entrant id -> its best attempt so far
	var _out := {}           # entrants without a mark yet, and why

	func open(new_event: SportEvent, new_names: Dictionary, new_heading: String) -> void:
		event = new_event
		names = new_names
		heading = new_heading
		told = {}
		_best = {}
		_out = {}
		event.attempt_ended.connect(_on_attempt)

	func _on_attempt(id: int, attempt: Dictionary) -> void:
		if event == null:
			return                           # rivals finish their round after the results
		if attempt.status != SportEvent.OK:
			if not _best.has(id):
				_out[id] = "Foul"
			return
		_out.erase(id)
		var race := Scoring.is_race(event.event_id())
		if not _best.has(id) or (attempt.mark < _best[id] if race else attempt.mark > _best[id]):
			_best[id] = attempt.mark

	## Before the gun, the start list by lane. Then those with marks first, best on top, then those still on their way by the distance they have covered.
	func board_rows() -> Array:
		if not is_instance_valid(event):
			return []
		var id_of := event.event_id()
		var race := Scoring.is_race(id_of)
		for result: Dictionary in event.results():   # remote athletes' final marks come this way
			if result.status == SportEvent.OK:
				_best[int(result.id)] = result.mark
				_out.erase(int(result.id))
			elif not _best.has(int(result.id)) and not _out.has(int(result.id)):
				_out[int(result.id)] = "Did not finish" if result.status == SportEvent.DID_NOT_FINISH else ("False start" if race else "No mark")
		var rows := []
		for entrant: Dictionary in event.entrants:
			var id := int(entrant.id)
			var who: Dictionary = names.get(id, {"name": entrant.name, "country": "", "kit": Look.QUIET, "mine": entrant.kind == "local"})
			var row := {"id": id, "name": who.name, "country": who.country, "kit": who.kit, "mine": who.mine, "cells": [""], "sort": 1e9, "faint": false}
			if _best.has(id):
				row.sort = _best[id] if race else -_best[id]
				row.cells = [Scoring.mark_text(id_of, Scoring.rounded(id_of, _best[id]))]
			elif _out.has(id):
				row.sort = 2e9
				row.cells = [_out[id]]
				row.faint = true
			elif race and event.clock_s <= 0.0:
				row.sort = float(entrant.get("lane", 0))
			elif race:
				row.sort = 1e6 - float(event.entrant_state(id).get("d", 0.0))
			rows.append(row)
		rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.sort < b.sort if a.sort != b.sort else a.id < b.id)
		for i in rows.size():
			rows[i].rank = "" if rows[i].sort == 1e9 else i + 1
			if race and event.clock_s <= 0.0 and rows[i].sort < 1e5 and not _best.has(rows[i].id):
				rows[i].rank = int(rows[i].sort)
		if rows.size() <= BOARD_MOST:
			return rows
		# With a big field: the leaders, and always the player with whoever is just ahead.
		var mine := 0
		for i in rows.size():
			if rows[i].mine:
				mine = i
		if mine < BOARD_MOST - 1:
			return rows.slice(0, BOARD_MOST)
		return rows.slice(0, BOARD_MOST - 3) + rows.slice(mine - 1, mine + 2) if mine + 1 < rows.size() else rows.slice(0, BOARD_MOST - 2) + rows.slice(mine - 1)

	## Everything stays in the top left, the top middle and along the bottom, because runners come from the left and go to
	## the right, and those ahead must stay in view.
	func _draw() -> void:
		var middle := size.x / 2.0
		if event != null and is_instance_valid(event):
			_draw_heading()
			_draw_board()
		var title := str(told.get("title", ""))
		var hint := str(told.get("hint", ""))
		if told.get("watching", "") != "":
			hint = "Watching %s.  %s" % [told.watching, hint]
		if title != "":
			var wide := Prompts.width(title, 84, "display")
			Look.sheet(self, Look.slanted(Rect2(middle - wide / 2.0 - 46, 22, wide + 76, 96)), 31)
			Prompts.write(self, title, middle - 4, 69, 84, Look.INK, "display", HORIZONTAL_ALIGNMENT_CENTER)
		if hint != "":
			# A long one moves to the right of the table, and gets smaller if it must.
			var px := 30
			while Prompts.width(hint, px, "strong") > size.x - 530.0 and px > 20:
				px -= 1
			var wide := Prompts.width(hint, px, "strong")
			middle = maxf(middle, 446.0 + wide / 2.0)
			Look.sheet(self, Look.slanted(Rect2(middle - wide / 2.0 - 34, 126, wide + 60, 46)), 32, Look.PAPER, 4.0)
			Prompts.write(self, hint, middle, 149, px, Look.INK, "strong", HORIZONTAL_ALIGNMENT_CENTER)
		middle = size.x / 2.0
		if tip != "" and tip != hint:
			var words := "Tip: " + tip
			var long := Prompts.width(words, 32, "strong")
			Look.sheet(self, Look.slanted(Rect2(middle - long / 2.0 - 34, 188, long + 60, 54)), 35, Look.SUN, 4.0)
			Prompts.write(self, words, middle, 215, 32, Look.INK, "strong", HORIZONTAL_ALIGNMENT_CENTER)
		var meters: Array = told.get("meters", [])
		var each := minf(760.0, (size.x - 160.0) / maxf(meters.size(), 1))
		for i in meters.size():
			_draw_meter(meters[i], middle + (i - meters.size() / 2.0) * each, each - 40.0, i)

	func _draw_heading() -> void:
		var parts: PackedStringArray = [heading]
		if int(told.get("field", 0)) > 1 and told.has("place"):
			parts.append("%s of %d" % [Look.place(told.place), told.field])
		if told.has("laps"):
			parts.append("Last lap" if told.laps <= 1 else "%d laps to go" % told.laps)
		if told.get("kick_ready", false):
			parts.append("Kick ready")
		if int(told.get("attempts", 0)) > 1:
			parts.append("Attempt %d of %d" % [maxi(int(told.get("attempt", 1)), 1), told.attempts])
		if told.has("height"):
			parts.append("Bar at %.2f m" % told.height)
		var face := Look.font("strong")
		var text := "    ".join(parts)
		var wide := face.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x
		var marks: Array = told.get("marks", []).map(func(mark: Dictionary) -> Array:
			var good: bool = mark.status == SportEvent.OK
			return ["%.2f" % mark.mark if good else "Foul", Look.INK if good else Look.BAD])
		var tail := 0.0
		for mark: Array in marks:
			tail += face.get_string_size(mark[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x + 28
		Look.sheet(self, Look.slanted(Rect2(-20, 22, wide + tail + 74, 50), false), 33)
		var x := 28.0 + Look.write(self, text, 28, 47, 30, Look.INK, "strong") + 28
		for mark: Array in marks:
			x += Look.write(self, mark[0], x, 47, 30, mark[1], "strong") + 28

	func _draw_board() -> void:
		var rows := board_rows()
		if rows.size() < 2:
			return
		var wide := 372.0
		var tall := 30.0
		var left := 24.0
		var y := 88.0
		Look.sheet(self, Look.squared(Rect2(left, y, wide, rows.size() * tall + 10)), 34)
		y += 5
		for row: Dictionary in rows:
			var at := y + tall / 2.0
			var fade := 0.6 if row.faint else 1.0
			if row.mine:
				Look.stripe(self, Rect2(left + 5, y + 1, wide - 16, tall - 2), Look.SUN)
			Look.write(self, str(row.rank), left + 38, at, 22, Color(Look.INK, fade), "display", HORIZONTAL_ALIGNMENT_RIGHT)
			Look.kit_mark(self, Rect2(left + 48, y + 7, 7, tall - 14), row.kit, fade)
			Look.flag(self, row.country, left + 66, at, 17, fade)
			var used := Look.write(self, row.cells[0], left + wide - 14, at, 22, Color(Look.INK, fade), "strong", HORIZONTAL_ALIGNMENT_RIGHT)
			var face_weight := "strong" if row.mine else "text"
			Look.write(self, Look.fit(row.name, Look.font(face_weight), 22, wide - 112 - used - 22), left + 112, at, 22, Color(Look.INK, fade), face_weight)
			y += tall

	## A track that fills from the left. The good range is marked above and below it, so that it is not told by colour alone.
	func _draw_meter(meter: Dictionary, left: float, wide: float, number: int) -> void:
		var tall := 28.0
		var y := size.y - 68.0
		var text := str(meter.get("text", ""))
		if text == "":
			text = str(meter.get("id", "")).capitalize()
		var label_wide := Look.font("strong").get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 28).x
		Look.sheet(self, Look.slanted(Rect2(left, y - 14, wide, tall + 28)), 40 + number)
		Look.write(self, text, left + 30, y + tall / 2.0, 28, Look.INK, "strong")
		var from_x := left + 50 + label_wide
		var run := wide - label_wide - 78
		Look.stripe(self, Rect2(from_x, y, run, tall), Color(Look.INK, 0.16))
		var value := clampf(float(meter.get("value", 0.0)), 0.0, 1.0)
		var ranged := meter.has("good_from") and meter.has("good_to")
		var inside: bool = ranged and value >= meter.good_from and value <= meter.good_to
		if ranged:
			Look.stripe(self, Rect2(from_x + run * float(meter.good_from), y, run * (float(meter.good_to) - float(meter.good_from)), tall), Color(Look.GOOD, 0.4))
		if value > 0.02:
			Look.inked(self, Look.slanted(Rect2(from_x, y, run * value, tall)), Color("4fb477") if inside else Look.CORAL, 50 + number, 2.5)
		if ranged:
			for edge: float in [meter.good_from, meter.good_to]:
				var x := from_x + run * edge
				draw_line(Vector2(x + tall * Look.SLANT + 2, y - 9), Vector2(x - 2, y + tall + 9), Look.INK, 4.0, true)
