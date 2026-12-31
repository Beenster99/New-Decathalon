extends Page
## After an event in practice: the mark, the record, and a tip for each try.


func build() -> void:
	var event_id: String = Net.contest.done.keys()[-1]
	var mine: Dictionary = {}
	for result: Dictionary in Net.contest.done[event_id]:
		if result.id == Net.local_entrant_id():
			mine = result
	var column := panel(0.44)
	column.add_child(Look.label("Practice: " + Look.event_name(event_id), 44, "strong", Look.QUIET))
	var good: bool = mine.get("status", "") == SportEvent.OK
	column.add_child(Look.label(Scoring.mark_text(event_id, mine.mark) if good else "No mark", 128, "display"))
	column.add_child(Look.label("%d points" % mine.get("points", 0), 40, "strong"))
	record_line(column, event_id)
	easier(column, mine.get("points", 0))
	gap(column, 40)
	lane(column, "Try again", screens.again)
	level_entry(column)
	lane(column, "Another event", back, 0, 36)
	lane(column, "Leave", screens.leave, 0, 36)
	spring(column)
	keys(column, "{accept} choose   {back} another event")
	var side := plate(0.5)
	side.add_child(Look.label("What would help", 44, "strong"))
	gap(side, 12)
	var list := Tries.new()
	list.event_id = event_id
	list.tries = screens.coach_tries
	list.size_flags_vertical = SIZE_EXPAND_FILL
	side.add_child(list)


func back() -> void:
	screens.leave("practice")


class Tries extends Control:
	const MOST := 7
	var event_id := ""
	var tries: Array = []

	func _ready() -> void:
		Pads.now.changed.connect(queue_redraw)

	func _draw() -> void:
		var from := maxi(tries.size() - MOST, 0)
		var y := 0.0
		for i in range(from, tries.size()):
			var one: Dictionary = tries[i]
			var good: bool = one.status == SportEvent.OK
			draw_line(Vector2(0, y), Vector2(size.x, y), Look.LINE, 2.0)
			var x := 14.0
			if tries.size() > 1:
				Look.write(self, str(i + 1), 34, y + 34, 40, Look.CORAL, "display", HORIZONTAL_ALIGNMENT_CENTER)
				x = 72.0
			var used := Look.write(self, Scoring.mark_text(event_id, one.mark) if one.mark > 0.0 else "No mark", x, y + 32, 38, Look.INK if good else Look.BAD, "strong")
			if one.mark > 0.0 and not good:
				Look.write(self, "not cleared", x + used + 16, y + 34, 28, Look.BAD)
			var px := 32
			while Prompts.width(one.tip, px, "text") > size.x - x - 10 and px > 22:
				px -= 1
			Prompts.write(self, one.tip, x, y + 82, px, Look.INK)
			y += 122.0
