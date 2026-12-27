class_name AthleteFigure
extends RefCounted
## The drawn athlete: makes the parts once for a look, and draws them on a Flat for whatever AthleteRig has worked out.
## Parts are meshes that look/figure.gdshader bends, so a frame costs a few numbers and a dozen drawing calls.

const SHADER := preload("res://athletes/look/figure.gdshader")
const INK := 0
const SKIN := 1
const SHORTS := 5
const SHOE := 6
const HAIR := 8
const BAND := 9
const WHITE := 10
const IRIS := 11
const LIPS := 12
const STUBBLE := 13
const MOUTH := 14
const SHORT_HAIR := 15
enum {PLAIN = 0, LINE = 1, TORSO = 2, LEG_OF_SHORTS = 3, FOOTWEAR = 4, HEAD = 10, HEAD_FLAT = 11}

# Where each chain of joints begins in the shader's list. Left first, then right.
const BODY := 0             # crotch, waist, ribs, top
const NECK := 4             # base, head
const LEGS := [6, 12]       # hip, knee, ankle
const SHOES := [9, 15]      # heel, ball, tip
const ARMS := [18, 24]      # shoulder, elbow, wrist
const HANDS := [21, 27]     # wrist, knuckles, fingertips
const TAIL := 30            # four joints
const THUMBS := [34, 36]
const COLLARS := [38, 40]   # by the neck, shoulder
const JOINTS := 42
const HEAD_M := 0.262       ## chin to crown

## Half widths in metres: [along, sideways, to the front, to the back].
const LEG_M := [[0.0, 0.088, 0.088, 0.098], [0.25, 0.09, 0.094, 0.088], [0.5, 0.08, 0.09, 0.072], [0.75, 0.066, 0.073, 0.057], [0.92, 0.056, 0.063, 0.05],
	[1.08, 0.052, 0.054, 0.05], [1.3, 0.057, 0.043, 0.074], [1.5, 0.051, 0.039, 0.066], [1.75, 0.037, 0.033, 0.041], [2.0, 0.032, 0.03, 0.035]]
const ARM_M := [[0.0, 0.05, 0.055, 0.055], [0.2, 0.055, 0.058, 0.056], [0.45, 0.047, 0.056, 0.05], [0.7, 0.041, 0.045, 0.043], [0.95, 0.039, 0.037, 0.04],
	[1.2, 0.045, 0.044, 0.04], [1.5, 0.037, 0.035, 0.034], [1.8, 0.026, 0.025, 0.025], [2.0, 0.025, 0.024, 0.024]]
const BODY_M := [[0.0, 0.125, 0.07, 0.1], [0.4, 0.158, 0.082, 0.118], [0.75, 0.146, 0.083, 0.092], [1.0, 0.134, 0.083, 0.076], [1.4, 0.148, 0.104, 0.092], [1.8, 0.17, 0.125, 0.112],
	[2.1, 0.18, 0.127, 0.12], [2.4, 0.186, 0.112, 0.116], [2.65, 0.17, 0.088, 0.1], [2.85, 0.115, 0.066, 0.082], [3.0, 0.066, 0.052, 0.062]]
const BODY_F := [[0.0, 0.13, 0.066, 0.105], [0.4, 0.16, 0.078, 0.125], [0.75, 0.136, 0.076, 0.085], [1.0, 0.116, 0.073, 0.067], [1.4, 0.124, 0.084, 0.075], [1.8, 0.136, 0.124, 0.09],
	[2.1, 0.146, 0.13, 0.102], [2.4, 0.15, 0.097, 0.1], [2.65, 0.138, 0.074, 0.086], [2.85, 0.092, 0.056, 0.068], [3.0, 0.053, 0.044, 0.05]]
const FOOT_M := [[0.0, 0.034, 0.05, 0.042], [0.35, 0.036, 0.05, 0.04], [1.0, 0.045, 0.034, 0.031], [2.0, 0.036, 0.021, 0.024]]
const HAND_M := [[0.0, 0.023, 0.026, 0.026], [0.5, 0.022, 0.04, 0.036], [1.0, 0.021, 0.041, 0.037], [2.0, 0.014, 0.03, 0.03]]

## The head, 1 from chin to crown, seen from the front and from the side looking right: crown, then down the face to the chin and up behind.
const FACE_FRONT := [[0.0, 0.5], [0.16, 0.475], [0.275, 0.36], [0.325, 0.17], [0.326, 0.07], [0.325, -0.04], [0.312, -0.13], [0.29, -0.22], [0.245, -0.32], [0.15, -0.445],
	[0.0, -0.5], [-0.15, -0.445], [-0.265, -0.29], [-0.32, -0.1], [-0.328, 0.12], [-0.25, 0.38]]
const FACE_SIDE := [[-0.03, 0.5], [0.17, 0.465], [0.315, 0.33], [0.36, 0.16], [0.335, 0.065], [0.448, -0.085], [0.365, -0.145], [0.374, -0.225], [0.34, -0.3], [0.352, -0.42],
	[0.25, -0.5], [0.03, -0.41], [-0.1, -0.3], [-0.27, -0.24], [-0.44, 0.03], [-0.34, 0.36]]

static var _known := {}

var material := ShaderMaterial.new()
var parts := {}
var tail := ""
var _tail_long := 0.1
var _body := 1.0            ## this athlete's height against a tall man's
var _colours := PackedVector4Array()
var _joint_at := PackedVector4Array()
var _joint_axes := PackedVector4Array()
var _place := Transform3D()
var _turn := Basis()

# What is being built.
var _at := PackedVector2Array()
var _uv := PackedVector2Array()
var _one := PackedFloat32Array()
var _two := PackedFloat32Array()
var _tone := PackedColorArray()
var _index := PackedInt32Array()


