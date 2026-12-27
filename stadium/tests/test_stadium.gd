extends RefCounted


func _open() -> Stadium:
	var stadium: Stadium = load("res://stadium/stadium.tscn").instantiate()
	(Engine.get_main_loop() as SceneTree).root.add_child(stadium)
	return stadium


func test_it_builds_quickly_and_is_full() -> String:
	var before := Time.get_ticks_msec()
	var stadium := _open()
	var took := Time.get_ticks_msec() - before
	var people := 0
	for node in stadium.crowd.get_children():
		if node is MultiMeshInstance3D and node.visibility_range_end == Crowd.NEAR_M:
			people += node.multimesh.instance_count
	var seats := stadium.bowl.seats.size()
	stadium.free()
	if people < 12000 or people > seats:
		return "%d people on %d seats" % [people, seats]
	return "" if took < 5000 else "building took %d ms" % took


func test_the_ground_and_mats_are_solid() -> String:
	var stadium := _open()
	var tree := Engine.get_main_loop() as SceneTree
	for i in 3:
		await tree.physics_frame
	var space := stadium.get_world_3d().direct_space_state
	var problem := ""
	var heights := {
		"the straight": [Vector3(0, 3, -50), 0.0],
		"the sand": [TrackPlan.LONG_JUMP * Vector3(0, 3, -7), 0.0],
		"the high jump mat": [TrackPlan.HIGH_JUMP * Vector3(0, 3, -2), TrackPlan.HIGH_JUMP_MAT_TOP],
		"the vault mat": [TrackPlan.POLE_VAULT * Vector3(0, 3, -3), TrackPlan.VAULT_MAT_TOP],
		"the shot circle": [TrackPlan.SHOT_CIRCLE + Vector3(0, 3, 0), 0.0]}
	for place: String in heights:
		var from: Vector3 = heights[place][0]
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 5.0, 1))
		if hit.is_empty() or absf(hit.position.y - heights[place][1]) > 0.02:
			problem = "%s is not where it should be: %s" % [place, hit.get("position")]
	# Nothing solid stands in the lanes, all the way round, nor in front of the throws.
	var shape := SphereShape3D.new()
	shape.radius = 0.35
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	for lane: int in [1, 4, 8]:
		for i in 200:
			query.transform = Transform3D(Basis.IDENTITY, TrackPlan.on_lane(lane, i * 2.0).origin + Vector3(0, 1, 0))
			if not space.intersect_shape(query, 1).is_empty():
				problem = "something stands in lane %d with %d m to go" % [lane, i * 2]
	for event: StringName in TrackPlan.SECTOR_DEGREES:
		var half: float = deg_to_rad(TrackPlan.SECTOR_DEGREES[event] / 2.0)
		var reach: float = {&"shot": 30.0, &"discus": 75.0, &"javelin": 95.0}[event]
		for i in 200:
			var angle := lerpf(-half, half, (i % 11) / 10.0)
			var out := lerpf(TrackPlan.throw_radius(event) + 0.8, reach, i / 199.0)
			query.transform = Transform3D(Basis.IDENTITY, TrackPlan.throw_centre(event) + Vector3(sin(angle), 0, -cos(angle)) * out + Vector3(0, 0.9, 0))
			if not space.intersect_shape(query, 1).is_empty():
				problem = "something stands %.0f m in front of the %s" % [out, event]
	stadium.free()
	return problem


func test_lines_lie_on_the_track() -> String:
	var lines := Stadium.track_lines()
	if lines.size() > 24:
		return "more lines than the ground can draw"
	for line in lines:
		for at: Vector3 in [Vector3(line.x, 0, line.y), Vector3(line.z, 0, line.w)]:
			if absf(at.x) > 5.0 and (TrackPlan.from_middle(at) < TrackPlan.BEND_RADIUS - 0.1 or TrackPlan.from_middle(at) > TrackPlan.OUTER_RADIUS + 0.1):
				return "a line ends off the track at %s" % at
	return ""


func test_the_crowd_reacts() -> String:
	var stadium := _open()
	stadium._on_cue(&"finish", {})
	for i in 60:
		stadium.crowd._process(1.0 / 60.0)
	var up: float = stadium.crowd._material.get_shader_parameter("excitement")
	for i in 60 * 14:
		stadium.crowd._process(1.0 / 60.0)
	var after: float = stadium.crowd._material.get_shader_parameter("excitement")
	stadium.free()
	return "" if up > 0.9 and after < 0.3 else "excitement went to %.2f and back to %.2f" % [up, after]


func test_time_and_weather() -> String:
	var stadium := _open()
	var problem := ""
	for event_id: String in Daylight.EVENT_TIMES:
		stadium._on_event_starting(event_id, {"seed": 4})
		if stadium.daylight.time != Daylight.EVENT_TIMES[event_id]:
			problem = "%s is held at %s" % [event_id, stadium.daylight.time]
		var light := 0.0
		for node in stadium.daylight.get_children():
			if node is DirectionalLight3D and node.visible:
				light += node.light_energy
		if light + (stadium.get_node("Sun") as DirectionalLight3D).light_energy < 1.0:
			problem = "%s is held in the dark" % event_id
	for level in 3:
		stadium.set_quality(level)
	stadium.free()
	for event_id: String in Scoring.ORDER:
		if not Daylight.EVENT_TIMES.has(event_id):
			return "%s has no time of day" % event_id
	var wet := 0
	for i in 1000:
		if Weather.pick(i, "discus") != Weather.pick(i, "discus"):
			return "friends would see different weather"
		wet += 1 if Weather.pick(i, "discus")[1] > 0.0 else 0
	return problem if problem != "" else ("" if wet > 120 and wet < 280 else "it rains %d times in 1000" % wet)
