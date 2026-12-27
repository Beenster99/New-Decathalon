extends Node2D
## The flat stadium, behind everything else. Others may use, through the group "stadium":
##   show_on_screen(title, rows)   words on the big screens in the stands
##   set_time(name)                 morning, day, golden, dusk or night. Each event sets its own when it starts
##   set_weather(grey, rain)        each 0 to 1; only for the eye and ear. Tells Audio.cue(&"rain", {level})
##   set_quality(level)             0 for old computers, 1 usual, 2 best
##   set_ground(event_id)           whose ground is shown. Follows Net.event_starting by itself
##   excite(level, seconds), clap(seconds), start_wave()
## The crowd also reacts by itself to the moments that every event sends to Audio.cue().

## How loud each moment is for the crowd: level 0 to 1, and seconds.
const REACTIONS := {&"gun": [0.55, 4.0], &"finish": [1.0, 7.0], &"landing": [0.6, 4.0], &"clearance": [0.85, 5.0], &"lead_change": [0.8, 5.0],
	&"release": [0.4, 3.0], &"take_off": [0.35, 2.0], &"foul": [0.0, 0.0]}
const RACES := ["100m", "400m", "110m_hurdles", "1500m"]
const THROWS := ["shot_put", "discus", "javelin"]

var event_id := "100m"
var time := &"morning"
var grey := 0.0
var rain := 0.0
var backdrop := Backdrop.new()
var ground := Ground.new()
var weather := Weather.new()


func _ready() -> void:
	add_to_group("stadium")
	z_as_relative = false
	z_index = -4000
	process_priority = 90
	add_child(Solids.new())
	add_child(backdrop)
	add_child(ground)
	add_child(weather)
	show_on_screen(str(ProjectSettings.get_setting("application/config/name")), ["Welcome"])
	_light()
	Audio.cued.connect(_on_cue)
	Net.event_starting.connect(_on_event_starting)


func show_on_screen(title: String, rows: Array = []) -> void:
	backdrop.words = [title] + rows


func set_time(wanted: StringName) -> void:
	time = wanted
	_light()


func set_weather(how_grey: float, how_wet: float) -> void:
	grey = how_grey
	rain = how_wet
	weather.level = rain
	_light()
	Audio.cue(&"rain", {"level": rain})


func set_quality(level: int) -> void:
	ground.fine = level > 0
	backdrop.fine = level > 0


func set_ground(id: String) -> void:
	event_id = id
	ground.event_id = id


func excite(level: float, seconds: float) -> void:
	backdrop.excite(level, seconds)


func clap(seconds: float) -> void:
	backdrop.clap(seconds)


func start_wave() -> void:
	backdrop.start_wave()


func _light() -> void:
	var now := Daylight.at(time, grey)
	backdrop.set_light(now)
	ground.set_light(now, rain)


func _on_event_starting(id: String, options: Dictionary) -> void:
	set_ground(id)
	if Net.contest != null:
		backdrop.show_nations(Net.contest.entrants().map(func(entrant: Dictionary) -> String: return str(entrant.get("country", ""))))
	set_time(Daylight.EVENT_TIMES.get(id, &"day"))
	var sky := Weather.pick(int(options.get("seed", 0)), id)
	set_weather(sky[0], sky[1])


func _on_cue(cue: StringName, _data: Dictionary) -> void:
	if cue == &"attempt_start":
		clap(9.0)
	if REACTIONS.has(cue):
		excite(REACTIONS[cue][0], REACTIONS[cue][1])


## How far away from us the wall below the stands is, for this event and view. In a throw it moves away as the view widens,
## so that the whole landing area always has grass behind it.
static func wall_far(id: String, view: FlatView) -> float:
	if RACES.has(id) or view.course == &"track" or view.look.z < 3.0:
		return TrackPlan.LANES * TrackPlan.LANE_WIDTH / 2.0 + 1.6
	if THROWS.has(id):
		return view.look.z + maxf(6.4 * FlatView.SCREEN.x / 17.5 / view.scale(), 5.6)
	match id:
		"long_jump": return -TrackPlan.LONG_JUMP.origin.x + 4.0
		"high_jump": return -TrackPlan.HIGH_JUMP.origin.x + 5.4
		"pole_vault": return -TrackPlan.POLE_VAULT.origin.x + 5.0
	return view.look.z + 5.0


func _process(delta: float) -> void:
	var view := FlatView.now
	visible = view != null
	if visible:
		var far := wall_far(event_id, view)
		ground.show_view(view, far)
		backdrop.show_view(view, far, delta)
