class_name Board
extends Control
## A table of athletes. rows: [{rank, name, country, cells: [text], mine, faint}], columns: [{title, width}] for the
## cells, which are aligned to the right. Rows share the height that is there, so 28 fit as well as 3.

var columns: Array = []
var rows: Array = []
var row_most := 58.0
var empty_text := ""

const HEAD := 44.0


func show_rows(new_rows: Array, new_columns := []) -> void:
	rows = new_rows
	columns = new_columns
	queue_redraw()


func row_height() -> float:
	return minf(row_most, (size.y - (HEAD if not columns.is_empty() else 0.0)) / maxf(rows.size(), 1))


func _draw() -> void:
	var y := 0.0
	var edge := size.x - 18.0
	if not columns.is_empty():
		var x := edge
		for i in range(columns.size() - 1, -1, -1):
			Look.write(self, columns[i].title, x, HEAD / 2.0, 24, Look.QUIET, "text", HORIZONTAL_ALIGNMENT_RIGHT)
			x -= columns[i].width
		y = HEAD
		draw_line(Vector2(0, y - 1), Vector2(size.x, y - 1), Color(Look.INK, 0.5), 2.0)
	if rows.is_empty() and empty_text != "":
		Look.write(self, empty_text, 18, y + 34, 28, Look.QUIET)
	var tall := row_height()
	var px := int(clampf(tall * 0.72, 18, 34))
	# The names stand under each other, whatever the flags' proportions are.
	var flag_tall := roundf(tall * 0.56)
	var flag_room := 0.0
	for row: Dictionary in rows:
		var picture := Look.flag_of(str(row.get("country", "")))
		if picture != null:
			flag_room = maxf(flag_room, flag_tall * picture.get_width() / picture.get_height())
	for row: Dictionary in rows:
		var middle := y + tall / 2.0
		var fade := 0.5 if row.get("faint", false) else 1.0
		if row.get("mine", false):
			Look.stripe(self, Rect2(0, y + 1, size.x - tall * Look.SLANT, tall - 3), Color(Look.SUN, 0.55))
		var x := 14.0
		if row.has("rank"):
			Look.write(self, str(row.rank), x + 40, middle, px, Color(Look.INK, fade), "display", HORIZONTAL_ALIGNMENT_RIGHT)
			x += 58
		Look.flag(self, str(row.get("country", "")), x, middle, flag_tall, fade)
		x += flag_room + 14.0 if flag_room > 0.0 else 8.0
		var stop := edge
		var cells: Array = row.get("cells", [])
		for i in range(columns.size() - 1, -1, -1):
			if i < cells.size():
				Look.write(self, str(cells[i]), stop, middle, px, Color(Look.INK, fade), "strong", HORIZONTAL_ALIGNMENT_RIGHT)
			stop -= columns[i].width
		var weight := "strong" if row.get("mine", false) else "text"
		var room := stop - x - 12.0
		Look.write(self, Look.fit(str(row.name), Look.font(weight), px, room), x, middle, px, Color(Look.INK, fade), weight)
		y += tall
		draw_line(Vector2(0, y - 1), Vector2(size.x, y - 1), Color(Look.INK, 0.09), 1.0)