func _init(look: Dictionary, colours: Array, rig: AthleteRig) -> void:
	_body = rig.size
	material.shader = SHADER
	_joint_at.resize(JOINTS)
	_joint_axes.resize(JOINTS)
	for colour: Color in colours:
		_colours.append(Vector4(colour.r, colour.g, colour.b, 1.0))
	material.set_shader_parameter("colours", _colours)
	material.set_shader_parameter("pattern", int(look.get("pattern", 0)))
	material.set_shader_parameter("cut", {"racer": 1, "crop": 2, "sleeve": 3}.get(look.get("top", "singlet"), 0))
	var style: String = look.get("hair", "short")
	tail = {"ponytail": "ponytail", "plait": "plait", "braids": "braids"}.get(style, "")
	var shape := {}
	for key: String in ["figure", "hair", "beard", "stubble", "scalp", "top", "shorts", "muscle", "weight", "face", "freckles", "brow", "curl", "height_m"]:
		shape[key] = look.get(key)
	var key := str(shape)
	if not _known.has(key):
		_make(look)
		_known[key] = parts
	parts = _known[key]


# ---- drawing

## Draws the body as rig has it now.
func draw(on: Flat, rig: AthleteRig, smile: float, open: float, shut: float) -> void:
	var o := on.at(Vector3.ZERO)
	var x := on.at(Vector3.RIGHT) - o
	var y := on.at(Vector3.UP) - o
	var z := on.at(Vector3.BACK) - o
	var metre := on.px(1.0)
	var deep := Vector3(on.depth(Vector3.RIGHT), on.depth(Vector3.UP), on.depth(Vector3.BACK))
	# Places lean with the picture's LIFT; the thickness of a limb is seen straight from the side.
	var place := Basis(Vector3(x.x, x.y, deep.x), Vector3(y.x, y.y, deep.y), Vector3(z.x, z.y, deep.z))
	var lift := FlatView.LIFT * metre
	var turn := Basis(Vector3(x.x, x.y + deep.x * lift, deep.x), Vector3(y.x, y.y + deep.y * lift, deep.y), Vector3(z.x, z.y + deep.z * lift, deep.z))
	_place = Transform3D(place, Vector3(o.x, o.y, 0))
	_turn = turn
	var s := _body
	var hips := rig.hips
	var waist := rig.waist
	var chest := rig.chest
	_joint(0, rig.hips_place + hips * Vector3(0, -0.075, -0.005) * s, hips.x, -hips.z)
	_joint(1, rig.places.belly + waist * Vector3(0, -0.035, -0.022) * s, waist.x, -waist.z)
	_joint(2, rig.places.chest + chest * Vector3(0, 0.06, -0.03) * s, chest.x, -chest.z)
	var top: Vector3 = rig.places.neck + chest * Vector3(0, -0.012, 0) * s
	_joint(3, top, chest.x, -chest.z)
	_joint(4, top - chest * Vector3(0, 0.05, 0) * s, chest.x, -chest.z)
	var skull: Vector3 = rig.places.head + rig.head * Vector3(0, 0.036, -0.026) * s
	_joint(5, rig.places.head + rig.head * Vector3(0, 0.0, 0.01) * s, rig.head.x, -rig.head.z)
	for k in 2:
		var side := "_l" if k == 0 else "_r"
		var out := -1.0 if k == 0 else 1.0
		var thigh: Basis = rig.thighs[k]
		var shin: Basis = rig.shins[k]
		var foot: Basis = rig.feet[k]
		var toes: Basis = rig.toes[k]
		var ankle: Vector3 = rig.places["foot" + side]
		var i: int = LEGS[k]
		_joint(i, rig.places["thigh" + side], thigh.x, -thigh.z)
		_joint(i + 1, rig.places["shin" + side], shin.x, -shin.z)
		_joint(i + 2, ankle, shin.x, -shin.z)
		var ball := ankle + foot * (rig.ball_from_ankle + Vector3(0, 0.013, 0.012) * s)
		_joint(i + 3, ankle + foot * Vector3(0, 0.043 * s - rig.ankle_height, 0.032 * s), foot.x, foot.y)
		_joint(i + 4, ball, foot.x, foot.y)
		_joint(i + 5, ball + toes * Vector3(0, -0.007, -0.072) * s, toes.x, toes.y)
		var arm: Basis = rig.arms[k]
		var fore: Basis = rig.fores[k]
		var hand: Basis = rig.hands[k]
		var wrist: Vector3 = rig.places["hand" + side]
		var closed: float = rig.grips[k]
		i = ARMS[k]
		_joint(i, rig.places["arm" + side] - chest.y * 0.026 * s, arm.x, -arm.z)
		_joint(i + 1, rig.places["forearm" + side], fore.x, -fore.z)
		_joint(i + 2, wrist, fore.x, -fore.z)
		var palm := hand.x * -out
		var knuckles := wrist - hand.y * 0.088 * s
		var bend := closed * 2.1
		_joint(i + 3, wrist + hand.y * 0.01, hand.x, -hand.z)
		_joint(i + 4, knuckles, hand.x, -hand.z)
		_joint(i + 5, knuckles + (palm * sin(bend) - hand.y * cos(bend)) * (0.078 - 0.042 * closed) * s, hand.x, -hand.z)
		_joint(COLLARS[k], top + chest * Vector3(0.035 * out, -0.075, 0) * s, chest.x, -chest.z)
		_joint(COLLARS[k] + 1, rig.places["arm" + side] - chest.y * 0.022 * s, chest.x, -chest.z)
		i = THUMBS[k]
		_joint(i, wrist + (-hand.y * 0.03 - hand.z * 0.022) * s, hand.x, -hand.z)
		_joint(i + 1, wrist + (-hand.y * 0.082 - hand.z * (0.052 - 0.03 * closed) + palm * (0.012 + 0.012 * closed)) * s, hand.x, -hand.z)
	if tail != "":
		_hang(rig, skull)
	material.set_shader_parameter("joint_at", _joint_at)
	material.set_shader_parameter("joint_axes", _joint_axes)
	material.set_shader_parameter("metre", metre)
	material.set_shader_parameter("real_metre", metre * on.get_viewport().get_stretch_transform().get_scale().x)
	# The head turns between drawn views.
	var middle := place * skull
	var up := turn * rig.head.y
	var face := turn * -rig.head.z
	var up_px := Vector2(up.x, up.y)
	up_px = (up_px / maxf(up_px.length(), 0.001)) if up_px.length() > 0.15 * metre else Vector2(0, -1)
	var ahead := Vector2(face.x, face.y).dot(Vector2(-up_px.y, up_px.x)) / metre
	var round_deg := atan2(absf(ahead), -face.z) / (PI / 2.0)      # 0 towards us, 1 from the side, 2 away
	material.set_shader_parameter("head_at", Vector4(middle.x + o.x, middle.y + o.y, up_px.x * HEAD_M * s * metre, up_px.y * HEAD_M * s * metre))
	material.set_shader_parameter("head_view", Vector4(maxf(0.0, 1.0 - round_deg), 1.0 - absf(1.0 - round_deg), maxf(0.0, round_deg - 1.0), 1.0 if ahead >= 0.0 else -1.0))
	material.set_shader_parameter("mood", Vector3(smile, open, shut))
	on.material = material
	_order(on, rig, turn, face.z)


