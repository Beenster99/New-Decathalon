extends Node
## For looking at athletes while making them; the game never opens it. For example:
## xvfb-run -a godot --windowed --resolution 1400x900 --audio-driver Dummy res://athletes/preview.tscn -- --shot=/tmp/a.png --who=101,102
##   --move=run --at=0,1.2,2.4 --speed=10 --yaw=0 --gap=1.2 --width=8 --high=1
## yaw turns the figure: 0 runs to the right, -90 faces us. --batch=<file> makes many pictures: each line holds one picture's arguments.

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
	var args := {"who": "0", "move": "stand", "at": "0", "speed": "0", "yaw": "0", "gap": "1.1", "shot": "", "look": "{}", "width": "8", "high": "0.9", "rows": "1", "ground": "1"}
	for arg in given:
		args[arg.get_slice("=", 0).trim_prefix("--")] = arg.substr(arg.find("=") + 1)
	RenderingServer.set_default_clear_color(FlatStyle.TRACK if args.ground == "1" else Color("9fb7c4"))
	var view := FlatView.new()
	add_child(view)
	var rows := {}
	for row: Dictionary in Rivals.all():
		rows[str(row.id)] = row
	var things := []
	for who: String in (",".join(rows.keys()) if args.who == "all" else args.who).split(","):
		for move: String in args.move.split(","):
			for at: String in args.at.split(","):
				for yaw: String in args.yaw.split(","):
					things.append([who, float(at), move, float(yaw)])
	var lines := int(args.rows)
	var across := ceili(float(things.size()) / lines)
	for i in things.size():
		var one := Athlete.new()
		var look: Dictionary = rows.get(things[i][0], {"figure": "f" if things[i][0] == "f" else "m"}).duplicate()
		look.merge(JSON.parse_string(args.look), true)
		one.set_look(look)
		add_child(one)
		var line := i / across
		one.position = Vector3(0, 0, -(i % across - (across - 1) / 2.0) * float(args.gap)) + Vector3(-(lines - 1 - line) * 5.6, 0, 0)
		one.rotation_degrees.y = things[i][3]
		var steps := 12 if StringName(things[i][2]) in Athlete.RUNS else 1
		one.pose(things[i][2], 0.0, float(args.speed))
		for s in steps:
			one.pose(things[i][2], things[i][1] * (s + 1) / steps, float(args.speed))
			one.settle()
		one.pose(things[i][2], things[i][1], float(args.speed))
	view.aim({"look_at": Vector3(-(lines - 1) * 2.8, float(args.high), 0), "width": float(args.width) * 1920.0 / get_viewport().get_visible_rect().size.x, "anchor": Vector2(0.5, 0.5)}, 1.0, get_viewport().get_visible_rect().size)
	if args.shot != "":
		for i in 5:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(args.shot)
