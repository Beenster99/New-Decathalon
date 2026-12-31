extends Page
## How each event is played: the events at the left, and the chosen one's steps at the right with the buttons to press.

## event -> [[key, what to do], ...] and a last line of advice. Buttons: "run" for the two running buttons, "press", "hold", "let_go".
const STEPS := {
	"100m": [["run", "Tap the two buttons in turn. An even rhythm is a fast one."], ["press", "Dip at the line."],
		"Wait for the gun. Tapping before it holds you back at the start."],
	"long_jump": [["run", "Run up. The meter shows when you reach the board."], ["hold", "Hold at the white board. The longer you hold, the steeper you rise."], ["let_go", "Let go to take off."],
		["press", "Press just before you land to throw your heels forward."], "A foot over the board is a foul. You have three jumps, and the best one counts."],
	"shot_put": [["run", "Tap in turn to build power."], ["hold", "Hold to drive across the circle."], ["let_go", "Let go as your arm reaches up."],
		"Too early is flat and weak. Much too late steps over the stop board."],
	"high_jump": [["run", "Run in."], ["press", "Press at the yellow mark to start the curve."], ["hold", "Hold to take off, and let go for lift."], ["press", "Press again to arch over the bar."],
		"Three failures in a row and you are out. The last height you cleared counts."],
	"400m": [["run", "Run one lap. Keep your energy inside the marked range."], ["press", "Dip at the line."], "Go off too hard and the last bend hurts."],
	"110m_hurdles": [["run", "Keep the rhythm going between the hurdles."], ["press", "Press on the bright strip before each hurdle."], "Hitting a hurdle costs speed, but never the race."],
	"discus": [["run", "One tap for each step of the turn, quicker and quicker."], ["hold", "Hold to lift your arm."], ["let_go", "Let go as you face the field."],
		"The moment you let go decides the direction, and the cage is close."],
	"pole_vault": [["run", "Run with the pole."], ["hold", "Hold at the box to plant it, while the pole bends."], ["let_go", "Let go to swing up."], ["press", "Press at the top to push off over the bar."],
		"More speed bends the pole further and carries you higher."],
	"javelin": [["run", "Run up."], ["hold", "Hold near the line. The point rises while you hold."], ["let_go", "Let go before you cross the line."],
		"Speed gives most of the distance. The throw is measured from the line."],
	"1500m": [["run", "Tap a steady pace, and stay close behind someone to save energy."], ["press", "Press once for your final kick."], "The kick lasts about 200 metres, so keep it for the last bend."]}

static var _last := ""
var _sheet := Steps.new()


func build() -> void:
	var column := panel(0.42)
	heading(column, "How to play")
	var now := screens.event_on_show()
	if now != "":
		_last = now
	for i in Scoring.ORDER.size():
		var id: String = Scoring.ORDER[i]
		var button := lane(column, Look.event_name(id), _show.bind(id), i + 1, 34)
		button.custom_minimum_size.y = 58
		button.focus_entered.connect(_show.bind(id))
		if id == _last or i == 0:
			_first = button
	gap(column, 14)
	lane(column, "Back", back, 0, 36)
	spring(column)
	keys(column, "{back} back")
	var right := plate(0.5)
	_sheet.size_flags_vertical = SIZE_EXPAND_FILL
	right.add_child(_sheet)
	_show(_last if _last != "" else Scoring.ORDER[0])


func _show(id: String) -> void:
	_last = id
	_sheet.event_id = id
	_sheet.queue_redraw()


func back() -> void:
	screens.show_page("pause" if screens.event_is_on() else "title")


class Steps extends Control:
	var event_id := "100m"

	func _ready() -> void:
		Pads.now.changed.connect(queue_redraw)

	func _draw() -> void:
		Look.write(self, Look.event_name(event_id), 12, 44, 64, Look.INK, "display")
		var y := 116.0
		var steps: Array = STEPS[event_id]
		for i in steps.size() - 1:
			draw_line(Vector2(0, y), Vector2(size.x, y), Look.LINE, 2.0)
			Look.write(self, str(i + 1), 34, y + 62, 52, Look.CORAL, "display", HORIZONTAL_ALIGNMENT_CENTER)
			_keys(steps[i][0], Vector2(76, y + 62))
			_words(steps[i][1], 330, y + 62, 34, Look.INK)
			y += 124.0
		draw_line(Vector2(0, y), Vector2(size.x, y), Look.LINE, 2.0)
		_words(steps[-1], 12, y + 54, 30, Look.QUIET)
		var on_keys := Prompts.kind() == "keyboard"
		var others := []
		for action: String in ["step_left", "step_right", "action"]:
			for code: int in Settings.buttons("keys" if on_keys else "pad", action).slice(1):
				others.append("{#%d} for {%s}" % [code, action])
		var also := ["You can also use " + ", ".join(others) if not others.is_empty() else "", "{menu} opens the menu during an event."]
		if on_keys:
			also[1] += "  A gamepad is better for this game."
		Prompts.write(self, also[0], 12, size.y - 66, 28, Look.INK)
		Prompts.write(self, also[1], 12, size.y - 24, 28, Look.INK)

	## Text in lines, around the given middle.
	func _words(text: String, left: float, middle: float, px: int, colour: Color) -> void:
		var face := Look.font("text")
		var wide := size.x - left - 8.0
		var tall := face.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, wide, px).y
		draw_multiline_string(face, Vector2(left, middle - tall / 2.0 + face.get_ascent(px)), text, HORIZONTAL_ALIGNMENT_LEFT, wide, px, -1, colour)

	func _keys(what: String, at: Vector2) -> void:
		if what == "run":
			var used := Prompts.button(self, "step_left", at.x, at.y, 62)
			Prompts.button(self, "step_right", at.x + used + 16, at.y, 62)
			return
		var wide := Prompts.button_width("action", 62)
		Prompts.button(self, "action", at.x + 56 - wide / 2.0 if wide < 112 else at.x, at.y - 12, 62, what == "hold")
		Look.write(self, {"press": "press", "hold": "hold down", "let_go": "let go"}[what], at.x + maxf(wide, 112) / 2.0, at.y + 40, 26, Look.CORAL, "strong", HORIZONTAL_ALIGNMENT_CENTER)
