extends Node
## Autoload "Settings". Every input action and every option, kept in user://settings.cfg. Owned by the screens and sound
## thread. Read with get_value("group/name"); changed says when one changes.

signal changed(key: String, value: Variant)

const KEYS := {
	"step_left": [KEY_LEFT, KEY_A], "step_right": [KEY_RIGHT, KEY_D], "action": [KEY_SPACE],
	"start": [KEY_ENTER, KEY_KP_ENTER], "menu": [KEY_ESCAPE]}
## Two fingers run on the shoulder buttons, and the thumb is free for the action. The triggers are an action too: see Pads.
const PAD := {
	"step_left": [JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_DPAD_LEFT], "step_right": [JOY_BUTTON_RIGHT_SHOULDER, JOY_BUTTON_B], "action": [JOY_BUTTON_A],
	"start": [JOY_BUTTON_A], "menu": [JOY_BUTTON_START]}
const FILE := "user://settings.cfg"
const DEFAULTS := {
	"multiplayer/player_name": "Player", "multiplayer/host_port": 24652,
	"multiplayer/country": "",            ## the nation's code, as in rivals.json. Chosen from the computer's region at first

	"gameplay/show_ghost": true,          ## your best run beside you in the races
	"gameplay/light_tapping": false,      ## fewer taps a second for the same speed. Read by the running code.
	"gameplay/rumble": 7,                 ## how hard the gamepad shakes, 0 to 10
	"contest/rivals": 7, "contest/difficulty": "normal",
	"audio/everything": 8, "audio/effects": 8, "audio/crowd": 7, "audio/voices": 8, "audio/music": 6,   ## 0 to 10
	"video/fullscreen": true, "video/vsync": true}

var _values := DEFAULTS.duplicate()
var _file := FILE


func _ready() -> void:
	for action: String in KEYS:
		InputMap.add_action(action)
		for key: Key in KEYS[action]:
			var event := InputEventKey.new()
			event.physical_keycode = key
			InputMap.action_add_event(action, event)
		for index: JoyButton in PAD[action]:
			var button := InputEventJoypadButton.new()
			button.device = -1
			button.button_index = index
			InputMap.action_add_event(action, button)
	add_child(Pads.new())
	load_from(FILE)
	if _values["multiplayer/country"] not in Flags.codes():
		_values["multiplayer/country"] = nation_of(OS.get_locale())
	# Checks and pictures choose their own window, and must not change what a player has saved.
	if DisplayServer.get_name() == "headless" or not OS.get_cmdline_user_args().is_empty():
		_file = ""
	else:
		Records.open(Records.FILE)
		_apply_video()


func get_value(key: String) -> Variant:
	return _values.get(key)


func set_value(key: String, value: Variant) -> void:
	if _values.get(key) == value:
		return
	_values[key] = value
	if key.begins_with("video/") and _file != "":
		_apply_video()
	changed.emit(key, value)
	if _file != "":
		save_to(_file)


func save_to(path: String) -> Error:
	var file := ConfigFile.new()
	for key: String in _values:
		file.set_value(key.get_slice("/", 0), key.get_slice("/", 1), _values[key])
	return file.save(path)


## Takes only options that exist and have the right type, so that a damaged or edited file does no harm.
func load_from(path: String) -> void:
	var file := ConfigFile.new()
	if file.load(path) != OK:
		return
	for key: String in DEFAULTS:
		var value: Variant = file.get_value(key.get_slice("/", 0), key.get_slice("/", 1), DEFAULTS[key])
		if typeof(value) == typeof(DEFAULTS[key]):
			_values[key] = value


## The nation for a computer's region, such as SWE for sv_SE, or GBR.
static func nation_of(locale: String) -> String:
	const REGIONS := {"AR": "ARG", "AU": "AUS", "AT": "AUT", "BE": "BEL", "BR": "BRA", "CA": "CAN", "CH": "SUI", "CN": "CHN", "CZ": "CZE", "DE": "GER", "DK": "DEN",
		"ES": "ESP", "FI": "FIN", "FR": "FRA", "GB": "GBR", "GR": "GRE", "HU": "HUN", "IE": "IRL", "IN": "IND", "IT": "ITA", "JM": "JAM", "JP": "JPN", "KE": "KEN",
		"KR": "KOR", "MA": "MAR", "MX": "MEX", "NG": "NGA", "NL": "NED", "NO": "NOR", "NZ": "NZL", "PL": "POL", "PT": "POR", "SE": "SWE", "UA": "UKR", "US": "USA", "ZA": "RSA"}
	for part in locale.split("_"):
		if REGIONS.get(part, "") in Flags.codes():
			return REGIONS[part]
	return "GBR"


func _apply_video() -> void:
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if get_value("video/fullscreen") else DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if get_value("video/vsync") else DisplayServer.VSYNC_DISABLED)
