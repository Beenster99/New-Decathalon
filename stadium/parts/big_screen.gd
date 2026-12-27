class_name BigScreen
extends MeshInstance3D
## The screen above the bend beyond the finish. It draws itself again only when its words change.

const SIZE := Vector2(24.0, 9.0)
const PIXELS := Vector2i(1280, 480)

var _view := SubViewport.new()
var _title := Label.new()
var _rows: Array[Label] = []


func _init() -> void:
	mesh = QuadMesh.new()
	mesh.size = SIZE
	_view.size = PIXELS
	_view.disable_3d = true
	_view.render_target_update_mode = SubViewport.UPDATE_ONCE
	var back := ColorRect.new()
	back.color = Color(0.03, 0.07, 0.11)
	back.size = PIXELS
	_view.add_child(back)
	var stripe := ColorRect.new()
	stripe.color = Color(0.88, 0.40, 0.25)
	stripe.size = Vector2(PIXELS.x, 10)
	stripe.position.y = 134
	_view.add_child(stripe)
	_title.position = Vector2(44, 0)
	_title.add_theme_font_size_override("font_size", 92)
	_view.add_child(_title)
	for i in 8:
		var row := Label.new()
		row.size = Vector2(PIXELS.x / 2.0 - 60, 80)
		row.position = Vector2(44 + (i / 4) * PIXELS.x / 2.0, 150 + (i % 4) * 80)
		row.add_theme_font_size_override("font_size", 62)
		row.clip_text = true
		_rows.append(row)
		_view.add_child(row)
	add_child(_view)


func _ready() -> void:
	var glow := StandardMaterial3D.new()
	glow.albedo_color = Color.BLACK
	glow.emission_enabled = true
	glow.emission_texture = _view.get_texture()
	glow.emission_energy_multiplier = 1.15
	glow.metallic_specular = 0.0
	glow.roughness = 1.0
	material_override = glow
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Up to eight short lines under a title.
func show_words(title: String, rows: Array = []) -> void:
	_title.text = title
	for i in _rows.size():
		_rows[i].text = str(rows[i]) if i < rows.size() else ""
	_view.render_target_update_mode = SubViewport.UPDATE_ONCE