func _joint(i: int, spot: Vector3, right: Vector3, front: Vector3) -> void:
	var p := _place * spot
	var r := _turn * right
	var f := _turn * front
	_joint_at[i] = Vector4(p.x, p.y, r.z, f.z)
	_joint_axes[i] = Vector4(r.x, r.y, f.x, f.y)


## Far limbs, then the body and head, then near limbs.
func _order(on: Flat, rig: AthleteRig, turn: Basis, away: float) -> void:
	var middle := (turn * (rig.places.chest as Vector3)).z
	var low := (turn * rig.hips_place).z
	var limbs := []
	for k in 2:
		var side := "_l" if k == 0 else "_r"
		var arm: float = (turn * ((rig.places["arm" + side] + rig.places["forearm" + side] * 1.5 + rig.places["hand" + side] * 1.5) / 4.0)).z - middle
		var leg: float = (turn * ((rig.places["thigh" + side] * 2.0 + rig.places["shin" + side] + rig.places["foot" + side]) / 4.0)).z - low
		limbs.append([arm, "arm%d" % k])
		limbs.append([leg - 0.045, "leg%d" % k])      # side by side, both lie over the hips
	limbs.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	_put(on, "under")
	for limb: Array in limbs:
		if limb[0] > 0.0:
			_put(on, limb[1] + "_under")
			_put(on, limb[1])
	for limb: Array in limbs:
		if limb[0] <= 0.0:
			_put(on, limb[1] + "_under")
	if tail != "" and away <= 0.3:
		_put(on, "tail")
	_put(on, "body")
	_put(on, "head")
	if tail != "" and away > 0.3:
		_put(on, "tail")
	for limb: Array in limbs:
		if limb[0] <= 0.0:
			_put(on, limb[1])


func _put(on: Flat, part: String) -> void:
	on.draw_mesh(parts[part], null)


## Tied hair falls straight down from the back of the head, blown back by speed.
func _hang(rig: AthleteRig, skull: Vector3) -> void:
	var head := rig.head
	var root := skull + head * (Vector3(0, 0.03, 0.1) if tail == "ponytail" else Vector3(0, -0.035, 0.095)) * _body
	var back := head.z
	back.y = 0.0
	back = back.normalized() if back.length() > 0.2 else Vector3.BACK
	var lag := rig.angles[AthleteRig.TAIL_LAG]
	var swing := rig.angles[AthleteRig.TAIL_SWING]
	for i in 4:
		_joint(TAIL + i, root, head.x, back)
		var out := lag + (0.5 if tail == "ponytail" else 0.12) * (1.0 - i * 0.4)
		root += (Vector3.DOWN * cos(out) + back * sin(out) + head.x * swing * (0.5 + 0.5 * i)) * _tail_long * _body


# ---- making the parts

