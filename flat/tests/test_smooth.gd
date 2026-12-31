extends RefCounted


## Screens don't draw in step with the physics, so pictures must follow the places between two steps.
func test_pictures_follow_the_places_between_steps() -> String:
	if not ProjectSettings.get_setting("physics/common/physics_interpolation"):
		return "physics interpolation is off"
	var code := FileAccess.get_file_as_string("res://flat/flat.gd")
	return "" if "get_global_transform_interpolated" in code else "Flat no longer follows the smoothed place"
