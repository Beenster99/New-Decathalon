extends RefCounted
## The painted strips repeat without a seam, the nations' flags are there, and the landing areas fit in front of the stands.

func test_flags_are_loaded() -> String:
	var backdrop := Backdrop.new()
	var usual: int = backdrop._flags.size()
	backdrop.show_nations(["KEN", "NEP", "KEN", "", "???"])
	var chosen: int = backdrop._flags.size()
	backdrop.free()
	return "" if usual >= 15 and chosen == 2 else "%d flags usually, %d of 2 chosen" % [usual, chosen]


func test_strips_repeat() -> String:
	for strip: String in ["hills", "sitting", "clapping", "cheering_a", "cheering_b", "roof", "boards"]:
		var picture: Image = (load("res://stadium/textures/%s.png" % strip) as Texture2D).get_image()
		var wide := picture.get_width()
		var worst := 0
		for y in range(0, picture.get_height(), 2):
			var a := picture.get_pixel(0, y)
			var b := picture.get_pixel(wide - 1, y)
			if absf(a.a - b.a) > 0.5 or (a.a > 0.9 and b.a > 0.9 and absf(a.get_luminance() - b.get_luminance()) > 0.4):
				worst += 1
		if worst > 14:
			return "%s has a seam: %d rows differ" % [strip, worst]
	return ""


## Wherever a throw comes down inside the lines, there is grass behind it.
func test_landing_areas_in_front_of_the_stands() -> String:
	var arena: GDScript = load("res://stadium/arena.gd")
	var view := FlatView.new()
	var wrong := ""
	for row: Array in [["shot_put", &"shot", 23.0, 32.0], ["discus", &"discus", 75.0, 95.0], ["javelin", &"javelin", 95.0, 110.0]]:
		var middle := FlatView.flat_on(TrackPlan.throw_centre(row[1]), &"straight")
		view.look = middle
		view.width = row[3]
		var half := deg_to_rad(TrackPlan.SECTOR_DEGREES[row[1]] / 2.0)
		var far: float = middle.z + sin(half) * (row[2] + TrackPlan.throw_radius(row[1]))
		if arena.wall_far(row[0], view) < far:
			wrong = "%s lands behind the boards" % row[0]
	view.free()
	return wrong


func test_same_sky_for_friends() -> String:
	var rainy := 0
	for seed_value in 200:
		var one := Weather.pick(seed_value, "discus")
		if one != Weather.pick(seed_value, "discus"):
			return "The sky differs between two computers"
		rainy += 1 if one[1] > 0.0 else 0
	return "" if rainy > 15 and rainy < 80 else "Rain in %d of 200" % rainy


## The mats that Jolt knows are the mats that TrackPlan gives.
func test_mats_are_solid() -> String:
	var solids := Solids.new()
	solids._ready()
	var tops := {TrackPlan.HIGH_JUMP * Vector3(0, 0, -2): TrackPlan.HIGH_JUMP_MAT_TOP, TrackPlan.POLE_VAULT * Vector3(0, 0, -3): TrackPlan.VAULT_MAT_TOP}
	var wrong := ""
	for at: Vector3 in tops:
		var top := 0.0
		for body: StaticBody3D in solids.get_children():
			var size: Vector3 = ((body.get_child(0) as CollisionShape3D).shape as BoxShape3D).size
			var off := (body.transform.affine_inverse() * at).abs()
			if off.x < size.x / 2.0 and off.z < size.z / 2.0:
				top = maxf(top, body.position.y + size.y / 2.0)
		if absf(top - tops[at]) > 0.01:
			wrong = "Mat top %.2f, wanted %.2f" % [top, tops[at]]
	solids.free()
	return wrong
