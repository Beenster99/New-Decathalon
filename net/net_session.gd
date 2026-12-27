extends Node
## Autoload "Net". Stage 0 stand-in: playing alone works, and going online says that it can't yet.
## The members here are the contract. The online thread replaces the insides in stage 1 with the session code from
## Venturer 0.9.2 (https://github.com/Beenster99/Venturer, commit 9f27331, net/net_session.gd).

signal state_changed(state: String)
signal roster_changed
signal join_failed(reason: String)
signal event_starting(event_id: String, options: Dictionary)   ## On every computer: load now.
signal event_clock_set(event_clock_s: float)                   ## Everyone is ready. Give this to SportEvent.start_at.
signal entrant_state_received(entrant_id: int, state: Dictionary, at_s: float)
signal result_received(event_id: String, results: Array)       ## The host's official list.

const MAX_PLAYERS := 8
const LEAD_IN_S := 4.0

var _state := "offline"       # offline, hosting, lobby, joining, loading, in_event, reconnecting
var _roster: Array = []


func get_state() -> String:
	return _state


## [{id, name, lane, is_local, is_host, connected, ready}]
func get_roster() -> Array:
	return _roster.duplicate(true)


func is_host() -> bool:
	return _state != "offline"


func local_entrant_id() -> int:
	return 1


## options: solo. With solo set, nothing touches the network.
func host_session(options := {}) -> Error:
	if _state != "offline":
		return ERR_ALREADY_IN_USE
	if not options.get("solo", false):
		return ERR_UNAVAILABLE
	_roster = [{"id": 1, "name": Settings.get_value("multiplayer/player_name"), "lane": 4, "is_local": true, "is_host": true,
		"connected": true, "ready": true}]
	roster_changed.emit()
	_set_state("lobby")
	return OK


func join_session(_code: String) -> Error:
	join_failed.emit("Playing online arrives in the next version.")
	return ERR_UNAVAILABLE


func leave_session() -> void:
	_roster = []
	_set_state("offline")


## Host only. Everyone gets event_starting, loads, and answers with report_loaded.
func start_event(event_id: String, options := {}) -> void:
	_set_state("loading")
	event_starting.emit(event_id, options)


func report_loaded() -> void:
	if _state == "loading":
		_set_state("in_event")
		event_clock_set.emit(-LEAD_IN_S)


## The local athlete, up to 20 times a second. Goes nowhere when playing alone.
func send_entrant_state(_state_now: Dictionary, _at_s: float) -> void:
	pass


## A finished local result. The host checks that it is possible, then sends the official list to everyone.
func send_result(event_id: String, results: Array) -> void:
	_set_state("lobby")
	result_received.emit(event_id, results)


func _set_state(to: String) -> void:
	if to != _state:
		_state = to
		state_changed.emit(to)
