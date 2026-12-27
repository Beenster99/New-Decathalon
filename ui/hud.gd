class_name Hud
extends CanvasLayer
## What a player sees during an event: its name and attempt, one large line, a hint, meters, and how the others stand.
## It draws SportEvent.hud() and never asks which event is running. say() shows two lines without any event.

const BOARD_MOST := 10

var _face := Face.new()


func _ready() -> void:
	if Net.has_signal("attempt_received"):
		Net.connect("attempt_received", func(id: int, attempt: Dictionary) -> void:
			if _face.event != null:
				_face._on_attempt(id, attempt))
	_face.set_anchors_preset(Control.PRESET_FULL_RECT)
	_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_face)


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
		# With a big field: the leaders, and always the player.
		var out := rows.slice(0, BOARD_MOST)
		for row: Dictionary in rows.slice(BOARD_MOST):
			if row.mine:
				out[-1] = row
		return out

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
			var wide := Look.font("display").get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 104).x
			Look.stripe(self, Rect2(middle - wide / 2.0 - 52, 44, wide + 90, 122), Color(Look.INK, 0.72))
			Look.write(self, title, middle - 4, 103, 104, Look.CHALK, "display", HORIZONTAL_ALIGNMENT_CENTER)
		if hint != "":
			var wide := Look.font("strong").get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 32).x
			Look.stripe(self, Rect2(middle - wide / 2.0 - 36, 178, wide + 66, 54), Color(Look.INK, 0.72))
			Look.write(self, hint, middle, 205, 32, Look.CHALK, "strong", HORIZONTAL_ALIGNMENT_CENTER)
		var meters: Array = told.get("meters", [])
		for i in meters.size():
			_draw_meter(meters[i], size.y - 84.0 - (meters.size() - 1 - i) * 92.0)

	func _draw_heading() -> void:
		var parts: PackedStringArray = [heading]
		if int(told.get("attempts", 0)) > 1:
			parts.append("Attempt %d of %d" % [told.get("attempt", 1), told.attempts])
		if told.has("height"):
			parts.append("Bar at %.2f m" % told.height)
		if int(told.get("field", 0)) > 1 and told.has("place"):
			parts.append("%s of %d" % [Look.place(told.place), told.field])
		if told.has("laps"):
			parts.append("Last lap" if told.laps <= 1 else "%d laps to go" % told.laps)
		if told.get("kick_ready", false):
			parts.append("Kick ready")
		var text := "     ".join(parts)
		var wide := Look.font("strong").get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 34).x
		Look.stripe(self, Rect2(-20, 44, wide + 80, 56), Color(Look.INK, 0.86), false)
		Look.write(self, text, 40, 72, 34, Look.CHALK, "strong")
		var x := 40.0
		for mark: Dictionary in told.get("marks", []):
			var good: bool = mark.status == SportEvent.OK
			var shown := "%.2f" % mark.mark if good else "Foul"
			var box := Look.font("strong").get_string_size(shown, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x + 36
			Look.stripe(self, Rect2(x, 110, box, 46), Color(Look.INK, 0.78))
			Look.write(self, shown, x + box / 2.0 + 4, 133, 30, Look.CHALK if good else Look.BAD, "strong", HORIZONTAL_ALIGNMENT_CENTER)
			x += box + 12

	func _draw_board() -> void:
		var rows := board_rows()
		if rows.size() < 2:
			return
		var wide := 430.0
		var tall := 44.0
		var left := size.x - wide - 40
		var y := 44.0
		draw_rect(Rect2(left, y, wide, rows.size() * tall + 12), Color(Look.INK, 0.87))
		y += 6
		for row: Dictionary in rows:
			var at := y + tall / 2.0
			var fade := 0.55 if row.faint else 1.0
			if row.mine:
				draw_rect(Rect2(left, y, wide, tall), Color(Look.CHALK, 0.17))
			Look.write(self, str(row.rank), left + 48, at, 28, Color(Look.CHALK, fade), "display", HORIZONTAL_ALIGNMENT_RIGHT)
			Look.kit_mark(self, Rect2(left + 60, y + 10, 9, tall - 20), row.kit, fade)
			var cell: String = row.cells[0]
			var used := Look.write(self, cell, left + wide - 18, at, 27, Color(Look.CHALK, fade), "strong", HORIZONTAL_ALIGNMENT_RIGHT)
			var face_weight := "strong" if row.mine else "text"
			var name_px := 27
			var room := wide - 86 - used - 30 - (52 if row.country != "" else 0)
			var name_wide := Look.write(self, Look.fit(row.name, Look.font(face_weight), name_px, room), left + 84, at, name_px, Color(Look.CHALK, fade), face_weight)
			if row.country != "":
				Look.write(self, row.country, left + 94 + name_wide, at + 1, 21, Color(Look.QUIET, fade))
			y += tall

	## A track that fills from the left. The good range is marked above and below it, so that it is not told by colour alone.
	func _draw_meter(meter: Dictionary, y: float) -> void:
		var wide := 720.0
		var tall := 34.0
		var left := (size.x - wide) / 2.0
		Look.stripe(self, Rect2(left - 24, y - 16, wide + 44, tall + 32), Color(Look.INK, 0.72))
		Look.stripe(self, Rect2(left, y, wide - 8, tall), Color(Look.CHALK, 0.16))
		var value := clampf(float(meter.get("value", 0.0)), 0.0, 1.0)
		var ranged := meter.has("good_from") and meter.has("good_to")
		var inside: bool = ranged and value >= meter.good_from and value <= meter.good_to
		if ranged:
			var from: float = left + (wide - 8) * float(meter.good_from)
			var to: float = left + (wide - 8) * float(meter.good_to)
			Look.stripe(self, Rect2(from, y, to - from, tall), Color(Look.GOOD, 0.35))
			for edge: float in [from, to]:
				draw_line(Vector2(edge + tall * Look.SLANT + 2, y - 10), Vector2(edge - 2, y + tall + 10), Look.GOOD, 4.0, true)
		Look.stripe(self, Rect2(left, y, (wide - 8) * value, tall), Look.GOOD if inside else Look.AMBER)
		var text := str(meter.get("text", ""))
		if text == "":
			text = str(meter.get("id", "")).capitalize()
		var label_wide := Look.font("strong").get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x
		Look.stripe(self, Rect2(left - 58 - label_wide, y - 6, label_wide + 30, tall + 12), Color(Look.INK, 0.72))
		Look.write(self, text, left - 42, y + tall / 2.0, 30, Look.CHALK, "strong", HORIZONTAL_ALIGNMENT_RIGHT)
