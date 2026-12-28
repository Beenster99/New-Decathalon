class_name Jumper
extends RefCounted
## One athlete's place in a jumping event. The local player, a player on another computer and a rival all use it.

enum Phase { REST, CHOOSE, READY, RUN, PLANT, AIR, DOWN, OVER }

var id := 0
var called := ""
var country := ""
var kind := "local"
var rival := {}
var pivot := Node3D.new()        ## what the event moves; the figure below it keeps its own scale
var figure: Athlete
var stand := 0.95                ## the hips above the ground when standing
var seat := Vector3.ZERO         ## where this athlete waits
var seated := true              ## in the picture while waiting
var drive := RunDrive.new()
var phase := Phase.REST
var phase_at := 0.0              ## event clock when the phase began
var attempt := 0
var marks: Array = []            ## [{mark, status, attempt}]
var plant_at := 0.0
var toe_d := 0.0                 ## metres run when the foot went down
var plant_speed := 0.0
var hold := 0.0                  ## how long the action key was held, in flight time
var second := -1.0               ## when the action key was pressed again, in flight time
var flight := {}                 ## everything that decides the path, and all that other computers need to draw it
var turn_d := -1.0               ## high jump: metres run when the curve began
var height := 0.0                ## high jump and pole vault: the bar this athlete is jumping at
var easily := 0.0                ## metres to spare at the last height cleared
var ran_through := false
var judged := false
var told := {}                   ## the last result, for the screen: {title, hint}
var auto := {}


func enter(next: Phase, at_s: float) -> void:
	phase = next
	phase_at = at_s


func reset_run(top_speed: float, kindness := 1.0) -> void:
	drive = RunDrive.new()
	drive.kindness = kindness
	drive.top_speed = top_speed
	flight = {}
	hold = 0.0
	second = -1.0
	turn_d = -1.0
	ran_through = false
	judged = false
	auto = {}


func best() -> float:
	var out := 0.0
	for mark: Dictionary in marks:
		if mark.status == SportEvent.OK:
			out = maxf(out, mark.mark)
	return out
