class_name RivalPace
extends RefCounted
## How a computer rival gets to the line in exactly the time it is good for. The whole race is worked out beforehand from
## the contest's seed, so every computer shows the same race and nothing about a rival needs sending.

const SAMPLES := 240
const COAST_S := 2.2            ## easing off after the line
const PULL_UP_FROM := 3.2       ## and below this speed coming to a stop
const PULL_UP := 2.4

var mark := 0.0
var length := 0.0
var reaction := 0.15
var _covered := PackedFloat32Array()


## usual_s is the time that the pack sets out for: slower runners go off with it and pay for that later, and quicker ones
## bide their time in it.
## clock_rate is the race's, so that rivals get going on screen as quickly as players do.
func _init(event_id: String, length_m: float, mark_s: float, seed_value: int, usual_s := 0.0, clock_rate := 1.0) -> void:
	mark = mark_s
	length = length_m
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	reaction = rng.randf_range(0.13, 0.21)
	var build := rng.randf_range(1.3, 1.9) * clock_rate       # slow starters come through late
	var habit := rng.randf_range(-1.0, 1.0)        # goes off hard, or holds back
	var kick := rng.randf_range(0.0, 0.07)
	var kick_from := rng.randf_range(0.76, 0.9)
	var wave := rng.randf_range(0.0, TAU)
	_covered.resize(SAMPLES + 1)
	_covered[0] = 0.0
	for i in SAMPLES:
		var u := (i + 0.5) / SAMPLES
		var t := u * mark
		var pace := 1.0 - exp(-maxf(t - reaction, 0.0) / build)
		match event_id:
			"400m":
				pace *= 1.0 + (0.05 + 0.08 * habit) * (0.45 - u)
			"1500m":
				var late := (mark - usual_s) / usual_s if usual_s > 0.0 else 0.0
				pace *= 1.0 + 2.0 * late * (0.5 - u) + 0.015 * sin(u * 19.0 + wave) + 0.08 * exp(-u * 12.0)
				pace *= 1.0 + kick * smoothstep(kick_from, kick_from + 0.06, u) * (1.0 - 1.5 * clampf(late, 0.0, 0.5))
			_:
				pace *= 1.0 - (0.03 + 0.06 * habit) * maxf(0.0, u - 0.55)
		_covered[i + 1] = _covered[i] + pace
	for i in SAMPLES + 1:
		_covered[i] = _covered[i] / _covered[SAMPLES] * length if i < SAMPLES else length


## Metres covered at this time on the race clock. After the line they ease off.
func distance_at(t: float) -> float:
	if t <= 0.0:
		return 0.0
	if t >= mark:
		return length + coasted(speed_at(mark - 0.001), t - mark).x
	var at := t / mark * SAMPLES
	var i := int(at)
	return lerpf(_covered[i], _covered[i + 1], at - i)


func speed_at(t: float) -> float:
	if t <= 0.0:
		return 0.0
	if t >= mark:
		return coasted(speed_at(mark - 0.001), t - mark).y
	# Between the middles of two samples, so that the speed has no steps in it.
	var at := t / mark * SAMPLES - 0.5
	var i := clampi(int(floorf(at)), 0, SAMPLES - 2)
	var a := _covered[i + 1] - _covered[i]
	var b := _covered[i + 2] - _covered[i + 1]
	return lerpf(a, b, clampf(at - i, 0.0, 1.0)) * SAMPLES / mark


## Metres covered and speed, this long after crossing the line at this speed.
static func coasted(speed: float, t: float) -> Vector2:
	var easing := COAST_S * log(maxf(speed / PULL_UP_FROM, 1.0))
	if t < easing:
		var now := speed * exp(-t / COAST_S)
		return Vector2((speed - now) * COAST_S, now)
	var from := minf(speed, PULL_UP_FROM)
	var braking := minf(t - easing, from / PULL_UP)
	return Vector2((speed - from) * COAST_S + from * braking - PULL_UP * braking * braking / 2.0, from - PULL_UP * braking)
