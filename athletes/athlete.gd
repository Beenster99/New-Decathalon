class_name Athlete
extends Node3D
## One athlete: a model from athletes/models, its colours, and every move. The origin is on the ground between the feet and the
## figure faces -Z. Whoever runs the event places and turns the figure; pose() only shapes the body.

const MODELS := "res://athletes/models/%s.glb"
const LOOK := "res://athletes/look/"
const BLEND_S := 0.14           ## how long one move takes to melt into the next

const RUNS := [&"run", &"tired_run", &"pv_run", &"javelin_run", &"javelin_draw"]
const OVER_RUN := [&"dip", &"stumble"]

var look := {}
var rig: AthleteRig
var body: MeshInstance3D
var _model: Node3D
var _model_name := ""
var _picture: Flat
var _has_tail := false
var _materials := {}
var _move := &""
var _phase := 0.0
var _from_phase := 0.0
var _run_at := 0.0
var _was: Array[Quaternion] = []
var _was_hips := Vector3()
var _changed_ms := -100000
var _angles := AthleteRig.empty()


func _ready() -> void:
	if rig == null:
		set_look(look)


static func has_move(move: StringName) -> bool:
	return AthleteMoves.has(move)


## Takes a row of rivals.json as it is, or any part of one: {id or model, skin, hair_color, eyes, kit, trim, third, shorts_color, shoes,
## pattern, country, name, number}. Colours may be "#rrggbb" or Color. Missing keys keep a sensible value; unknown ones are ignored.
func set_look(new_look: Dictionary) -> void:
	look = new_look.duplicate()
	if not look.has("kit"):      # a player runs in the colours of the nation they picked
		look.merge(Flags.colours(str(look.get("country", ""))), true)
	var wanted: String = look.get("model", "")
	if wanted == "" and int(look.get("id", 0)) > 100:
		wanted = "rival_%d" % int(look.id)
	if wanted == "" or not ResourceLoader.exists(MODELS % wanted):
		wanted = "player_f" if look.get("figure", "m") == "f" else "player_m"
	if wanted != _model_name:
		_load_model(wanted)
	rig.set_style(int(look.get("id", 0)))
	_has_tail = look.get("hair", "") in ["braids", "tied", "plait", "ponytail"] or _model_name == "player_f"
	_dress()


func _load_model(model_name: String) -> void:
	if _model != null:
		_model.free()
	_model_name = model_name
	_model = load(MODELS % model_name).instantiate()
	add_child(_model)
	if _picture == null:
		_picture = Flat.of(self, _paint)
	var skeleton: Skeleton3D = _model.find_children("*", "Skeleton3D", true, false)[0]
	body = _model.find_children("*", "MeshInstance3D", true, false)[0]
	rig = AthleteRig.new(skeleton)
	_materials.clear()
	for i in body.mesh.get_surface_count():
		var part: String = body.mesh.surface_get_material(i).resource_name
		var material := ShaderMaterial.new()
		material.shader = load(LOOK + part + ".gdshader")
		material.set_shader_parameter("grain", load(LOOK + "grain.png"))
		_materials[part] = material
		body.set_surface_override_material(i, material)
	_materials.skin.set_shader_parameter("grain_normal", load(LOOK + "grain_normal.png"))
	_materials.skin.set_shader_parameter("face_map", load(LOOK + "face_map.png"))
	_move = &""
	pose(&"stand", 0.0, 0.0)


static func _color(value: Variant, otherwise: Color) -> Color:
	return value if value is Color else (Color.html(value) if value is String and Color.html_is_valid(value) else otherwise)


## Skin colours are picked as they look in a photograph. What the light falls on is deeper and warmer than that, most of all in fair skin.
static func _tone(skin: Color) -> Color:
	var light := skin.get_luminance()
	return Color.from_hsv(skin.h, minf(skin.s * lerpf(1.0, 1.6, light), 1.0), skin.v * lerpf(1.12, 0.78, smoothstep(0.0, 0.65, light)))


