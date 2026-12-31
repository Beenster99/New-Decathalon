class_name SandBurst
extends Node3D
## Sand thrown up by a landing. How far the burst has got is kept in the place of a node, so that a replay shows it too.

const LASTS_S := 1.1
const GRAINS := 46
const PUFFS := 11
const G := 9.81

var _age := Node3D.new()


func _init() -> void:
	add_child(_age)
	visible = false
	Flat.of(self, _paint, 12)


func start(at: Vector3) -> void:
	position = at
	_age.position.x = 0.0
	reset_physics_interpolation()
	visible = true


func step(delta: float) -> void:
	if visible:
		_age.position.x += delta
		visible = _age.position.x < LASTS_S


func _paint(on: Flat) -> void:
	var t := _age.position.x
	# A crown of sand: puffs that fly out ahead and behind, open, and shrink away. One outline around them all.
	for pass_no in 2:
		for i in PUFFS:
			var luck := fposmod(sin(i * 31.7) * 9173.1, 1.0)
			var share := t / (0.34 + 0.3 * luck)
			if share >= 1.0:
				continue
			var reach := (float(i) / (PUFFS - 1) - 0.36) * 1.9
			var rise := (0.9 - 0.45 * absf(reach)) * (0.7 + 0.6 * luck) * sin(share * PI * 0.9)
			var size := (0.08 + 0.17 * sqrt(share)) * (1.0 - pow(share, 3.0))
			var middle := on.at(Vector3((luck - 0.5) * 0.4, 0.05 + rise, -reach * sqrt(share)))
			if pass_no == 0:
				on.draw_circle(middle, on.px(size + FlatStyle.CONTOUR_M), FlatStyle.INK, true, -1.0, true)
			else:
				on.draw_circle(middle, on.px(size), FlatStyle.light(FlatStyle.SAND) if i % 3 else FlatStyle.SAND, true, -1.0, true)
	for i in GRAINS:
		var luck := fposmod(sin(i * 12.9898) * 43758.5453, 1.0)
		var other := fposmod(sin(i * 78.233) * 12543.123, 1.0)
		var angle := lerpf(0.35, 2.1, luck)
		var speed := lerpf(1.2, 4.4, other)
		var at := Vector3((luck - 0.5) * 0.7, speed * sin(angle) * t - G * t * t / 2.0, -speed * cos(angle) * t)
		if at.y < 0.0:
			continue
		var size := lerpf(0.012, 0.034, fposmod(luck * 7.0, 1.0))
		on.draw_circle(on.at(at), on.px(size + 0.014), FlatStyle.INK, true, -1.0, true)
		on.draw_circle(on.at(at), on.px(size), FlatStyle.SAND if i % 3 else FlatStyle.shade(FlatStyle.SAND), true, -1.0, true)
