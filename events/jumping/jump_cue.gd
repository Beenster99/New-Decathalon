class_name JumpCue
extends Node3D
## What to press right now, on a small sheet beside the athlete, where the player is looking anyway. The event sets the
## words every step; "" hides it. A word that begins with "!" means now, and is shown in yellow.

const PX := 40

var words := ""


func _init() -> void:
	Flat.of(self, _paint, 900)


func tell(new_words: String, at: Vector3) -> void:
	if words == "" and new_words != "":
		position = Vector3(0, -99, 0)   # shown anew, so it leaps there
	words = new_words
	JumpInk.put(self, Transform3D(Basis(), at))


func _paint(on: Flat) -> void:
	if words == "":
		return
	var now := words.begins_with("!")
	var text := words.trim_prefix("!")
	var px := PX + 8 if now else PX
	var wide := Prompts.width(text, px, "strong") + 44.0
	var tall := px * 1.75
	var tip := on.at(Vector3.ZERO)
	var right := clampf(tip.x - 26.0, wide + 20.0, on.get_viewport_rect().size.x - 20.0)
	var low := maxf(tip.y - 10.0, 190.0 + tall)
	var box := PackedVector2Array([Vector2(right - wide, low - tall), Vector2(right, low - tall - 3), Vector2(right - 2, low - 14), Vector2(right + 16, low + 10), Vector2(right - 34, low), Vector2(right - wide + 3, low - 2)])
	on.draw_colored_polygon(box, Look.SUN if now else Look.PAPER)
	box.append(box[0])
	on.draw_polyline(box, Look.INK, 4.0, true)
	Prompts.write(on, text, right - wide / 2.0, low - tall / 2.0 - 1.0, px, Look.INK, "strong", HORIZONTAL_ALIGNMENT_CENTER)