func _make(look: Dictionary) -> void:
	parts = {}
	var woman: bool = look.get("figure", "m") == "f"
	var strong: float = float(look.get("muscle", 0.72)) - 0.75
	var heavy: float = float(look.get("weight", 0.42)) - 0.42
	var limb := (0.89 if woman else 1.0) * (1.0 + 0.42 * strong + 0.22 * heavy) * _body
	var arm := (0.8 if woman else 1.0) * (1.0 + 0.62 * strong + 0.2 * heavy) * _body
	var ink := FlatStyle.CONTOUR_M * 0.62      # the other half of the line lies under the colour's edge
	var shorts: String = look.get("shorts", "half")
	var hem: float = {"short": 0.3, "half": 0.62, "loose": 0.5}.get(shorts, 0.55)
	var loose: float = {"short": 1.05, "half": 1.06, "loose": 1.2}.get(shorts, 1.06)
	for k in 2:
		var leg: int = LEGS[k]
		var foot: int = SHOES[k]
		_tube(leg, LEG_M, limb * loose, 0.0, minf(0.6, hem), LINE, INK, ink, true, false)
		_done("leg%d_under" % k)
		_tube(leg, LEG_M, limb, 0.3, 2.0, LINE, INK, ink, false, false, 0.25)
		_tube(leg, LEG_M, limb, 0.99, 1.01, LINE, INK, ink, true, true)      # a knee that points at us
		_tube(leg, LEG_M, limb, 0.0, 2.0, PLAIN, SKIN)
		_tube(leg, LEG_M, limb, 0.99, 1.01, PLAIN, SKIN, 0.0, true, true)
		_tube(leg, LEG_M, limb * 1.09, 1.8, 2.0, PLAIN, WHITE)
		_tube(foot, FOOT_M, _body, 0.0, 2.0, LINE, INK, ink, true, true)
		_tube(foot, FOOT_M, _body, 0.0, 2.0, FOOTWEAR, SHOE, 0.0, true, true)
		_tube(leg, LEG_M, limb * loose, 0.3, hem + 0.028, LINE, INK, ink, false, false, 0.2, -9.0, 0.12 if shorts == "loose" else 0.03)
		_tube(leg, LEG_M, limb * loose, 0.0, hem, LEG_OF_SHORTS, SHORTS, 0.0, true, false, 0.0, -9.0, 0.12 if shorts == "loose" else 0.03)
		_done("leg%d" % k)
		var from: int = ARMS[k]
		var hand: int = HANDS[k]
		_tube(from, ARM_M, arm, 0.0, 0.5, LINE, INK, ink, true, false)
		_done("arm%d_under" % k)
		_tube(THUMBS[k], [[0.0, 0.014, 0.014, 0.014], [1.0, 0.012, 0.012, 0.012]], _body, 0.0, 1.0, LINE, INK, ink, true, true)
		_tube(hand, HAND_M, _body, 0.0, 2.0, LINE, INK, ink, false, true)
		_tube(from, ARM_M, arm, 0.16, 2.0, LINE, INK, ink, false, false, 0.25)
		_tube(from, ARM_M, arm, 0.99, 1.01, LINE, INK, ink, true, true)
		_tube(from, ARM_M, arm, 0.0, 2.0, PLAIN, SKIN, 0.0, true, true)
		_tube(from, ARM_M, arm, 0.99, 1.01, PLAIN, SKIN, 0.0, true, true)
		_tube(hand, HAND_M, _body, 0.0, 2.0, PLAIN, SKIN, 0.0, true, true)
		_tube(THUMBS[k], [[0.0, 0.014, 0.014, 0.014], [1.0, 0.012, 0.012, 0.012]], _body, 0.0, 1.0, PLAIN, SKIN, 0.0, true, true)
		if look.get("top", "singlet") == "sleeve":
			_tube(from, ARM_M, arm * 1.1, 0.1, 0.55, LINE, INK, ink, false, false, 0.25)
			_tube(from, ARM_M, arm * 1.1, 0.0, 0.5, PLAIN, 2, 0.0, true, false)
		_done("arm%d" % k)
	var body := []
	for row: Array in BODY_F if woman else BODY_M:
		var middle := smoothstep(0.2, 0.8, row[0]) * (1.0 - smoothstep(1.2, 1.9, row[0]))
		var chest := smoothstep(1.4, 2.1, row[0])
		var more := 1.0 + heavy * (0.25 + 0.6 * middle) + strong * 0.45 * chest
		body.append([row[0], row[1] * more, row[2] * (more + heavy * 0.7 * middle), row[3] * more])
	for k in 2:
		_tube(COLLARS[k], [[0.0, 0.05, 0.055, 0.06], [1.0, 0.046, 0.05, 0.05]], arm, 0.0, 1.0, LINE, INK, ink, false, true)
	_tube(BODY, body, _body, 0.0, 0.7, LINE, INK, ink, true, false)
	_done("under")
	var throat := (0.047 if woman else 0.06) * (1.0 + 0.6 * strong + 0.4 * heavy)
	var neck := [[0.0, throat * 1.15, throat * 1.05, throat * 1.1], [1.0, throat, throat * 0.95, throat]]
	_tube(NECK, neck, _body, 0.0, 1.0, LINE, INK, ink, false, false)
	var collar := [[0.0, 0.05, 0.055, 0.06], [1.0, 0.046, 0.05, 0.05]]
	for k in 2:
		_tube(COLLARS[k], collar, arm, 0.0, 1.0, PLAIN, SKIN, 0.0, true, true)
	_tube(BODY, body, _body, 0.45, 3.0, LINE, INK, ink, false, true, 0.2)
	_tube(BODY, body, _body, 0.0, 3.0, TORSO, 2, 0.0, true, true)
	_tube(NECK, neck, _body, 0.0, 1.0, PLAIN, SKIN)
	_done("body")
	_draw_head(look, woman)
	_done("head")
	if tail != "":
		var thick: Array = {"ponytail": [[0.0, 0.026, 0.026, 0.026], [0.8, 0.046, 0.044, 0.044], [2.0, 0.036, 0.034, 0.034], [3.0, 0.008, 0.008, 0.008]],
			"plait": [[0.0, 0.03, 0.03, 0.03], [3.0, 0.014, 0.014, 0.014]], "braids": [[0.0, 0.055, 0.04, 0.04], [2.6, 0.05, 0.034, 0.034], [3.0, 0.036, 0.024, 0.024]]}[tail]
		_tail_long = 0.09
		_tube(TAIL, thick, _body, 0.0, 3.0, LINE, INK, ink, true, true)
		_tube(TAIL, thick, _body, 0.0, 3.0, PLAIN, HAIR, 0.0, true, true)
		if tail == "plait":
			for i in 7:
				_tube(TAIL, thick, _body, 0.3 + i * 0.38, 0.34 + i * 0.38, LINE, INK)
		elif tail == "braids":
			for f: float in [-0.5, 0.0, 0.5]:
				_tube(TAIL, thick, _body, 0.1, 2.9, LINE, INK, 0.0, false, false, 0.0, f)
		_tube(TAIL, thick, _body * 1.12, 0.12, 0.42, PLAIN, BAND)
		_done("tail")


func _done(part: String) -> void:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _at
	arrays[Mesh.ARRAY_TEX_UV] = _uv
	arrays[Mesh.ARRAY_CUSTOM0] = _one
	arrays[Mesh.ARRAY_CUSTOM1] = _two
	arrays[Mesh.ARRAY_COLOR] = _tone
	arrays[Mesh.ARRAY_INDEX] = _index
	var mesh := ArrayMesh.new()
	var four := Mesh.ARRAY_CUSTOM_RGBA_FLOAT
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, four << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT | four << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT)
	parts[part] = mesh
	_at = PackedVector2Array()
	_uv = PackedVector2Array()
	_one = PackedFloat32Array()
	_two = PackedFloat32Array()
	_tone = PackedColorArray()
	_index = PackedInt32Array()


static func _widths(rows: Array, u: float) -> Vector3:
	var i := 0
	while i < rows.size() - 2 and u > rows[i + 1][0]:
		i += 1
	var a: Array = rows[i]
	var b: Array = rows[i + 1]
	var gap: float = b[0] - a[0]
	var out := Vector3()
	var t := clampf((u - a[0]) / gap, 0.0, 1.0)
	for c in 3:
		# A smooth line through the numbers.
		var before: float = (b[c + 1] - rows[i - 1][c + 1]) / (b[0] - rows[i - 1][0]) if i > 0 else (b[c + 1] - a[c + 1]) / gap
		var after: float = (rows[i + 2][c + 1] - a[c + 1]) / (rows[i + 2][0] - a[0]) if i < rows.size() - 2 else (b[c + 1] - a[c + 1]) / gap
		out[c] = RunCycle._hermite(a[c + 1], before * gap, b[c + 1], after * gap, t)
	return out


