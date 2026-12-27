extends RefCounted


func test_lap_is_400_metres() -> String:
	return "" if absf(TrackPlan.lap_length(1) - 400.0) < 0.001 else "lane 1 is %.4f m" % TrackPlan.lap_length(1)


func test_every_lane_finishes_on_the_line() -> String:
	for lane in range(1, TrackPlan.LANES + 1):
		var at := TrackPlan.on_lane(lane, 0.0).origin
		if at.distance_to(Vector3(TrackPlan.lane_x(lane), 0, TrackPlan.FINISH_Z)) > 0.01:
			return "lane %d ends at %s" % [lane, at]
		var on_straight := TrackPlan.on_lane(lane, 60.0).origin
		if on_straight.distance_to(Vector3(TrackPlan.lane_x(lane), 0, -40)) > 0.01:
			return "lane %d is off the straight at 40 m" % lane
	return ""


func test_running_is_smooth_and_faces_forwards() -> String:
	for lane: int in [1, 8]:
		var before := TrackPlan.on_lane(lane, 400.0)
		for i in range(1, 801):
			var now := TrackPlan.on_lane(lane, 400.0 - i * 0.5)
			var step := now.origin - before.origin
			if step.length() < 0.49 or step.length() > 0.52:
				return "a step of %.3f m in lane %d" % [step.length(), lane]
			if step.normalized().dot(-now.basis.z) < 0.999:
				return "facing the wrong way with %.1f m to go" % (400.0 - i * 0.5)
			before = now
	return ""


func test_400_start_is_staggered() -> String:
	var before := TrackPlan.on_lane(1, 400.0).origin
	if absf(before.z - TrackPlan.FINISH_Z) > 0.01:
		return "lane 1 does not start at the finish line"
	for lane in range(2, TrackPlan.LANES + 1):
		var at := TrackPlan.on_lane(lane, 400.0).origin
		if at.z >= before.z - 2.0:
			return "lane %d does not start ahead of the lane inside it" % lane
		before = at
	return ""


func test_mass_start() -> String:
	var seen: Array[Vector3] = []
	for count: int in [8, 28]:
		seen.clear()
		for i in count:
			var at := TrackPlan.mass_start(i, count).origin
			var out := TrackPlan.from_middle(at)
			if out < TrackPlan.BEND_RADIUS + 0.3 or out > TrackPlan.OUTER_RADIUS - 0.2:
				return "athlete %d stands off the track" % i
			for other in seen:
				if other.distance_to(at) < 0.55:
					return "two of %d athletes stand %.2f m apart" % [count, other.distance_to(at)]
			seen.append(at)
	if TrackPlan.mass_start_shift(0.3) > 0.01 or TrackPlan.mass_start_shift(9.0) < 1.5:
		return "the start line does not curve: %.2f m" % TrackPlan.mass_start_shift(9.0)
	return ""


func test_marks_and_sectors() -> String:
	for event: StringName in TrackPlan.SECTOR_DEGREES:
		var frame := Transform3D(Basis.IDENTITY, TrackPlan.throw_centre(event))
		var reach: float = {&"shot": 23.0, &"discus": 75.0, &"javelin": 95.0}[event]
		var radius: float = TrackPlan.throw_radius(event)
		if absf(TrackPlan.throw_mark(event, frame * Vector3(0, 0, -reach - radius)) - reach) > 0.001:
			return "%s measures wrong" % event
		var half: float = deg_to_rad(TrackPlan.SECTOR_DEGREES[event] / 2.0)
		for side: float in [-1.0, 1.0]:
			var edge := Vector3(sin(half * 0.99) * side, 0, -cos(half * 0.99)) * (reach + radius)
			if not TrackPlan.in_sector(event, frame * edge):
				return "%s: inside the line counts as out" % event
			if TrackPlan.in_sector(event, frame * (edge * Vector3(1.05, 1, 1))):
				return "%s: outside the line counts as in" % event
			if TrackPlan.from_middle(frame * edge) > TrackPlan.BEND_RADIUS:
				return "%s: a good throw of %.0f m lands on the track" % [event, reach]
	return "" if absf(TrackPlan.jump_mark(Vector3(-10, 0, -91.5)) - 7.5) < 0.001 else "the long jump measures wrong"


func test_everything_fits_inside_the_track() -> String:
	var throws := {&"shot": [Vector3(0, 0, 3)], &"discus": [Vector3(-5, 0, 5), Vector3(5, 0, 5), Vector3(-5, 0, -7)],
		&"javelin": [Vector3(-2, 0, TrackPlan.JAVELIN_RUNWAY_M - 8.0), Vector3(2, 0, TrackPlan.JAVELIN_RUNWAY_M - 8.0)]}
	var points: Array[Vector3] = []
	for event: StringName in throws:
		for corner: Vector3 in throws[event]:
			points.append(TrackPlan.throw_centre(event) + corner)
	# Athletes wait up to 5 m to the left of each runway.
	points.append_array([TrackPlan.LONG_JUMP * Vector3(-5, 0, 45), TrackPlan.LONG_JUMP * Vector3(1.5, 0, -11)])
	points.append_array([TrackPlan.POLE_VAULT * Vector3(-5, 0, 46), TrackPlan.POLE_VAULT * Vector3(-3, 0, -6.6)])
	points.append_array([TrackPlan.HIGH_JUMP * Vector3(-8, 0, 20), TrackPlan.HIGH_JUMP * Vector3(3, 0, -4.2)])
	for point in points:
		if TrackPlan.from_middle(point) > TrackPlan.BEND_RADIUS - 0.1:
			return "%s is off the infield" % point
	return ""


func test_mats_are_out_of_reach_of_throws() -> String:
	for corner: Vector3 in [TrackPlan.POLE_VAULT * Vector3(3, 0, 0), TrackPlan.POLE_VAULT * Vector3(3, 0, -6.6),
			TrackPlan.HIGH_JUMP * Vector3(0, 0, 0)]:
		for event: StringName in [&"discus", &"javelin"]:
			if TrackPlan.in_sector(event, corner) and TrackPlan.throw_mark(event, corner) < (75.0 if event == &"discus" else 95.0):
				return "a %s can land on a mat at %s" % [event, corner]
	return ""


func test_hurdles_leave_the_right_run_in() -> String:
	var run_in := TrackPlan.hurdle_z(TrackPlan.HURDLES) - TrackPlan.FINISH_Z
	return "" if absf(run_in - 14.02) < 0.001 else "%.2f m after the last hurdle" % run_in
