extends RefCounted


func test_runners_go_right_and_far_lanes_are_higher() -> String:
	var view := FlatView.new()
	var a := view.point(Vector3(0, 0, 0))
	var ahead := view.point(Vector3(0, 0, -1))
	var inside := view.point(Vector3(TrackPlan.lane_x(1), 0, 0))
	var outside := view.point(Vector3(TrackPlan.lane_x(8), 0, 0))
	view.free()
	if ahead.x <= a.x or not is_equal_approx(ahead.y, a.y):
		return "running is not to the right"
	return "" if inside.y < outside.y else "lane 1 is not farther away than lane 8"


## One metre run in lane 1 is one metre on the picture, all the way round, with no jump anywhere.
func test_the_lap_unrolls_evenly() -> String:
	var last := INF
	for i in 1601:
		var to_finish := 400.0 - i * 0.25
		var at := FlatView.flat_on(TrackPlan.on_track(0.3, to_finish).origin, &"track")
		var off := absf(fposmod(at.x + to_finish + 200.0, 400.0) - 200.0)
		if off > 0.05:
			return "%.2f m to go is drawn %.2f m out" % [to_finish, off]
		if last != INF and absf(at.z - last) > 0.01:
			return "the lane wanders at %.2f m" % to_finish
		last = at.z
	return ""


func test_a_runner_faces_right_everywhere() -> String:
	var view := FlatView.new()
	view.course = &"track"
	var bad := ""
	for i in 80:
		var place := TrackPlan.on_track(3.0, i * 5.0 + 0.1)
		var nose := view.axes(place.origin).transposed() * place.basis * Vector3(0, 0, -1)
		if nose.x < 0.999:
			bad = "at %d m to go the runner faces %s" % [i * 5, nose]
	view.free()
	return bad