## A limb from joint base, between two places along it. ink makes it that much bigger all round. cap0 and cap1 round its ends off.
## grow lets the ink swell from nothing over that length. thread is a thin line along the limb instead of its whole width.
func _tube(base: int, rows: Array, size: float, from: float, to: float, part: int, colour: int, ink := 0.0, cap0 := false, cap1 := false, grow := 0.0, thread := -9.0, flare := 0.0) -> void:
	var lines := []                        # along, share across, metres past the end, ink across, ink along
	if cap0:
		for i in 4:
			var a := (1.0 - i / 4.0) * PI / 2.0
			lines.append([from, cos(a), -sin(a)])
	var steps := maxi(int(ceilf((to - from) / 0.075)), 1)
	for i in steps + 1:
		lines.append([lerpf(from, to, float(i) / steps), 1.0, 0.0])
	if cap1:
		for i in range(1, 5):
			var a := i / 4.0 * PI / 2.0
			lines.append([to, cos(a), sin(a)])
	var last: float = rows[-1][0]
	var tone := Color8(colour, 0, 0)
	var start := _at.size()
	for line: Array in lines:
		var u: float = line[0]
		var w := _widths(rows, u) * size * (1.0 + flare * maxf(0.0, (u - from) / (to - from)))
		var past: float = line[2] * (w.x + w.y + w.z) / 3.0 * (0.8 if part != LINE or ink > 0.0 else 1.0)
		var line_ink := ink * (1.0 + 0.16 * sin(u * 9.0 + base * 1.7))      # a hand never draws quite evenly
		if grow > 0.0:
			line_ink *= smoothstep(from, from + grow, u)
		var along := base + minf(u, last - 0.0005)
		for f: float in ([-1.0, 0.0, 1.0] if thread < -1.0 else [thread - 0.09, thread, thread + 0.09]):
			_at.append(Vector2(along, f * line[1]))
			_uv.append(Vector2(past, part))
			_one.append_array([w.x, w.y, w.z, line_ink])
			_two.append_array([f * line[1] if thread < -1.0 else 0.0, line[2], 0.0, 0.0])
			_tone.append(tone)
	for i in lines.size() - 1:
		for j in 2:
			var a := start + i * 3 + j
			_index.append_array([a, a + 1, a + 3, a + 1, a + 4, a + 3])


# ---- the head

## One point of a head drawing: seen from the front, from the side, from behind; and what smiling, opening the mouth and blinking move.
static func _spot(front: Vector2, side: Vector2, back: Vector2, mood := Vector3()) -> Array:
	return [front, side, back, mood]


func _add(point: Array, colour: int, part: int) -> int:
	_at.append(point[0])
	_uv.append(Vector2(0, part))
	_one.append_array([point[1].x, point[1].y, point[2].x, point[2].y])
	_two.append_array([point[3].x, point[3].y, point[3].z, 0.0])
	_tone.append(Color8(colour, 0, 0))
	return _at.size() - 1


## A filled round shape; points go round it.
func _fill(points: Array, colour: int, part := HEAD_FLAT) -> void:
	var middle := [Vector2(), Vector2(), Vector2(), Vector3()]
	for point: Array in points:
		for i in 4:
			middle[i] += point[i] / points.size()
	var hub := _add(middle, colour, part)
	for point: Array in points:
		_add(point, colour, part)
	for i in points.size():
		_index.append_array([hub, hub + 1 + i, hub + 1 + (i + 1) % points.size()])


## A filled band between two lines of points.
func _band(one: Array, two: Array, colour: int, part := HEAD_FLAT) -> void:
	var start := _at.size()
	for i in one.size():
		_add(one[i], colour, part)
		_add(two[i], colour, part)
	for i in one.size() - 1:
		var a := start + i * 2
		_index.append_array([a, a + 1, a + 2, a + 1, a + 3, a + 2])


## An inked line through points, that thick (front, side, back) to its left and right.
func _ink_line(points: Array, closed: bool, inner: float, outer: float, colour := INK, seen := Vector3.ONE, taper := false) -> void:
	var one := []
	var two := []
	var n := points.size()
	for i in n + (1 if closed else 0):
		var here: Array = points[i % n]
		var before: Array = points[(i - 1 + n) % n] if closed or i > 0 else here
		var after: Array = points[(i + 1) % n] if closed or i < n - 1 else here
		var thick := 1.0 + 0.18 * sin(i * 0.7)
		if taper:
			thick = 0.35 + 0.75 * sin(PI * i / (n - 1.0))
		var a := here.duplicate()
		var b := here.duplicate()
		for v in 3:
			var way: Vector2 = after[v] - before[v]
			var side := Vector2(-way.y, way.x).normalized() * seen[v] * thick
			a[v] = here[v] + side * outer
			b[v] = here[v] - side * inner
		one.append(a)
		two.append(b)
	_band(one, two, colour)


static func _smooth(points: Array, closed: bool, steps := 4) -> Array:
	var out := []
	var n := points.size()
	for i in n if closed else n - 1:
		var p := []
		for j in [i - 1, i, i + 1, i + 2]:
			p.append(points[(j + n) % n] if closed else points[clampi(j, 0, n - 1)])
		for s in steps:
			var spot := []
			for v in 3:
				spot.append((p[1][v] as Vector2).cubic_interpolate(p[2][v], p[0][v], p[3][v], float(s) / steps))
			spot.append((p[1][3] as Vector3).lerp(p[2][3], float(s) / steps))
			out.append(spot)
	if not closed:
		out.append(points[-1])
	return out


## An oval: centre and half size from the front, the side and behind.
static func _oval(front: Vector4, side: Vector4, back: Vector4, blink := 0.0, n := 14) -> Array:
	var out := []
	for i in n:
		var a := TAU * i / n
		var way := Vector2(sin(a), cos(a))
		out.append(_spot(Vector2(front.x, front.y) + way * Vector2(front.z, front.w), Vector2(side.x, side.y) + way * Vector2(side.z, side.w),
			Vector2(back.x, back.y) + way * Vector2(back.z, back.w), Vector3(0, 0, -way.y * front.w * blink)))
	return out


