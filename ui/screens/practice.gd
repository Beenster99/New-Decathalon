extends Page
## Any single event, alone, with a tip after each try. The player's records stand beside the events.

const TOTALS := ["Decathlon", "Day one", "Day two"]

static var _last := ""
var _marks := Marks.new()


func build() -> void:
	var column := panel(0.46)
	heading(column, "Practice")
	level_entry(column, "Level", _marks.queue_redraw).big = true
	gap(column, 10)
	for i in Scoring.ORDER.size():
		var id: String = Scoring.ORDER[i]
		var button := lane(column, Look.event_name(id), _go.bind(id), i + 1, 34)
		button.custom_minimum_size.y = 55
		button.focus_entered.connect(func() -> void:
			_marks.chosen = id
			_marks.queue_redraw())
		if id == _last or i == 0:
			_first = button
	gap(column, 14)
	lane(column, "Back", back, 0, 36)
	spring(column)
	keys(column, "{accept} start   {back} back")
	var side := plate(0.52)
	side.add_child(Look.label("Your records at this level", 44, "strong"))
	gap(side, 10)
	_marks.size_flags_vertical = SIZE_EXPAND_FILL
	side.add_child(_marks)


func _go(id: String) -> void:
	_last = id
	screens.start_practice(id)


class Marks extends Control:
	var chosen := ""

	func _draw() -> void:
		var level: String = Settings.get_value("gameplay/level")
		var tall := minf(56.0, size.y / 16.5)
		var y := 0.0
		var sum := 0
		var count := 0
		for id: String in Scoring.ORDER:
			var best := Records.best(id, level)
			var points := Scoring.points(id, best.mark) if not best.is_empty() else 0
			sum += points
			count += 0 if best.is_empty() else 1
			_row(y, tall, Look.event_name(id), Scoring.mark_text(id, best.mark) if not best.is_empty() else "", "%d points" % points if not best.is_empty() else "No mark yet", id == chosen)
			y += tall
		y += tall * 0.4
		_row(y, tall, "All your best marks together", "", "%s points" % Look.thousands(sum) if count > 0 else "", false, "strong")
		y += tall * 1.4
		for total: String in TOTALS:
			var best := Records.best("total/" + total, level)
			_row(y, tall, {"Decathlon": "Best decathlon"}.get(total, "Best " + total.to_lower()), "", "%s points" % Look.thousands(int(best.mark)) if not best.is_empty() else "Not finished yet", false)
			y += tall

	func _row(y: float, tall: float, title: String, mark: String, last: String, on: bool, weight := "text") -> void:
		var middle := y + tall / 2.0
		if on:
			Look.stripe(self, Rect2(0, y + 2, size.x - tall * Look.SLANT, tall - 5), Color(Look.SUN, 0.55))
		var faint := mark == "" and not last.ends_with("points")
		Look.write(self, title, 18, middle, 32, Look.INK, weight)
		Look.write(self, mark, size.x - 210, middle, 34, Look.INK, "strong", HORIZONTAL_ALIGNMENT_RIGHT)
		Look.write(self, last, size.x - 18, middle, 28, Look.QUIET if faint else Look.INK, "text" if weight == "text" else "strong", HORIZONTAL_ALIGNMENT_RIGHT)
		draw_line(Vector2(0, y + tall - 1), Vector2(size.x, y + tall - 1), Look.LINE, 1.5)
