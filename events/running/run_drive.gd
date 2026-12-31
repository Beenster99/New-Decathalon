class_name RunDrive
extends RefCounted
## How tapping becomes running. Two buttons in turn, LB and RB on a pad, make steps; quick and even steps make speed. Shared by every event with
## a run-up. Tapping faster than BEST_RATE gains nothing, so rhythm matters as much as fast fingers.

const BEST_RATE := 8.5          ## steps a second that give full drive in a short run-up; races ask for a little less
const TOP_SPEED := 11.7         ## metres a second at full drive
const BUILD_S := 1.25           ## how slowly speed follows drive
const COAST_S := 2.2
const FORGET_S := 0.3           ## no step for this long and the drive fades; longer where fewer steps are asked for
const STUMBLE := 0.75           ## the drive left after the same foot twice
const TOGETHER_S := 0.035       ## both buttons at once are one step, not two
const LIGHT_TAPPING := 0.65     ## the option for easier hands: full drive for this share of the taps

var speed := 0.0
var distance := 0.0
var drive := 0.0                ## 0 to 1
var evenness := 1.0             ## 0 to 1
var top_speed := TOP_SPEED
var kindness := 1.0             ## below 1, slower tapping loses less than its share of speed
var best_rate := BEST_RATE      ## longer races ask for fewer steps
var level := "hard"            ## see Levels: how many taps full speed takes, and what an uneven one costs
var _asked := BEST_RATE
var _last_foot := &""
var _last_at := -INF
var _gap := 0.0


func _init() -> void:
	set_best_rate(BEST_RATE)


## Fewer taps and a kinder rhythm for a player at an easier level. In any order with set_best_rate().
func set_level(to: String) -> void:
	level = Levels.known(to)
	set_best_rate(_asked)


## The rate that gives full drive at the hardest level. best_rate is then what this player needs.
func set_best_rate(steps_a_second: float) -> void:
	_asked = steps_a_second
	var tree := Engine.get_main_loop() as SceneTree
	var settings := tree.root.get_node_or_null(^"Settings") if tree != null else null
	var light: bool = settings != null and settings.get_value("gameplay/light_tapping") == true
	var share := Levels.taps(level)
	best_rate = steps_a_second * (minf(share, maxf(share * LIGHT_TAPPING, Levels.taps("beginner"))) if light else share)


func step(foot: StringName, at_s: float) -> void:
	if foot == _last_foot and Levels.roughness(level) > 0.0:   # to a beginner either button will do
		drive *= STUMBLE
		_last_at = at_s
		return
	var gap := at_s - _last_at
	if gap < TOGETHER_S:
		_last_foot = foot
		return
	_last_foot = foot
	_last_at = at_s
	if gap > 1.0:
		drive = maxf(drive, 0.35)   # the first push
		_gap = 0.0
		return
	if _gap > 0.0:
		var unevenness := clampf((absf(gap - _gap) / _gap - Levels.wobble(level)) / maxf(1.0 - Levels.wobble(level), 0.01), 0.0, 1.0) * Levels.roughness(level)
		evenness = lerpf(evenness, 1.0 - unevenness, 0.25)
	_gap = gap if _gap == 0.0 else lerpf(_gap, gap, 0.35)
	var wanted := pow(clampf(1.0 / maxf(_gap, 0.001) / best_rate, 0.0, 1.0), kindness) * (0.8 + 0.2 * evenness)
	# Fewer steps must not mean a slower start.
	drive = lerpf(drive, wanted, 1.0 - pow(0.55, 1.0 / Levels.taps(level)))


func advance(delta: float, now_s: float) -> void:
	if now_s - _last_at > FORGET_S * BEST_RATE / best_rate:
		drive = move_toward(drive, 0.0, delta * 1.5)
	var target := top_speed * drive
	speed += (target - speed) * (1.0 - exp(-delta / (BUILD_S if target > speed else COAST_S)))
	distance += speed * delta
