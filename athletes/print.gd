class_name AthletePrint
extends RefCounted
## What is printed on a vest: the country's letters and flag, and the paper number with the athlete's name. Drawn once for each
## athlete and shared by every figure that looks the same. The top half is the country, the bottom half the number.

const SIZE := Vector2i(512, 512)

static var _made := {}


static func of(look: Dictionary, ink: Color, use: Callable) -> void:
	var country := str(look.get("country", ""))
	var number := str(look.get("number", _number(int(look.get("id", 0)))))
	var name := str(look.get("name", "")).strip_edges()
	name = name.get_slice(" ", name.get_slice_count(" ") - 1).left(14).to_upper()
	var key := "%s/%s/%s/%s" % [country, number, name, ink.to_html()]
	if _made.has(key):
		if _made[key] is Texture2D:
			use.call(_made[key])
		else:
			_made[key].append(use)
		return
	if DisplayServer.get_name() == "headless":
		return
	_made[key] = [use]
	_draw(key, country, number, name, ink)


static func _number(id: int) -> String:
	return str(id * 7 % 90 + 10 + (100 if id > 100 else 0)) if id > 0 else ""


static func _draw(key: String, country: String, number: String, name: String, ink: Color) -> void:
	var tree: SceneTree = Engine.get_main_loop()
	var view := SubViewport.new()
	view.size = SIZE
	view.transparent_bg = true
	view.disable_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	var font := FontVariation.new()
	font.base_font = load("res://athletes/look/Oswald.ttf")
	font.variation_opentype = {"wght": 650}
	var flag := Flags.of(country)
	if country != "":
		_write(view, font, country, Rect2(150, 40, 362, 190), 150, ink, 16)
		if flag != null:
			var picture := TextureRect.new()
			picture.texture = flag
			picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			picture.position = Vector2(6, 88)
			picture.size = Vector2(156, 100)
			view.add_child(picture)
	if number != "":
		var paper := ColorRect.new()
		paper.color = Color(0.97, 0.97, 0.95)
		paper.position = Vector2(4, 260)
		paper.size = Vector2(504, 248)
		view.add_child(paper)
		var strip := ColorRect.new()
		strip.color = Color(0.07, 0.12, 0.25)
		strip.position = Vector2(4, 260)
		strip.size = Vector2(504, 60)
		view.add_child(strip)
		_write(view, font, name if name != "" else country, Rect2(10, 256, 492, 66), 44, Color.WHITE)
		_write(view, font, number, Rect2(10, 306, 492, 190), 144, Color(0.05, 0.05, 0.07))
	tree.root.add_child.call_deferred(view)
	await tree.process_frame
	await RenderingServer.frame_post_draw
	var image := view.get_texture().get_image()
	view.queue_free()
	if image == null or image.is_empty():
		_made.erase(key)
		return
	image.generate_mipmaps()
	var waiting: Array = _made[key]
	_made[key] = ImageTexture.create_from_image(image)
	for use: Callable in waiting:
		if use.is_valid():
			use.call(_made[key])


static func _write(into: Node, font: Font, text: String, box: Rect2, size: int, color: Color, outline := 0) -> void:
	var label := Label.new()
	label.text = text
	while size > 12 and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > box.size.x:
		size -= 2
	label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	if outline > 0:
		label.add_theme_constant_override("outline_size", outline)
		label.add_theme_color_override("font_outline_color", Color(0.06, 0.06, 0.08) if color.get_luminance() > 0.4 else Color.WHITE)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	into.add_child(label)
	label.position = box.position
	label.size = box.size
