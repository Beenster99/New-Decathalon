extends Page
## "Test my connection": what hosting and joining need, tried with nobody else there.

var _rows := VBoxContainer.new()
var _verdict: Label


func build() -> void:
	var column := panel(0.7)
	heading(column, "Test my connection")
	_verdict = Look.note("", 0, 32, Look.INK)
	column.add_child(_verdict)
	gap(column, 20)
	_rows.add_theme_constant_override("separation", 14)
	column.add_child(_rows)
	spring(column)
	lane(column, "Back", back, 0, 40)
	if Net.has_method("check_connection"):
		Net.connect("connection_check_changed", show_report)
		_verdict.text = "Starting the test"
		Net.call("check_connection")
	else:
		_verdict.text = "Playing online is not in this version yet."


func show_report(report: Dictionary) -> void:
	_verdict.text = str(report.get("doing" if report.get("running", false) else "verdict", ""))
	for old in _rows.get_children():
		_rows.remove_child(old)
		old.queue_free()
	for row: Dictionary in report.get("rows", []):
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 24)
		var state := Look.label({"good": "Good", "fair": "Fair"}.get(row.state, "Problem"), 30, "strong", {"good": Look.GOOD, "fair": Color("8a5a00")}.get(row.state, Look.BAD))
		state.custom_minimum_size.x = 120
		state.size_flags_vertical = SIZE_SHRINK_BEGIN
		line.add_child(state)
		var text := VBoxContainer.new()
		text.size_flags_horizontal = SIZE_EXPAND_FILL
		text.add_child(Look.note("%s. %s" % [row.name, row.text], 0, 28, Look.INK))
		if str(row.get("fix", "")) != "":
			text.add_child(Look.note(row.fix, 0, 26))
		line.add_child(text)
		_rows.add_child(line)


func back() -> void:
	if Net.has_method("stop_connection_check"):
		Net.call("stop_connection_check")
	screens.show_page("join")
