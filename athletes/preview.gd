extends Node3D
## For looking at athletes while making them; the game never opens it. For example:
## xvfb-run -a godot --windowed --resolution 1400x900 --audio-driver Dummy res://athletes/preview.tscn -- --shot=/tmp/a.png --who=player_m,player_f
##   --move=run --at=0,1.2,2.4 --speed=10 --view=side|front|back|threequarter|face --gap=1.2

## --batch=<file> makes many pictures in one go: each line holds one picture's arguments.

func _ready() -> void:
	var given := OS.get_cmdline_user_args()
	if given.size() > 0 and given[0].begins_with("--batch="):
		for line in FileAccess.get_file_as_string(given[0].get_slice("=", 1)).split("\n", false):
			await _picture(line.split(" ", false))
			for child in get_children():
				child.free()
	else:
		await _picture(given)
	if "--shot" in " ".join(given) or "--batch" in " ".join(given):
		get_tree().quit()


func _picture(given: PackedStringArray) -> void:
	var args := {"who": "player_m", "move": "stand", "at": "0", "speed": "0", "view": "front", "gap": "1.1", "shot": "", "look": "{}", "zoom": "1", "height": "0.95", "hold": ""}
	for arg in given:
		args[arg.get_slice("=", 0).trim_prefix("--")] = arg.substr(arg.find("=") + 1)
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.background_mode = Environment.BG_COLOR
	world.environment.background_color = Color(0.42, 0.5, 0.6)
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = Color(0.62, 0.72, 0.85)
	world.environment.ambient_light_energy = 0.55
	world.environment.tonemap_mode = Environment.TONE_MAPPER_AGX
	world.environment.tonemap_exposure = 1.25
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, 205 if args.view != "back" else 25, 0)
	if args.view in ["side", "right"]:
		sun.rotation_degrees.y = -60 if args.view == "side" else 60
	sun.light_energy = 1.7
	sun.light_color = Color(1.0, 0.95, 0.88)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 20
	add_child(sun)
	var ground := MeshInstance3D.new()
	ground.mesh = PlaneMesh.new()
	ground.mesh.size = Vector2(60, 60)
	ground.material_override = StandardMaterial3D.new()
	ground.material_override.albedo_color = Color(0.55, 0.24, 0.18)
	add_child(ground)
	var rows := {}
	for row: Dictionary in Rivals.all():
		rows["rival_%d" % row.id] = row
	var things := []
	for who: String in args.who.split(","):
		for at: String in args.at.split(","):
			for move: String in args.move.split(","):
				things.append([who, float(at), move])
	var way := Vector3.FORWARD if args.view in ["side", "right"] else Vector3.RIGHT
	for i in things.size():
		var one := Athlete.new()
		var look: Dictionary = rows.get(things[i][0], {"model": things[i][0]}).duplicate()
		look.merge(JSON.parse_string(args.look), true)
		one.set_look(look)
		add_child(one)
		one.position = way * (i - (things.size() - 1) / 2.0) * float(args.gap)
		var steps := 12 if StringName(things[i][2]) in Athlete.RUNS else 1
		one.pose(things[i][2], 0.0, float(args.speed))
		for s in steps:
			one.pose(things[i][2], things[i][1] * (s + 1) / steps, float(args.speed))
			one.settle()
		one.pose(things[i][2], things[i][1], float(args.speed))
		if args.hold != "":
			var thing := MeshInstance3D.new()
			var tube := CylinderMesh.new()
			thing.mesh = tube
			tube.top_radius = 0.0 if args.hold == "javelin" else 0.02
			tube.bottom_radius = 0.016
			tube.height = {"javelin": 2.6, "pole": 4.0}.get(args.hold, 0.2)
			if args.hold == "shot":
				thing.mesh = SphereMesh.new()
				thing.mesh.radius = 0.06
				thing.mesh.height = 0.12
			elif args.hold == "discus":
				tube.top_radius = 0.11
				tube.bottom_radius = 0.11
				tube.height = 0.04
			var paint := StandardMaterial3D.new()
			paint.albedo_color = Color(0.1, 0.3, 0.9)
			thing.material_override = paint
			add_child(thing)
			var grip := one.hand(&"r")
			thing.global_transform = grip
	var camera := Camera3D.new()
	add_child(camera)
	var mid := Vector3(0, float(args.height), 0)
	var from: Vector3 = {"front": Vector3(0, 0.1, -1), "back": Vector3(0, 0.1, 1), "side": Vector3(-1, 0.05, 0), "right": Vector3(1, 0.05, 0), "threequarter": Vector3(-0.65, 0.12, -1), "face": Vector3(-0.35, 0.05, -1)}[args.view]
	if args.view == "face":
		mid.y = 1.68
	camera.fov = 22
	var wide: float = maxf(2.2, things.size() * float(args.gap) * get_viewport().size.y / get_viewport().size.x + 0.3)
	if args.view == "face":
		wide = maxf(0.42, things.size() * float(args.gap) * get_viewport().size.y / get_viewport().size.x)
	camera.position = mid + from.normalized() * wide / 2.0 / tan(deg_to_rad(11)) / float(args.zoom)
	camera.look_at(mid)
	if args.shot != "":
		for i in 2:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(args.shot)