func _dress() -> void:
	var kit := _color(look.get("kit"), Color(0.93, 0.3, 0.12))
	var trim := _color(look.get("trim"), Color(0.97, 0.97, 0.95))
	var hair := _color(look.get("hair_color"), Color(0.075, 0.05, 0.035))
	_put("skin", {"skin": _tone(_color(look.get("skin"), Color("b9835c"))), "hair": hair, "scalp_hair": float(look.get("scalp", 0.85)),
		"stubble": float(look.get("stubble", 0.0)), "brow": float(look.get("brow", 1.0)), "freckles": float(look.get("freckles", 0.0))})
	_put("kit", {"kit": kit, "trim": trim, "third": _color(look.get("third"), trim), "shorts": _color(look.get("shorts_color"), kit.darkened(0.55)),
		"shoe": _color(look.get("shoes"), Color(0.86, 0.95, 0.2)), "shoe_trim": _color(look.get("shoe_trim"), Color(0.06, 0.06, 0.08)),
		"pattern": int(look.get("pattern", 0))})
	# The letters take whichever of the kit's colours stands out most.
	var third := _color(look.get("third"), trim)
	var ink := Color.WHITE if kit.get_luminance() < 0.36 else Color(0.06, 0.06, 0.08)
	for choice: Color in [third, trim]:
		if absf(choice.get_luminance() - kit.get_luminance()) > 0.38:
			ink = choice
	var short_top: bool = body.mesh.get_meta("short_top", false)
	_put("kit", {"front_at": Vector4(0.0, 3.62, 1.2, 0.6) if short_top else Vector4(0.0, 3.42, 1.5, 0.75)})
	var kit_material: ShaderMaterial = _materials.kit
	AthletePrint.of(look, ink, func(made: Texture2D) -> void: kit_material.set_shader_parameter("print_map", made))
	_put("eyes", {"iris": _color(look.get("eyes"), Color(0.2, 0.1, 0.05)), "hair": hair})
	_put("hair", {"hair": hair, "band": trim, "curl": float(look.get("curl", 0.0))})


func _put(part: String, values: Dictionary) -> void:
	if _materials.has(part):
		for key: String in values:
			_materials[part].set_shader_parameter(key, values[key])


## Shapes the body. progress drives the movement: metres covered for runs, 0 to 1 for most other moves. speed is metres a second.
## INTERFACES.md lists the moves. An unknown one stands still.
func pose(move: StringName, progress: float, speed: float) -> void:
	if rig == null:
		set_look(look)
	if not has_move(move):
		move = &"stand"
	var now := Time.get_ticks_msec()
	if move != _move:
		if _move != &"":
			_was = rig.rotations.duplicate()
			_was_hips = rig.hips_place
			_changed_ms = now
		if move in RUNS:
			_run_at = progress
			if _move not in RUNS and _move not in OVER_RUN:
				_phase = 0.0
		_from_phase = _phase
		_move = move
	if move in RUNS:
		_run(progress, speed, move)
	elif move in OVER_RUN:
		_over_run(move, clampf(progress, 0.0, 1.0), speed)
	elif move in [&"discus_ready", &"discus_spin"]:
		AthleteMoves.whirl(move, progress, _angles)
	else:
		AthleteMoves.sample(move, progress, _angles)
		if move == &"stand":      # breathing, and weight shifting from foot to foot
			var t := now / 1000.0 + get_instance_id() % 100
			_angles[AthleteRig.BACK] += 0.9 * sin(t * 1.7)
			_angles[AthleteRig.ROLL] += 1.6 * sin(t * 0.43)
			_angles[AthleteRig.SIDE] -= 1.8 * sin(t * 0.43)
			_angles[AthleteRig.LOOK] += 14.0 * sin(t * 0.31) * sin(t * 0.17)
	rig.solve(_angles)
	var share := (now - _changed_ms) / 1000.0 / BLEND_S
	if share < 1.0:
		var t := smoothstep(0.0, 1.0, share)
		for i in _was.size():
			rig.rotations[i] = _was[i].slerp(rig.rotations[i], t)
		rig.hips_place = _was_hips.lerp(rig.hips_place, t)
	rig.show(_angles[AthleteRig.L_GRIP], _angles[AthleteRig.R_GRIP])
	if _has_tail:
		rig.hang_tail(speed if move in RUNS or move in OVER_RUN else 0.0, _phase)
	_show_face(now)


## Finishes any melting between moves at once, for tests and stills.
func settle() -> void:
	_changed_ms = -100000


func _run(progress: float, speed: float, move: StringName) -> void:
	var gone := progress - _run_at
	if absf(gone) > 4.0 or gone < -0.5:      # placed somewhere else: any step will do, but the same one everywhere
		_phase = fposmod(progress / (RunCycle.stride(speed) * rig.stride_style), 1.0)
	else:
		_phase = fposmod(_phase + gone / (RunCycle.stride(speed) * rig.stride_style), 1.0)
	_run_at = progress
	# Speed gained in a short distance means a hard push, and a body that leans into it.
	var push := speed * speed / (2.0 * maxf(progress, 0.35))
	var lean := 3.0 + rig.lean_style + clampf((push - 0.6) * 6.5, 0.0, 40.0) * clampf(speed / 1.5, 0.0, 1.0)
	_fill_run(speed, lean, 1.0 if move == &"tired_run" else 0.0)
	match move:
		&"pv_run":       # right hand by the hip, left hand in front of the ribs, both on the pole
			_put_angles({"r_arm": -26, "r_wide": 20, "r_roll": 0, "r_elbow": 86, "r_palm": 30, "l_arm": 40, "l_wide": -16, "l_roll": -10, "l_elbow": 96, "l_palm": 40, "l_grip": 1, "r_grip": 1})
			_angles[AthleteRig.TWIST] *= 0.35
		&"javelin_run":  # the hand above the shoulder, palm up
			_put_angles({"r_arm": 92, "r_wide": 34, "r_roll": 52, "r_elbow": 112, "r_palm": 60, "r_wrist": 0, "r_grip": 0.9})
			_angles[AthleteRig.TWIST] *= 0.5
		&"javelin_draw": # side on, arm straight back, eyes ahead
			_put_angles({"r_arm": 4, "r_wide": 100, "r_roll": 0, "r_elbow": 6, "r_palm": 100, "r_grip": 0.9, "l_arm": 78, "l_wide": -4, "l_elbow": 52, "back": 8, "look": 58})
			_angles[AthleteRig.TWIST] = -48.0