static func _line(front: Array, side: Array, back: Array = [], moods: Array = []) -> Array:
	var out := []
	for i in front.size():
		out.append(_spot(Vector2(front[i][0], front[i][1]), Vector2(side[i][0], side[i][1]), Vector2(back[i][0], back[i][1]) if back else Vector2(front[i][0], front[i][1]) * 0.6,
			moods[i] if moods else Vector3()))
	return out


func _draw_head(look: Dictionary, woman: bool) -> void:
	var face: Dictionary = look.get("face") if look.get("face") is Dictionary else {}
	var get_it := func(key: String) -> float: return float(face.get(key, 0.0))
	var square: float = get_it.call("head-square") + 0.7 * get_it.call("head-rectangular") + 0.5 * get_it.call("chin-width") + 0.4 * get_it.call("chin-bones") - 0.6 * get_it.call("head-triangular") \
		- 0.5 * get_it.call("head-invertedtriangular") - 0.35 * get_it.call("head-oval") + (-0.25 if woman else 0.1)
	var full: float = 0.8 * get_it.call("head-round") + 1.2 * get_it.call("head-fat") + 0.3 * get_it.call("cheek-volume") + 0.35 * get_it.call("cheek-inner")
	var long: float = get_it.call("head-rectangular") - 0.6 * get_it.call("head-round") + 0.4 * get_it.call("forehead-scale-vert") + 0.4 * get_it.call("chin-height")
	var nose: float = 0.9 * get_it.call("nose-scale-depth") + 0.6 * get_it.call("nose-point") + 0.5 * get_it.call("nose-volume") + 0.35 * get_it.call("nose-scale-vert") + (-0.3 if woman else 0.05)
	var hump: float = get_it.call("nose-hump") + 0.5 * get_it.call("nose-curve")
	var chin: float = get_it.call("chin-prominent") + 0.5 * get_it.call("chin-bones") + 0.3 * get_it.call("chin-width") + (-0.25 if woman else 0.15)
	var points := []
	for i in FACE_FRONT.size():
		var f := Vector2(FACE_FRONT[i][0], FACE_FRONT[i][1])
		var s := Vector2(FACE_SIDE[i][0], FACE_SIDE[i][1])
		var jaw := smoothstep(-0.05, -0.32, f.y)
		f.x *= 1.0 + 0.16 * square * jaw + 0.1 * full * smoothstep(0.25, -0.15, f.y)
		f.y *= 1.0 + 0.06 * long
		s.y *= 1.0 + 0.06 * long
		if i == 5:
			s.x += 0.06 * nose
			s.y -= 0.03 * get_it.call("nose-scale-vert")
		elif i == 4:
			s.x += 0.035 * hump
		elif i in [9, 10]:
			s.x += 0.035 * chin
		elif i in [11, 12]:
			s += Vector2(-0.03 * square, -0.035 * square - 0.03 * full)
		points.append(_spot(f, s, f))
	points = _smooth(points, true)
	var ink := 0.066
	var ears := [_oval(Vector4(-0.335, 0.0, 0.055, 0.1), Vector4(-0.055, -0.005, 0.052, 0.088), Vector4(0.335, 0.0, 0.05, 0.1)), _oval(Vector4(0.335, 0.0, 0.055, 0.1), Vector4(-0.05, 0.0, 0.0, 0.0), Vector4(-0.335, 0.0, 0.05, 0.1))]
	for ear: Array in ears:
		_ink_line(ear, true, 0.02, ink * 0.8)
		_fill(ear, SKIN)
	_ink_line(points, true, 0.02, ink)
	_fill(points, SKIN, HEAD)
	_beard(look)
	# Eyes. The far one slips behind the nose as the head turns.
	var bright: float = 1.0 + 0.18 * get_it.call("eye-scale")
	var brow := (0.034 if woman else 0.046) * clampf(float(look.get("brow", 1.0)), 0.6, 1.3)
	for k in 2:
		var m := -1.0 if k == 0 else 1.0
		var near := 1.0 if k == 0 else 0.0
		var eye := Vector4(0.137 * m, 0.035, 0.068 * bright, 0.05 * bright)
		var eye_side := Vector4(0.228, 0.035, 0.05 * bright, 0.05 * bright) if k == 0 else Vector4(0.33, 0.035, 0.0, 0.0)
		var hidden := Vector4(0.1 * -m, 0.035, 0.0, 0.0)
		_fill(_oval(eye, eye_side, hidden, 0.85), WHITE)
		_fill(_oval(Vector4(0.137 * m, 0.032, 0.037, 0.046), Vector4(0.25 if k == 0 else 0.33, 0.032, 0.026 * near, 0.045 * near), hidden, 0.85, 10), IRIS)
		var lid := _line([[(0.137 - 0.085) * m, 0.05], [0.12 * m, 0.09], [0.165 * m, 0.085], [(0.137 + 0.085) * m, 0.045 + (0.02 if woman else 0.0)]],
			[[0.275, 0.05], [0.25, 0.088], [0.21, 0.085], [0.165, 0.045 + (0.018 if woman else 0.0)]] if k == 0 else [[0.33, 0.05], [0.33, 0.05], [0.33, 0.05], [0.33, 0.05]],
			[[-0.1 * m, 0.05], [-0.1 * m, 0.05], [-0.1 * m, 0.05], [-0.1 * m, 0.05]], [Vector3(0, 0, -0.03), Vector3(0, 0, -0.07), Vector3(0, 0, -0.07), Vector3(0, 0, -0.03)])
		_ink_line(_smooth(lid, false), false, 0.016, 0.016, INK, Vector3(1, near, 0))
		var tilt: float = 0.03 * get_it.call("eyebrows-angle")
		var hair := _line([[0.055 * m, 0.135 - tilt], [0.14 * m, 0.17], [0.235 * m, 0.135 + tilt]], [[0.31, 0.135 - tilt], [0.24, 0.17], [0.15, 0.14 + tilt]] if k == 0 else [[0.34, 0.14], [0.34, 0.14], [0.34, 0.14]],
			[[-0.1 * m, 0.14], [-0.1 * m, 0.14], [-0.1 * m, 0.14]], [Vector3(0.01, 0.02, 0), Vector3(0.02, 0.0, 0), Vector3(0.01, -0.01, 0)])
		_ink_line(_smooth(hair, false), false, brow * 0.5, brow * 0.5, HAIR if not look.get("fair_brow", false) else SHORT_HAIR, Vector3(1, near, 0), true)
	var wing: float = 0.045 + 0.02 * get_it.call("nose-width3") + 0.012 * get_it.call("nose-width2")
	_ink_line(_smooth(_line([[-wing * 0.4, -0.05], [-wing, -0.1], [0.0, -0.128], [wing, -0.1]], [[0.3, -0.07], [0.29, -0.115], [0.325, -0.13], [0.36, -0.135]]), false), false, 0.011, 0.011, INK, Vector3(1, 1, 0), true)
	# The mouth: a line that smiles, and an opening behind it with teeth.
	var broad: float = 0.1 + 0.022 * get_it.call("mouth-scale-horiz")
	var lip: float = 0.02 + (0.016 if woman else 0.004) + 0.02 * get_it.call("mouth-scale-vert") + 0.015 * get_it.call("mouth-upperlip-volume")
	var upper := _smooth(_line([[-broad, -0.235], [-broad * 0.5, -0.232], [0, -0.236], [broad * 0.5, -0.232], [broad, -0.235]], [[0.235, -0.24], [0.27, -0.236], [0.305, -0.234], [0.34, -0.232], [0.372, -0.23]],
		[], [Vector3(0.055, 0.0, 0), Vector3(0.012, 0.025, 0), Vector3(-0.005, 0.03, 0), Vector3(0.012, 0.025, 0), Vector3(0.055, 0.0, 0)]), false)
	var lower := []
	var teeth := []
	for i in upper.size():
		var hang := sin(PI * i / (upper.size() - 1.0))
		var point: Array = upper[i].duplicate()
		point[3] = point[3] + Vector3(0, -0.105 * hang, 0)
		lower.append(point)
		point = upper[i].duplicate()
		point[3] = point[3] + Vector3(0, -0.035 * hang, 0)
		teeth.append(point)
	var under := []
	for i in lower.size():
		var hang := sin(PI * i / (lower.size() - 1.0))
		var point: Array = lower[i].duplicate()
		for v in 2:
			point[v] = point[v] - Vector2(0, lip * 1.5 * hang)
		point[2] = Vector2()
		under.append(point)
	for line: Array in [upper, lower, teeth]:
		for point: Array in line:
			point[2] = Vector2()
	_band(lower, under, LIPS)
	_band(upper, lower, MOUTH)
	_band(upper, teeth, WHITE)
	_ink_line(upper, false, 0.013, 0.013, INK, Vector3(1, 1, 0), true)
	_ink_line(lower, false, 0.008, 0.008, INK, Vector3(1, 1, 0), true)
	# The near ear lies over the cheek from the side; hair may cover its top.
	var ear_in := _smooth(_line([[-0.35, 0.05], [-0.365, 0.0], [-0.345, -0.05]], [[-0.035, 0.04], [-0.078, 0.02], [-0.058, -0.04]], [[0.35, 0.05], [0.36, 0.0], [0.345, -0.05]]), false)
	_hair(look, woman)
	if look.get("hair", "short") != "bob":
		_ink_line(ears[0], true, 0.0, 0.026)
		_fill(ears[0], SKIN)
		_ink_line(ear_in, false, 0.012, 0.012, INK, Vector3.ONE, true)


