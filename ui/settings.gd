extends Node
## Autoload "Settings". Every input action and every option, kept in user://settings.cfg. Owned by the screens and sound
## thread. Read with get_value("group/name"); changed says when one changes.

signal changed(key: String, value: Variant)

## What each action listens to until the player chooses otherwise, at most MOST_BUTTONS each. A trigger is TRIGGER plus its axis.
const TRIGGER := 100
const MOST_BUTTONS := 3
const KEYS := {
	"step_left": [KEY_LEFT, KEY_A], "step_right": [KEY_RIGHT, KEY_D], "action": [KEY_SPACE], "menu": [KEY_ESCAPE]}
## Two fingers run on the shoulder buttons, and the thumb is free for the action.
const PAD := {
	"step_left": [JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_DPAD_LEFT], "step_right": [JOY_BUTTON_RIGHT_SHOULDER, JOY_BUTTON_B],
	"action": [JOY_BUTTON_A, TRIGGER + JOY_AXIS_TRIGGER_LEFT, TRIGGER + JOY_AXIS_TRIGGER_RIGHT], "menu": [JOY_BUTTON_START]}
const ACTION_NAMES := {"step_left": "Left foot", "step_right": "Right foot", "action": "Jump, throw or dip", "menu": "Menu"}
## Always the menu, so that nobody can lock themselves out of it.
const FIXED := {"pad": JOY_BUTTON_START, "keys": KEY_ESCAPE}
const HOME := "GBR"
const FILE := "user://settings.cfg"
const DEFAULTS := {
	"multiplayer/player_name": "Player", "multiplayer/host_port": 24652,
	"multiplayer/country": HOME,          ## the nation's code, as in rivals.json
	"multiplayer/country_chosen": false,  ## the player picked it

	"gameplay/show_ghost": true,          ## your best run beside you in the races
	"gameplay/light_tapping": false,      ## fewer taps a second for the same speed. Read by the running code.
	"gameplay/rumble": 7,                 ## how hard the gamepad shakes, 0 to 10
	"gameplay/level": Levels.DEFAULT,     ## how hard the player's own task is
	"contest/rivals": 7, "contest/difficulty": Levels.DEFAULT,
	"controls/pad": PAD, "controls/keys": KEYS,
	"audio/everything": 8, "audio/effects": 8, "audio/crowd": 7, "audio/voices": 8, "audio/music": 6,   ## 0 to 10
	"video/fullscreen": true, "video/vsync": true}

var _values := DEFAULTS.duplicate(true)
var _file := FILE


func _ready() -> void:
	for action: String in KEYS:
		InputMap.add_action(action)
	load_from(FILE)
	_apply_controls()
	add_child(Pads.new())
	if _values["multiplayer/country"] not in Flags.codes():
		_values["multiplayer/country"] = HOME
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
	if key == "multiplayer/country":
		_values["multiplayer/country_chosen"] = true
	if key.begins_with("controls/"):
		_apply_controls()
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
	for device: String in ["pad", "keys"]:
		_values["controls/" + device] = _sound(_values["controls/" + device], DEFAULTS["controls/" + device])
	# Up to version 0.2.0 the computer's region gave the nation, and it was saved whether or not anyone had chosen it.
	if not file.has_section_key("multiplayer", "country_chosen"):
		var picked: bool = _values["multiplayer/country"] != "" and _values["multiplayer/country"] != nation_of(OS.get_locale())
		_values["multiplayer/country_chosen"] = picked
		if not picked:
			_values["multiplayer/country"] = HOME
	# Those versions had no levels, and played like the hard one.
	if not file.has_section_key("gameplay", "level"):
		_values["contest/difficulty"] = DEFAULTS["contest/difficulty"]
	for key: String in ["gameplay/level", "contest/difficulty"]:
		if _values[key] not in Levels.ALL:
			_values[key] = Levels.DEFAULT


## Buttons from a file: every action has some, and none belongs to two.
static func _sound(given: Dictionary, usual: Dictionary) -> Dictionary:
	var taken := {}
	var out := {}
	for action: String in usual:
		var list: Variant = given.get(action)
		if not list is Array or list.is_empty() or list.size() > MOST_BUTTONS:
			return usual.duplicate(true)
		for code: Variant in list:
			if not code is int or taken.has(code):
				return usual.duplicate(true)
			taken[code] = true
		out[action] = list.duplicate()
	return out if usual.menu[0] in out.menu else usual.duplicate(true)


## The buttons of an action, in the player's order: device is "pad" or "keys".
func buttons(device: String, action: String) -> Array:
	return _values["controls/" + device][action]


## Puts a button in this place of an action. One that is in use elsewhere changes places with the button that was here.
## Returns what to tell the player, or "".
func bind(device: String, action: String, place: int, code: int) -> String:
	if code == FIXED[device]:
		return "" if action == "menu" else "That button always opens the menu."
	var all: Dictionary = _values["controls/" + device].duplicate(true)
	var here: Array = all[action]
	var old: int = here[place] if place < here.size() else -1
	if old == FIXED[device]:
		return "That button always opens the menu."
	if old == code:
		return ""
	var told := ""
	for other: String in all:
		var at: int = all[other].find(code)
		if at < 0:
			continue
		if old >= 0:
			all[other][at] = old
		elif all[other].size() > 1:
			all[other].remove_at(at)
		else:
			return "%s needs that button. Give it another one first." % ACTION_NAMES[other]
		if other != action:
			told = "It was %s before. %s" % [ACTION_NAMES[other].to_lower(), "The two have changed places." if old >= 0 else "It is not any more."]
	if old >= 0:
		here[place] = code
	else:
		here.append(code)
	set_value("controls/" + device, all)
	return told


## Takes a button away from an action, which keeps at least one.
func unbind(device: String, action: String, place: int) -> String:
	var all: Dictionary = _values["controls/" + device].duplicate(true)
	if place >= all[action].size():
		return ""
	if all[action][place] == FIXED[device]:
		return "That button always opens the menu."
	if all[action].size() == 1:
		return "%s needs at least one button." % ACTION_NAMES[action]
	all[action].remove_at(place)
	set_value("controls/" + device, all)
	return ""


## Triggers are left to Pads, because they have no down and up of their own.
func _apply_controls() -> void:
	for action: String in KEYS:
		InputMap.action_erase_events(action)
		for key: int in buttons("keys", action):
			var event := InputEventKey.new()
			event.physical_keycode = key as Key
			InputMap.action_add_event(action, event)
		for index: int in buttons("pad", action):
			if index < TRIGGER:
				var button := InputEventJoypadButton.new()
				button.device = -1
				button.button_index = index as JoyButton
				InputMap.action_add_event(action, button)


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