## The legs run on underneath while the body does something else for a moment.
func _over_run(move: StringName, t: float, speed: float) -> void:
	_phase = fposmod(_from_phase + t * (0.5 if move == &"dip" else 1.0), 1.0)
	_fill_run(speed, 5.0, 0.0)
	if move == &"dip":
		var s := smoothstep(0.0, 0.7, t)
		_mix_angles({"back": -44, "head": 14, "twist": -12, "l_arm": -58, "r_arm": -58, "l_elbow": 22, "r_elbow": 22, "l_wide": 24, "r_wide": 24, "effort": 1}, s)
		_angles[AthleteRig.PITCH] -= 12.0 * s
	else:
		var s := sin(PI * t)
		_mix_angles({"back": -34, "head": 24, "l_arm": 74, "r_arm": 60, "l_elbow": 40, "r_elbow": 34, "l_wide": 52, "r_wide": 64, "effort": 1}, s)
		_angles[AthleteRig.PITCH] -= 12.0 * s
		_angles[AthleteRig.SIDE] += 16.0 * sin(TAU * t)


func _fill_run(speed: float, lean: float, tired: float) -> void:
	for i: int in [AthleteRig.GROUND, AthleteRig.HIP_X, AthleteRig.HIP_Z, AthleteRig.JOY]:
		_angles[i] = 0.0
	RunCycle.fill(_angles, rig, _phase, speed, lean, tired)


func _put_angles(values: Dictionary) -> void:
	_mix_angles(values, 1.0)


func _mix_angles(values: Dictionary, share: float) -> void:
	for key: String in values:
		var i: int = AthleteRig.NAMES[key]
		_angles[i] = lerpf(_angles[i], values[key], share)


func _show_face(now: int) -> void:
	body.set_blend_shape_value(0, _angles[AthleteRig.EFFORT])
	body.set_blend_shape_value(1, _angles[AthleteRig.JOY])
	var beat := (now + get_instance_id() % 3000) % 3700
	body.set_blend_shape_value(2, clampf(1.0 - absf(beat - 90.0) / 90.0, 0.12, 1.0) * (1.0 - 0.5 * _angles[AthleteRig.EFFORT]))


## Where the "l" or "r" hand grips, in the world, after the last pose. y runs along what is held, towards the thumb.
func hand(side: StringName) -> Transform3D:
	return rig.skeleton.global_transform * rig.grip(0 if side == &"l" else 1)


func hand_position(side: StringName) -> Vector3:
	return hand(side).origin


## A stand-in until the drawn parts are here: bare limbs, sorted by how far away they are.
func _paint(on: Flat) -> void:
	var skin := _color(look.get("skin"), Color("b9835c"))
	var kit := _color(look.get("kit"), FlatStyle.CORAL)
	var shorts := _color(look.get("shorts_color"), kit.darkened(0.4))
	var parts := []
	for s: String in ["_l", "_r"]:
		parts += [["arm" + s, "forearm" + s, 0.1, skin], ["forearm" + s, "hand" + s, 0.085, skin], ["thigh" + s, "shin" + s, 0.17, shorts],
			["shin" + s, "foot" + s, 0.12, skin], ["foot" + s, "toes" + s, 0.1, FlatStyle.LINE]]
	parts += [["hips", "neck", 0.3, kit], ["head", "head", 0.24, skin]]
	parts.sort_custom(func(a: Array, b: Array) -> bool: return on.depth(rig.place(a[0]) + rig.place(a[1])) > on.depth(rig.place(b[0]) + rig.place(b[1])))
	for part: Array in parts:
		var a := on.at(rig.place(part[0]))
		var b := on.at(rig.place(part[1]) + (Vector3(0, 0.1, 0) if part[0] == "head" else Vector3()))
		for coat: Array in [[on.px(part[2] + FlatStyle.CONTOUR_M * 2.0), FlatStyle.INK], [on.px(part[2]), part[3]]]:
			on.draw_circle(a, coat[0] / 2.0, coat[1])
			on.draw_circle(b, coat[0] / 2.0, coat[1])
			on.draw_line(a, b, coat[1], coat[0])