func _beard(look: Dictionary) -> void:
	var full: bool = float(look.get("beard", 0.0)) > 0.0
	if not full and float(look.get("stubble", 0.0)) < 0.22:
		return
	var grown := 0.035 + float(look.get("beard", 0.0)) * 0.9 if full else 0.0
	var outer := _smooth(_line([[0.325, 0.0], [0.31, -0.16], [0.25, -0.33 - grown], [0.13, -0.46 - grown], [0.0, -0.5 - grown], [-0.13, -0.46 - grown], [-0.25, -0.33 - grown], [-0.31, -0.16], [-0.325, 0.0]],
		[[0.385, -0.165], [0.395, -0.2], [0.365 + grown * 0.5, -0.33], [0.36 + grown * 0.5, -0.43 - grown], [0.24, -0.5 - grown], [0.03, -0.41 - grown * 0.7], [-0.09, -0.3], [-0.1, -0.14], [-0.055, 0.02]]), false)
	var inner := _smooth(_line([[0.3, 0.0], [0.27, -0.12], [0.19, -0.18], [0.1, -0.165], [0.0, -0.155], [-0.1, -0.165], [-0.19, -0.18], [-0.27, -0.12], [-0.3, 0.0]],
		[[0.36, -0.16], [0.34, -0.17], [0.31, -0.165], [0.26, -0.18], [0.19, -0.2], [0.11, -0.19], [0.05, -0.14], [0.02, -0.06], [0.01, 0.02]]), false)
	for point: Array in outer + inner:
		point[2] = Vector2(-point[0].x, minf(point[0].y, -0.3)) * 0.8
	if full:
		_ink_line(outer.slice(6, -4), false, 0.0, 0.05, INK, Vector3(1, 1, 0))
	_band(outer, inner, HAIR if full else STUBBLE)


func _hair(look: Dictionary, woman: bool) -> void:
	var style: String = look.get("hair", "short")
	if style == "bald":
		return
	var up: float = {"short": 0.045, "fade": 0.05, "shaved": 0.004, "crop": 0.06, "curly": 0.085, "tied": 0.02, "bob": 0.05, "braids": 0.022, "plait": 0.022, "topknot": 0.018, "ponytail": 0.024, "bun": 0.024}.get(style, 0.04)
	var tone := SHORT_HAIR if style == "shaved" else HAIR
	var o_front := [[0.335, 0.05], [0.33 + up * 0.6, 0.24], [0.225 + up * 0.4, 0.44 + up * 0.6], [0.0, 0.5 + up], [-0.225 - up * 0.4, 0.44 + up * 0.6], [-0.33 - up * 0.6, 0.24], [-0.338, 0.12], [-0.335, 0.05]]
	var i_front := [[0.31, 0.06], [0.262, 0.22], [0.15, 0.315], [0.0, 0.335], [-0.15, 0.315], [-0.262, 0.22], [-0.3, 0.13], [-0.31, 0.06]]
	var o_side := [[0.325, 0.33], [0.24 + up * 0.5, 0.45 + up * 0.6], [0.0, 0.505 + up], [-0.25 - up * 0.3, 0.44 + up * 0.8], [-0.42 - up, 0.22], [-0.45 - up * 0.8, 0.0], [-0.36, -0.17], [-0.27, -0.25]]
	var i_side := [[0.31, 0.3], [0.21, 0.27], [0.135, 0.17], [0.045, 0.06], [-0.03, 0.12], [-0.13, 0.03], [-0.19, -0.13], [-0.25, -0.24]]
	var i_back := [[0.3, -0.08], [0.25, -0.19], [0.14, -0.24], [0.0, -0.25], [-0.14, -0.24], [-0.25, -0.19], [-0.29, -0.12], [-0.3, -0.08]]
	if style == "bob":
		o_front = [[0.36, -0.3], [0.39, 0.12], [0.26, 0.47], [0.0, 0.55], [-0.26, 0.47], [-0.39, 0.12], [-0.39, -0.12], [-0.36, -0.3]]
		i_front = [[0.25, -0.31], [0.275, 0.06], [0.2, 0.19], [0.0, 0.17], [-0.2, 0.19], [-0.275, 0.06], [-0.27, -0.12], [-0.25, -0.31]]
		o_side = [[0.36, 0.17], [0.28, 0.46], [0.0, 0.55], [-0.28, 0.48], [-0.47, 0.22], [-0.5, -0.02], [-0.46, -0.22], [-0.38, -0.36]]
		i_side = [[0.34, 0.15], [0.23, 0.17], [0.13, 0.13], [0.09, 0.0], [0.07, -0.12], [0.05, -0.22], [0.02, -0.32], [-0.08, -0.36]]
		i_back = [[0.35, -0.32], [0.25, -0.36], [0.12, -0.37], [0.0, -0.37], [-0.12, -0.37], [-0.25, -0.36], [-0.3, -0.34], [-0.35, -0.32]]
	elif style == "crop":          # swept up and forward
		o_side[0] = [0.385, 0.4]
		o_side[1] = [0.27, 0.55]
		o_front[2] = [0.27, 0.49]
		o_front[3] = [0.06, 0.6]
	var outer := _smooth(_line(o_front, o_side, o_front), false)
	var inner := _smooth(_line(i_front, i_side, i_back), false)
	if style == "curly" or (style == "fade" and float(look.get("curl", 0.0)) > 0.95):
		for i in outer.size():
			for v in 3:
				var bump := 0.026 * absf(sin(i * PI / 2.6)) * sin(PI * clampf(i / (outer.size() - 1.0) * 1.1, 0.0, 1.0))
				outer[i][v] = outer[i][v] + (outer[i][v] as Vector2).normalized() * bump
	var buns: Array = {"bun": [_oval(Vector4(0.0, 0.5, 0.0, 0.0), Vector4(-0.5, 0.2, 0.125, 0.13), Vector4(0.0, 0.2, 0.15, 0.14))],
		"topknot": [_oval(Vector4(0.0, 0.6, 0.12, 0.1), Vector4(-0.27, 0.55, 0.12, 0.11), Vector4(0.0, 0.58, 0.12, 0.11))],
		"tied": [_oval(Vector4(0.0, 0.0, 0.0, 0.0), Vector4(-0.51, -0.02, 0.1, 0.12), Vector4(0.0, -0.02, 0.12, 0.13))]}.get(style, [])
	var behind := []
	for bun: Array in buns:
		_ink_line(bun, true, 0.02, 0.06)
		_fill(bun, HAIR)
	var loop := outer.duplicate()
	var turned := inner.duplicate()
	turned.reverse()
	if style != "shaved":
		_ink_line(outer, false, 0.02, 0.062)
	if style == "fade":                    # the sides are cut close
		_band(outer, inner, SHORT_HAIR)
		var edge := []
		for i in outer.size():
			var one: Array = outer[i].duplicate()
			var t := i / (outer.size() - 1.0)
			for v in 3:
				var high: float = [0.3, lerpf(0.33, 0.2, t), 0.26][v]
				var p: Vector2 = one[v]
				one[v] = Vector2(p.x * (0.93 if p.y > high else 1.0), minf(p.y, high + 0.02 * sin(i * 1.3)))
			edge.append(one)
		_band(outer, edge, HAIR)
	else:
		_band(outer, inner, tone)
		if style != "shaved":
			_ink_line(inner, false, 0.012, 0.012, INK, Vector3.ONE, true)
	if style in ["ponytail", "plait", "bun", "topknot", "tied", "braids"]:      # strands pulled back
		for t: float in [0.3, 0.55, 0.8]:
			var strand := []
			for i in range(3, outer.size() - 6, 3):
				var a: Array = outer[i]
				var b: Array = inner[i]
				strand.append(_spot(a[0].lerp(b[0], t), a[1].lerp(b[1], t), a[2].lerp(b[2], t * 0.8)))
			_ink_line(_smooth(strand, false, 2), false, 0.007, 0.007, INK, Vector3(1, 1, 1), true)
	if woman and style != "bob":           # a thin band keeps it out of the eyes
		var low := []
		var high := []
		for i in range(2, outer.size() - 9):
			low.append(_spot(outer[i][0].lerp(inner[i][0], 0.72), outer[i][1].lerp(inner[i][1], 0.72), outer[i][2].lerp(inner[i][2], 0.3)))
			high.append(_spot(outer[i][0].lerp(inner[i][0], 0.42), outer[i][1].lerp(inner[i][1], 0.42), outer[i][2].lerp(inner[i][2], 0.15)))
		_band(high, low, BAND)
