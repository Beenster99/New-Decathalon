extends Node
## Autoload "Net". Hosting, joining, the list of players, the shared start and everything that travels between players.
##
## The connection code comes from Venturer 0.9.2 (https://github.com/Beenster99/Venturer, commit 9f27331).
## Each computer runs its own player's athlete. The host agrees one start moment with everybody, passes states and marks on,
## checks that marks are possible, and keeps the official list. Playing alone is hosting with nobody else there.
##
## An event needs only an EventLink (net/event_link.gd), which uses the lower half of the public functions here. Screens use
## the upper half.

# The person's session
signal state_changed(state: String)
signal roster_changed
signal options_changed                               ## See set_options.
signal contest_changed                               ## A contest began or ended, or a returning player got it back.
signal join_failed(reason: String)                   ## Also when a game ends for a friend: the reason is for showing.
signal connection_progress(text: String)             ## While joining or getting back in.
signal host_link_changed(status: String, text: String)  ## See get_host_link().
signal connection_check_changed(report: Dictionary)  ## See check_connection().
signal notice(text: String)                          ## Somebody came, went or was refused.
signal join_requested(id: int, player_name: String)  ## The host has asked to approve newcomers. Reply with answer_join.
signal join_request_ended(id: int)                   ## Answered, given up or timed out.

# An event
signal event_starting(event_id: String, options: Dictionary)   ## On every computer: load now. options.players is who takes part.
signal event_clock_set(event_clock_s: float)                   ## Everyone is ready. Give this to SportEvent.start_at.
signal event_cancelled                                         ## The host stopped the event. There is no result.
signal entrant_state_received(entrant_id: int, state: Dictionary, at_s: float)
signal attempt_received(entrant_id: int, attempt: Dictionary)  ## One try in a field event, checked by the host.
signal mark_received(entrant_id: int, mark: float, status: String)  ## Somebody's final mark, checked by the host.
signal moment_received(entrant_id: int, moment_name: StringName, data: Dictionary)
signal result_received(event_id: String, results: Array)       ## The host's official list, for everyone in the session, those
                                                               ## who only waited included. Net.contest already has it.

const PROTOCOL := 1
const DEFAULT_PORT := 24652
const MAX_PLAYERS := 8
const LANE_ORDER := [4, 5, 3, 6, 2, 7, 1, 8]   ## As in Heats: the middle lanes fill first.
const LEAD_IN_S := 4.0
const ONLINE_LEAD_S := 0.3        ## more warning when the news of the start has to travel
const STATE_INTERVAL := 0.05

const GOODBYE_MS := 3000
const REJOIN_LIMIT_S := 1200.0    ## long enough for the host to start the computer again
const STILL_THERE_MS := 3500
const QUICK_TRIES := 2           ## calls to the same address before looking for the host anew
const HOST_GONE_S := 25.0         ## after this it is more than a hiccup, and the friends are told so
const LOAD_LIMIT_S := 60.0
const AUTH_LIMIT_S := 10.0
const SILENCE_S := 20.0           ## the introduction service may be quiet this long before the host hears of it
const RENEW_WAY_S := 10800.0
const FREE_KNOCKS := 3            ## a dropout is mostly over soon, and the host must hear of our new port
const KNOCK_AGAIN_MS := 60000
const ASK_LIMIT_S := 60.0
const RETURN_LIMIT_S := 25.0      ## how long finished players wait for somebody who dropped out
const TIME_SAMPLES := 12
const CH_STATE := 1
const CH_TIME := 2
const HOME_KEY := "ndg-home-network"
const FULL := "That game is full. Eight players is the most."

## The competition under way, the same on every computer, or null. The host's is the real one.
var contest: Contest
var introducer: Introducer
var finder: AddressFinder
var player_id := ""               ## A random number for this computer. Only the host ever sees it.

var _state := "offline"           # offline, hosting, lobby, joining, loading, in_event, reconnecting
var _epoch := 0
var _code: RoomCode
var _code_ready := false
var _hosting := false
var _solo := false
var _host_link := {"status": "", "text": "", "port": 0, "long_code": ""}
var _way := {}                    # host: what is known of the way in: outside, router, firewall, introduced
var _finding_way := false
var _way_age := 0.0
var _silence := 0.0
var _check: ConnectionCheck
var _options := {}
var _seats: Array[Dictionary] = []   # host only, the authority
var _roster: Array = []              # what everyone sees
var _my_id := 1
var _profile := {}
var _pings := {}
var _peer: ENetMultiplayerPeer
var _parting: Array = []               # closed sessions whose last words are still on their way
var _port := 0
var _banned := {}
var _challenges := {}
var _contest_file := ""           # host: where this contest is saved
var _kept_code := ""              # host: the code of a contest that goes on
var _known := {}                  # host: player id -> entrant id, so that points stay with whoever earned them
var _budget := {}
var _asking := {}                 # newcomers waiting for the host's yes
var _allowed := {}                # player ids the host has said yes to
var _punches: Array[Dictionary] = []
var _punch_timer := 0.0
var _keepalive := 0.0
var _ping_timer := 0.0
var _offer := {}
var _offer_age := 0.0

# The event. _current stays after the result, so that the last runners can still be seen to slow down.
var _current := {}                # {key, id, options, contest}
var _loaded_key := ""             # the event this computer has in memory
var clock_rate := 1.0             # seconds on the race clock for each real one. EventLink sets it
var _gun_usec := 0                # on the host's clock; 0 until it is agreed
var _clock_told := false          # this computer's event has its clock
var _load_started := 0.0
var _fresh := {}                  # host: entrant id -> [event time, packed state], waiting to be passed on
var _state_timer := 0.0
var _state_sent := -1000
var _attempts := {}               # host: entrant id -> {attempt number: attempt}
var _marks := {}                  # host: entrant id -> [mark, status]
var _heard := {}                  # attempts and marks this computer's event has been told
var _outbox: Array = []           # friend: this event's attempts and mark, said again after a dropout
var _all_in_at := 0.0             # host: when the last connected player finished
var _last_result := {}            # {key, id, results}

# Friend
var _auth_reply := {}
var _client_nonce := PackedByteArray()
var _connected := false
var _welcomed := false            # the host knows us. Before that, quick messages could overtake the handshake
var _last_route := {}
var _knocked_at := -1000000
var _knocks := 0                  # since the link was lost
var _knocked_for := 0.0           # the host's introduction that the last knock answered
var _progress_quiet := false      # the steps of calling again would hide what matters more
var _time_samples: Array = []     # [round trip, host clock minus ours] in microseconds
var _time_timer := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	introducer = Introducer.new()
	finder = AddressFinder.new()
	add_child(introducer)
	add_child(finder)
	introducer.message_received.connect(_on_introduction)
	introducer.reachable_changed.connect(_on_introducer_reachable)
	introducer.woke.connect(func() -> void: _way_age = maxf(_way_age, 60.0))
	player_id = _load_player_id()
	var api := multiplayer as SceneMultiplayer
	api.server_relay = false
	api.allow_object_decoding = false
	api.auth_callback = _on_auth
	api.auth_timeout = AUTH_LIMIT_S
	api.peer_authentication_failed.connect(_stop_asking)
	api.peer_authenticating.connect(_on_peer_authenticating)
	api.peer_connected.connect(_on_peer_connected)
	api.peer_disconnected.connect(_on_peer_disconnected)
	api.connected_to_server.connect(func() -> void: _connected = true)
	api.server_disconnected.connect(_on_server_lost)
	var settings := get_node_or_null("/root/Settings")
	if settings != null:
		settings.connect("changed", func(key: String, _value: Variant) -> void:
			if key in ["multiplayer/country", "gameplay/level"] and _state != "offline":
				_to_host(_ask_profile, [_own_profile()]))


# ---------------------------------------------------------------- What screens call


func get_state() -> String:
	return _state


## [{id, name, country, level, profile, lane, is_local, is_host, connected, ready, load_progress, waiting, ping_ms}]
## country is a three-letter code or "", from the setting multiplayer/country. level is how hard the game is for this player, one of
## Contest.LEVELS, from the setting gameplay/level; a change during an event counts from the next one. id is from 1 to 99 and stays with a player who drops out and comes back. waiting: came in during an event and joins from the next one.
func get_roster() -> Array:
	var out := _roster.duplicate(true)
	for seat: Dictionary in out:
		seat.is_local = seat.id == _my_id
		seat.ping_ms = _pings.get(seat.id, 0)
	return out


## The room code, once friends can use it.
func get_join_code() -> String:
	return _code.display() if _code != null and _code_ready else ""


## How friends can reach this host. status is "checking", "open" (the router opened the port), "manual" (something may
## stand in the way, and text says what to do) or "offline" (no internet address found). long_code lets a friend join
## without the introduction service. It holds this computer's address, so it is for copying, not for showing.
func get_host_link() -> Dictionary:
	return _host_link.duplicate()


## True for the player whose computer decides, and when playing alone.
func is_host() -> bool:
	return _hosting


func is_online() -> bool:
	return _peer != null or _state in ["hosting", "joining", "reconnecting"]


func local_entrant_id() -> int:
	return _my_id


## Tries everything that joining and hosting need, while no game is open. Each step sends connection_check_changed.
## The report has running, doing, verdict, hosting, joining, hosting_state, joining_state, rows [{name, state, text, fix}]
## and copy, a plain text without any address, name or code.
func check_connection() -> void:
	if _state != "offline" or _check != null:
		return
	_check = ConnectionCheck.new()
	_check.stun_servers = finder.stun_servers
	_check.use_upnp = finder.use_upnp
	_check.port = _free_port()
	_check.introduce_through(introducer)
	_check.changed.connect(func(report: Dictionary) -> void:
		connection_check_changed.emit(report)
		if not report.running:
			stop_connection_check())
	add_child(_check)


func stop_connection_check() -> void:
	if _check != null:
		_check.queue_free()
		_check = null


## Contests on this computer that can go on, newest first: [{file, when, players: [names], rivals, events_done, events, next_event}].
## To go on with one: host_session({"resume": file}), with solo or without, and then start_event().
func saved_contests() -> Array:
	return ContestStore.list()


func forget_contest(file: String) -> void:
	ContestStore.forget(file)


## options: solo, resume, and whatever the lobby shows everyone (see set_options). With solo set, nothing touches the network.
## With resume, a file from saved_contests, Net.contest is there at once, friends join with the code they had, and everyone
## who was in it gets their own place back. Returns ERR_FILE_CORRUPT when that file can't be read.
func host_session(options := {}) -> Error:
	if _state != "offline":
		return ERR_ALREADY_IN_USE
	var kept := ContestStore.open(str(options.resume)) if options.has("resume") else {}
	if options.has("resume") and kept.is_empty():
		return ERR_FILE_CORRUPT
	stop_connection_check()
	_epoch += 1
	_hosting = true
	_reset_session()
	_options = options.duplicate(true)
	_options.erase("resume")
	if not kept.is_empty():
		contest = Contest.from_data(kept.contest)
		_contest_file = options.resume
		_known = kept.places
		for key: String in _known.keys():
			if _known[key] == 1:
				_known.erase(key)  # the host is number 1, even on a new computer
		_known[player_id] = 1
		_options.merge(kept.get("options", {}))
		_kept_code = str(kept.get("code", ""))
		contest_changed.emit()
	_solo = _options.get("solo", false)
	_options.erase("solo")
	if _solo:
		_add_seat(1, player_id, _player_name())
		_push_roster()
		_set_state("lobby")
		return OK
	_set_state("hosting")
	_open_session(_epoch)
	return OK


## Takes a room code, a long code or an address on the home network.
func join_session(code_or_address: String) -> Error:
	if _state != "offline":
		return ERR_ALREADY_IN_USE
	var target := parse_target(code_or_address)
	if target.is_empty():
		join_failed.emit("That isn't a room code or an address. A room code has ten letters and numbers, like ABCDE-23456.")
		return ERR_INVALID_PARAMETER
	stop_connection_check()
	_epoch += 1
	_hosting = false
	_reset_session()
	_code = target.code
	_last_route = {"address": target.address, "port": target.port} if not target.address.is_empty() else {}
	_set_state("joining")
	_join(_epoch, target)
	return OK


## Accepts a room code, an address on the home network, or CODE@address:port for a port opened by hand.
static func parse_target(raw: String) -> Dictionary:
	var text := raw.strip_edges()
	var code: RoomCode = null
	var address := ""
	var at := text.find("@")
	if at >= 0:
		code = RoomCode.from_text(text.substr(0, at))
		if code == null:
			return {}
		address = text.substr(at + 1)
	else:
		code = RoomCode.from_text(text)
		if code == null:
			address = text
	var port := DEFAULT_PORT
	if not address.is_empty():
		if address.begins_with("["):
			var end := address.find("]")
			if address.substr(end + 1).begins_with(":"):
				port = int(address.substr(end + 2))
			address = address.substr(1, end - 1)
		elif address.count(":") == 1:
			port = int(address.get_slice(":", 1))
			address = address.get_slice(":", 0)
		var named := address.contains(".") and not address.contains(" ") and not address.begins_with(".")
		if port < 1 or port > 65535 or not (address.is_valid_ip_address() or named or address == "localhost"):
			return {}
	return {"code": code, "address": address, "port": port} if code != null or not address.is_empty() else {}


func leave_session() -> void:
	if _state == "offline":
		return
	_epoch += 1
	if _hosting and _peer != null:
		_closing.rpc(_farewell())
		if not _offer.is_empty():
			introducer.send({"type": "closed", "t": Time.get_unix_time_from_system()})
	_shut_peer(true)
	finder.close_router_port()
	_hosting = false
	_reset_session()
	_set_state("offline")
	if not _offer.is_empty():
		_offer = {}
		await get_tree().create_timer(9.0).timeout  # let the goodbye reach the service
	if _state == "offline":
		introducer.close()


func set_ready(ready: bool) -> void:
	_to_host(_ask_ready, [ready])


## Host only: what everybody in the lobby should know, such as the number of rivals and the difficulty. Plain data.
func set_options(options: Dictionary) -> void:
	if not _hosting:
		return
	_options.merge(options, true)
	for seat in _friends():
		_take_options.rpc_id(seat.peer_id, _options)
	options_changed.emit()


func get_options() -> Dictionary:
	return _options.duplicate(true)


## What else others should know of this player, such as a look. Small and plain. It ends up in the player's row in the
## contest, too. Call it at any time.
func set_profile(profile: Dictionary) -> void:
	_profile = profile.duplicate()
	_to_host(_ask_profile, [_own_profile()])


func _own_profile() -> Dictionary:
	return _checked_profile(_profile.merged({"country": str(_setting("multiplayer/country", "")), "level": str(_setting("gameplay/level", Levels.DEFAULT))}, true))


## A country is always there, if only as "", and a level too. What decides who a player is can't be set this way.
static func _checked_profile(profile: Dictionary) -> Dictionary:
	var out := profile.duplicate()
	for key: String in ["id", "name", "kind", "away", "lane", "rival"]:
		out.erase(key)
	var country := str(out.get("country", ""))
	out.country = country if RegEx.create_from_string("^[A-Z]{3}$").search(country) != null else ""
	if not out.get("level") in Contest.LEVELS:
		out.level = Contest.LEVEL
	return out


## Host only. The player can't come back into this session.
func remove_player(entrant_id: int) -> void:
	if not _hosting or entrant_id == 1:
		return
	for seat in _seats:
		if seat.id == entrant_id:
			_banned[seat.key] = true
			_seats.erase(seat)
			if seat.connected:
				_closing.rpc_id(seat.peer_id, "The host removed you from the game.")
				_disconnect_soon(seat.peer_id)
			_push_roster()
			_tell_all("%s was removed from the game." % seat.name)
			if _state == "in_event" and seat.playing:
				_settle(entrant_id, 0.0, SportEvent.DID_NOT_FINISH)
			return


# ---------------------------------------------------------------- An event, from start to result


## Host only. options: {rivals: 0 to 20, difficulty, seed, events: [ids]}. Then call start_event() for each event in turn.
func start_contest(options := {}) -> void:
	if not _hosting:
		return
	if _state in ["loading", "in_event"]:  # started again from the pause: the event that is on ends here
		for seat in _friends():
			_take_cancel.rpc_id(seat.peer_id)
		_back_to_lobby()
	contest = Contest.create([], int(options.get("rivals", 0)), int(options.get("seed", randi() & 0x7fffffff)), options.get("difficulty", "normal"),
		PackedStringArray(options.get("events", Scoring.ORDER)))
	contest = Contest.from_data(contest.to_data())  # the rivals in the same order as friends will have them, or lanes differ
	_contest_file = ContestStore.new_name()
	_enter_players()
	for seat in _friends():
		_take_contest.rpc_id(seat.peer_id, contest.to_data())
	contest_changed.emit()


## Host only. With no event_id it is the contest's next one. Everyone gets event_starting, loads, and answers with report_loaded.
## Whoever is here now takes part. Anyone who comes later waits for the next event.
func start_event(event_id := "", options := {}) -> void:
	if not _hosting:
		return
	while _state == "hosting":
		await get_tree().process_frame
	if _state != "lobby":
		return
	if contest != null:
		event_id = event_id if event_id != "" else contest.current_event()
		options = contest.options_for(event_id).merged(options, true)
		_enter_players()
	if event_id == "":
		return
	var about: Dictionary = options.duplicate(true)
	if not about.has("seed"):
		about["seed"] = randi() & 0x7fffffff
	_push_roster()
	var players := _roster.map(func(s: Dictionary) -> Dictionary: return {"id": s.id, "name": s.name, "lane": s.lane})
	if contest != null:
		players = contest.field_for(event_id).filter(func(e: Dictionary) -> bool: return e.kind != "rival").map(
			func(e: Dictionary) -> Dictionary: return {"id": e.id, "name": e.name, "lane": e.lane})
	for seat in _seats:
		seat.loaded = false
		seat.playing = true
		for player: Dictionary in players:
			if player.id == seat.id:
				seat.lane = player.lane
	about["players"] = players
	_gun_usec = 0
	_all_in_at = 0.0
	_fresh.clear()
	_attempts.clear()
	_marks.clear()
	_load_started = Time.get_ticks_msec() / 1000.0
	var event := {"key": Crypto.new().generate_random_bytes(8).hex_encode(), "id": event_id, "options": about,
		"contest": contest.to_data() if contest != null else {}}
	for seat in _friends():
		_begin_loading.rpc_id(seat.peer_id, event)
	_enter_event(event)
	_push_roster()


## Host: everybody in the session is in the contest. Those who left stay in it with the points they have, marked away.
func _enter_players() -> void:
	var here := {}
	for seat in _seats:
		here[seat.id] = seat
	for player: Dictionary in contest.players:
		player.away = not here.has(player.id)
		if here.has(player.id):
			player.merge(here[player.id].profile, true)
			player.name = here[player.id].name
			here.erase(player.id)
	for id: int in here:
		var player: Dictionary = here[id].profile.duplicate()
		player.merge({"id": id, "name": here[id].name, "kind": "local" if id == 1 else "remote", "away": false}, true)
		contest.players.append(player)


## This computer has the event in memory and can start.
func report_loaded() -> void:
	if _state != "loading":
		return
	_loaded_key = _current.key
	_to_host(_ask_loaded, [_current.key])


## Host only: stops the event for everybody, without a result.
func cancel_event() -> void:
	if not _hosting or _state not in ["loading", "in_event"]:
		return
	for seat in _friends():
		_take_cancel.rpc_id(seat.peer_id)
	_back_to_lobby()
	_take_cancel()


## Host only: ends the contest, and the event if one is on. Everybody stays together.
func return_to_lobby() -> void:
	if not _hosting or _state not in ["lobby", "loading", "in_event"]:
		return
	cancel_event()
	for seat in _friends():
		_take_contest.rpc_id(seat.peer_id, {})
	_take_contest({})


## Host only: whoever has no mark yet goes down as not finished, so that the event can end.
func end_waiting() -> void:
	if _hosting and _state == "in_event":
		for id in _unfinished():
			_settle(id, 0.0, SportEvent.DID_NOT_FINISH)


## The event clock as everybody shares it: the host's, corrected for the time messages take.
func event_clock() -> float:
	return (_host_usec() - _gun_usec) / 1e6 if _gun_usec != 0 else -INF


## The local athlete, up to 20 times a second. Goes nowhere when playing alone.
func send_entrant_state(state_now: Dictionary, at_s: float) -> void:
	if _peer == null or _current.is_empty() or _state not in ["in_event", "lobby"]:
		return
	var now := Time.get_ticks_msec()
	if now - _state_sent < 45:
		return
	_state_sent = now
	var packed := StatePack.pack(state_now)
	if _hosting:
		_fresh[1] = [at_s, packed]
	else:
		_ask_state.rpc_id(1, _tag(), at_s, packed)


## The local player's try in a field event: {mark, status, attempt}, and anything small and plain besides.
func send_attempt(attempt: Dictionary) -> void:
	_say_surely(_ask_attempt, [_current.get("key", ""), attempt])


## The local player's final mark in this event.
func send_mark(mark: float, status: String) -> void:
	_say_surely(_ask_mark, [_current.get("key", ""), mark, status])


## Something the local athlete did that others should hear and see. See EventLink.SHARED_MOMENTS.
func send_moment(moment_name: StringName, data: Dictionary) -> void:
	if _peer != null and _state == "in_event":
		_to_host(_ask_moment, [_tag(), String(moment_name), data])


## The finished event. The host's list goes to everyone and is official; from a friend's computer this does nothing.
func send_result(event_id: String, results: Array) -> void:
	if not _hosting or _state != "in_event":
		return
	for result: Dictionary in results:  # the last to finish may be the host, whose mark nobody has heard yet
		if result.id in _unfinished():
			_settle(result.id, result.mark, result.status)
	if contest != null:
		contest.add_results(event_id, results)
		results = contest.done[event_id]
		_save_contest()
	_last_result = {"key": _current.key, "id": event_id, "results": results.duplicate(true)}
	for seat in _friends():
		_take_result.rpc_id(seat.peer_id, _last_result)
	_back_to_lobby()
	result_received.emit(event_id, results)


## Host: after every event. A finished contest needs no saving.
func _save_contest() -> void:
	if contest.current_event() == "":
		ContestStore.forget(_contest_file)
	elif not ContestStore.save(_contest_file, {"contest": contest.to_data(), "places": _known, "options": _options,
			"code": _code.text if _code != null else _kept_code}):
		notice.emit("The contest could not be saved. Is the disk full?")


# ---------------------------------------------------------------- Hosting


func _open_session(epoch: int) -> void:
	_code = RoomCode.from_text(_kept_code)
	if _code == null:
		_code = RoomCode.generate()
	_add_seat(1, player_id, _player_name())
	await get_tree().process_frame
	for old: ENetMultiplayerPeer in _parting.duplicate():
		_end_goodbye(old)   # it still holds the port
	_port = _free_port()
	_way = {"outside": {}, "router": {"state": ""}, "firewall": "", "introduced": true}
	_way_age = 0.0
	_silence = 0.0
	_finding_way = false
	_set_host_link("checking", "Asking your router to open port %d." % _port)
	var outside := {}
	var peer: ENetMultiplayerPeer
	for attempt in 3:  # another program may take the port while the address servers answer
		outside = await finder.look_up_public(_port)
		if epoch != _epoch:
			return
		peer = ENetMultiplayerPeer.new()
		if _port != 0 and peer.create_server(_port, MAX_PLAYERS + 4) == OK:
			break
		peer = null
		_port = _free_port()
	if peer == null:
		_fail("The game could not open a network port. Another copy may be running.")
		return
	_peer = peer
	multiplayer.multiplayer_peer = peer
	_way.outside = outside
	_code_ready = true
	_set_state("lobby")
	_push_roster()
	introducer.open(_code)
	_make_offer()
	introducer.send(_offer)
	_watch_firewall(epoch)
	await _ask_router(epoch)


func _ask_router(epoch: int) -> void:
	_finding_way = true
	_way_age = 0.0
	var answer := await finder.open_router_port(_port)
	if epoch != _epoch:
		finder.close_router_port()
		return
	_finding_way = false
	if answer.state != "":
		_way.router = answer
	_make_offer()
	_describe_way()
	_introduce(epoch)


## Host: after a sleep, a restarted router or a long evening the address may be another one.
func _find_way_again() -> void:
	if _finding_way or _way_age < 60.0:
		return
	var epoch := _epoch
	_finding_way = true
	var outside := await finder.look_up_public(0)
	if epoch != _epoch:
		return
	if not outside.is_empty():
		var before: Dictionary = _way.outside
		_way.outside = {"address": outside.address, "port": before.get("port", _port)}
	await _ask_router(epoch)


func _introduce(epoch: int) -> void:
	var sent := await introducer.send(_offer)
	if epoch != _epoch:
		return
	if sent != _way.introduced:
		_way.introduced = sent
		_describe_way()


func _on_introducer_reachable(yes: bool) -> void:
	if _hosting and yes and _state != "offline" and not _way.is_empty():
		_silence = 0.0
		if not _way.introduced:
			_introduce(_epoch)
		_find_way_again()


## Windows asks its question when the game first hosts, perhaps behind a full screen, so look again for the answer.
func _watch_firewall(epoch: int) -> void:
	for pause: float in [0.0, 5.0, 10.0, 20.0, 40.0, 80.0]:
		await get_tree().create_timer(pause + 0.1).timeout
		if epoch != _epoch:
			return
		var thread := Thread.new()
		thread.start(WindowsFirewall.look)
		while thread.is_alive():
			await get_tree().process_frame
		var found: String = thread.wait_to_finish()
		if epoch != _epoch:
			return
		if found != _way.firewall:
			_way.firewall = found
			_make_offer()
			_describe_way()
			introducer.send(_offer)
		if found not in ["unasked", "blocked"]:
			return


## Where friends can try to reach this host, the surest first.
func _candidates() -> Array:
	var out := []
	var router: Dictionary = _way.router
	var outside: Dictionary = _way.outside
	if router.state == "open":
		var address: String = router.address if not router.address.is_empty() else outside.get("address", "")
		if not address.is_empty():
			out.append({"k": "map", "a": address, "p": router.port})
	if not outside.is_empty():
		if outside.port != _port:
			out.append({"k": "map", "a": outside.address, "p": _port})  # a rule the player made by hand
		out.append({"k": "wan", "a": outside.address, "p": outside.port})
	return out + AddressFinder.local_candidates(_port)


## Tells the host in plain words how friends can get in, and what to do if they can't.
func _describe_way() -> void:
	var router: Dictionary = _way.router
	var outside: Dictionary = _way.outside
	var ways := _candidates()
	var long_code := ""
	if not ways.is_empty() and ways[0].k != "v6":
		long_code = "%s@%s:%d" % [_code.display(), ways[0].a, ways[0].p]
	var status := "manual"
	var text := ""
	if outside.is_empty() and router.get("address", "").is_empty() and not _way.introduced:
		status = "offline"
		text = "No internet connection was found. Friends on your home network can still join: send them the long code."
	elif _way.firewall == "blocked":
		text = "Windows Firewall is set to keep friends out of %s. " % _game_name() + WindowsFirewall.FIX
	elif router.state == "open":
		status = "open"
		text = "Your router has opened port %d. Friends can join with the code." % _port
		if not outside.is_empty() and not router.address.is_empty() and router.address != outside.address:
			status = "manual"
			text = "Your router has opened port %d, but this computer reaches the internet by another way, as it does with a VPN. If friends can't join, turn the VPN off and host again." % _port
	elif router.state == "behind":
		text = ("Your router has no address of its own on the internet: there is a second router in front of it, or your provider shares one address between homes. "
			+ "Friends may still get through. If they can't, let someone else host. With a second router of your own, opening UDP port %d on both also works.") % _port
	elif router.state == "refused":
		text = ("Your router answered but would not open the port. Friends may still get through. If they can't, open UDP port %d to this "
			+ "computer in your router's settings, often called port forwarding, or let someone else host.") % _port
	else:
		text = ("Your router did not open the port by itself. Friends may still get through. If they can't, turn on UPnP in your router's settings and host again, "
			+ "or open UDP port %d to this computer there, often called port forwarding.") % _port
	if status != "offline" and not _way.introduced:
		status = "manual"
		var quiet := "The service that introduces friends isn't answering, so the short code won't work for now. " \
			+ ("Send friends the long code instead. " if not long_code.is_empty() else "") + "The game keeps trying."
		text = quiet if router.state == "open" and text.begins_with("Your router has opened port %d. " % _port) else quiet + "\n" + text
	if _way.firewall == "unasked":
		text += " If Windows asks whether %s may use the network, choose Allow." % _game_name()
	_host_link["long_code"] = long_code
	_set_host_link(status, text)


## The host's last words to friends.
func _farewell() -> String:
	var host := _name_of_host()
	if contest == null or contest.done.is_empty() or contest.current_event() == "":
		return "%s has closed the game." % host
	return "%s has closed the game. The contest is saved on their computer. When it goes on, join again with the same code: %s." \
		% [host, _code.display()]


func _name_of_host() -> String:
	for seat: Dictionary in _roster:
		if seat.is_host:
			return seat.name
	return "The host"


func _set_host_link(status: String, text: String) -> void:
	_host_link = {"status": status, "text": text, "port": _port, "long_code": _host_link.get("long_code", "") if status != "checking" else ""}
	host_link_changed.emit(status, text)


func _make_offer() -> void:
	_offer = {"type": "offer", "v": PROTOCOL, "ver": _version(), "t": Time.get_unix_time_from_system(), "c": _candidates(),
		"way": "firewall" if _way.firewall == "blocked" else _way.router.state, "port": _port}
	_offer_age = 0.0


func _free_port() -> int:
	var chosen := int(_setting("multiplayer/host_port", DEFAULT_PORT))
	var first := chosen if chosen >= 1024 and chosen < 65500 else DEFAULT_PORT
	for offset in 12:
		var probe := PacketPeerUDP.new()
		var ok := probe.bind(first + offset) == OK
		probe.close()
		if ok:
			return first + offset
	return 0


func _on_introduction(message: Dictionary) -> void:
	if not _hosting or message.get("type") != "knock" or not message.get("c") is Array:
		return
	var theirs := str(message.get("ver", "")).left(12)
	if not theirs.is_empty() and theirs != _version():
		notice.emit("A friend tried to join with version %s of the game. Yours is %s. Everyone needs the same one." % [clean_name(theirs), _version()])
		return
	var knocks := (message.c as Array).slice(0, 10)
	var home: String = _way.outside.get("address", "")
	var same_home := not home.is_empty() and knocks.any(func(c: Variant) -> bool: return c is Dictionary and c.get("a") == home)
	for candidate: Variant in knocks:
		if not candidate is Dictionary or not str(candidate.get("a", "")).is_valid_ip_address():
			continue
		var kind: String = str(candidate.get("k", ""))
		# Home addresses only mean something to a friend behind the same router.
		if kind in ["wan", "v6"] or kind == "lan" and same_home and AddressFinder.is_private(str(candidate.a)):
			_punches.append({"a": str(candidate.a), "p": clampi(int(candidate.get("p", 0)), 1, 65535), "left": 30.0})
	while _punches.size() > 16:
		_punches.pop_front()


func _add_seat(peer_id: int, key: String, player_name: String) -> Dictionary:
	var id: int = _known.get(key, 0)
	if id == 0:
		id = 1
		while id in _known.values():
			id += 1
		_known[key] = id
	# In the middle of an event a newcomer waits for the next one.
	var seat := {"peer_id": peer_id, "id": id, "key": key, "name": _unique_name(player_name), "ready": false, "connected": true,
		"profile": _own_profile() if peer_id == 1 else _checked_profile({}), "loaded": false, "playing": _state in ["lobby", "hosting", "offline"], "live": peer_id == 1, "heard": Time.get_ticks_msec(), "lane": 0}
	_seats.append(seat)
	_seats.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.id < b.id)
	return seat


func _unique_name(wanted: String) -> String:
	var taken := []
	for seat in _seats:
		taken.append(seat.name)
	var out := wanted
	var n := 2
	while out in taken:
		out = "%s %d" % [wanted, n]
		n += 1
	return out


func _seat_of(peer_id: int) -> Dictionary:
	for seat in _seats:
		if seat.peer_id == peer_id:
			return seat
	return {}


## Everybody connected but the host.
func _friends() -> Array:
	return _seats.filter(func(s: Dictionary) -> bool: return s.connected and s.peer_id != 1 and _link_is_open(s.peer_id))


## When several leave in one moment, the links of those not yet announced as gone are closed already, and sending to them is an error.
func _link_is_open(peer_id: int) -> bool:
	return _peer != null and peer_id in multiplayer.get_peers() and _peer.get_peer(peer_id).get_state() == ENetPacketPeer.STATE_CONNECTED


func _push_roster() -> void:
	var out := []
	if _state not in ["loading", "in_event"]:  # lanes are settled when an event starts
		for i in _seats.size():
			_seats[i].lane = LANE_ORDER[i]
	for seat in _seats:
		out.append({"id": seat.id, "name": seat.name, "country": seat.profile.country, "level": seat.profile.level, "profile": seat.profile, "lane": seat.lane if seat.playing else 0, "is_local": false, "is_host": seat.peer_id == 1,
			"connected": seat.connected, "ready": seat.ready, "load_progress": 1.0 if seat.loaded else 0.0, "waiting": not seat.playing, "ping_ms": 0})
	_take_roster(out)
	for seat in _friends():
		_take_roster.rpc_id(seat.peer_id, out)


func _process(delta: float) -> void:
	if _peer == null:
		return
	if not _hosting:
		if _welcomed:
			_keep_time(delta)
		return
	_tend_links(delta)
	for id: int in _budget:
		_budget[id] = minf(_budget[id] + delta * 40.0, 80.0)
	match _state:
		"loading":
			_check_loaded()
		"in_event":
			_watch_stragglers()
	_state_timer += delta
	if _state_timer >= STATE_INTERVAL:
		_state_timer = fmod(_state_timer, STATE_INTERVAL)
		_pass_states_on()


func _tend_links(delta: float) -> void:
	_punch_timer -= delta
	if _punch_timer <= 0.0 and not _punches.is_empty():
		_punch_timer = 0.3
		for i in range(_punches.size() - 1, -1, -1):
			var punch := _punches[i]
			punch.left -= 0.3
			_peer.host.socket_send(punch.a, punch.p, PackedByteArray([0]))
			if punch.left <= 0.0:
				_punches.remove_at(i)
	_keepalive -= delta
	if _keepalive <= 0.0:
		_keepalive = 15.0
		for target: Array in finder.stun_targets:  # keeps the router's path open while waiting for friends
			_peer.host.socket_send(target[0], target[1], AddressFinder.stun_request())
	_offer_age += delta
	if _offer_age > 10000.0 and not _offer.is_empty():  # the service forgets after twelve hours
		_make_offer()
		_introduce(_epoch)
	_way_age += delta
	if _way_age > RENEW_WAY_S:
		_find_way_again()
	_silence = 0.0 if introducer.is_reachable() else _silence + delta
	if _silence > SILENCE_S and _way.introduced:
		_way.introduced = false
		_describe_way()
	elif _way.introduced == false and _silence == 0.0 and _offer_age > 60.0:  # it listens but would not take the message
		_offer_age = 0.0
		_introduce(_epoch)
	_ping_timer -= delta
	if _ping_timer <= 0.0:
		_ping_timer = 1.0
		_measure_pings()


func _measure_pings() -> void:
	var out := {1: 0}
	for seat in _friends():
		var link := _peer.get_peer(seat.peer_id)
		if link != null:
			out[seat.id] = int(link.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME))
	_take_pings(out)
	for seat in _friends():
		if seat.live:
			_take_pings.rpc_id(seat.peer_id, out)


## Loading can freeze a computer for a while, so links are given more patience then.
func _set_patience(peer_id: int) -> void:
	if _peer == null:
		return
	var link := _peer.get_peer(peer_id)
	if link != null:
		if _state in ["in_event", "lobby"]:
			link.set_timeout(32, 5000, 10000)
		else:
			link.set_timeout(64, 40000, 60000)


# ---------------------------------------------------------------- Hosting an event


func _check_loaded() -> void:
	var host_ready := false
	var all_ready := true
	for seat in _seats:
		if seat.connected and seat.playing:
			if not seat.loaded:
				all_ready = false
			elif seat.peer_id == 1:
				host_ready = true
	if not host_ready or not (all_ready or Time.get_ticks_msec() / 1000.0 - _load_started > LOAD_LIMIT_S):
		return
	_gun_usec = Time.get_ticks_usec() + int((LEAD_IN_S + (0.0 if _solo else ONLINE_LEAD_S)) * 1e6)
	for seat in _friends():
		if seat.loaded:
			_start_clock.rpc_id(seat.peer_id, _current.key, _gun_usec)
	_clock_told = true
	_set_state("in_event")
	event_clock_set.emit(-LEAD_IN_S if _solo else event_clock())
	for player: Dictionary in contest.players if contest != null else []:
		if player.away and player.id in _unfinished():
			_settle(player.id, 0.0, SportEvent.DID_NOT_FINISH)


func _players() -> Array:
	return _current.get("options", {}).get("players", [])


func _unfinished() -> Array:
	return _players().map(func(p: Dictionary) -> int: return p.id).filter(func(id: int) -> bool: return not _marks.has(id))


## One player must not hold up the rest for ever: not by dropping out, and in a race not by standing still.
func _watch_stragglers() -> void:
	var missing := _unfinished()
	if missing.is_empty():
		return
	if event_clock() > MarkCheck.time_limit(_current.id):
		end_waiting()
		return
	var now := Time.get_ticks_msec() / 1000.0
	for seat in _seats:
		if seat.id in missing and seat.connected:
			_all_in_at = now
	if _all_in_at == 0.0:
		_all_in_at = now
	if now - _all_in_at > RETURN_LIMIT_S:
		end_waiting()


## A mark becomes official. The first one stands.
func _settle(id: int, mark: float, status: String) -> void:
	if _marks.has(id):
		return
	_marks[id] = [mark, status]
	for seat in _friends():
		if seat.playing:
			_take_mark.rpc_id(seat.peer_id, _current.key, id, mark, status)
	_take_mark(_current.key, id, mark, status)


func _pass_states_on() -> void:
	if _fresh.is_empty():
		return
	for seat in _friends():
		if not seat.live or not seat.loaded:
			continue
		var bundle := StreamPeerBuffer.new()
		for id: int in _fresh:
			if id != seat.id:
				var packed: PackedByteArray = _fresh[id][1]
				bundle.put_u8(id)
				bundle.put_float(_fresh[id][0])
				bundle.put_u8(packed.size())
				bundle.put_data(packed)
		if bundle.get_size() > 0:
			_take_states.rpc_id(seat.peer_id, _tag(), bundle.data_array)
	_fresh.clear()


## After a result or a stop: whoever is gone leaves the list, and those who waited are in.
func _back_to_lobby() -> void:
	for i in range(_seats.size() - 1, -1, -1):
		_seats[i].ready = false
		_seats[i].playing = true
		if not _seats[i].connected:
			_seats.remove_at(i)
	_set_state("lobby")
	_push_roster()


# ---------------------------------------------------------------- Joining


func _join(epoch: int, target: Dictionary) -> void:
	await get_tree().process_frame
	var result := ""
	if not target.address.is_empty():
		_progress("Calling the host")
		result = await _try_route(epoch, target.address, target.port, 0, 8.0)
	else:
		result = await _find_and_connect(epoch)
	if epoch != _epoch or result == "ok":
		return
	_fail(result if not result.is_empty() else "Nobody answered at that address. Check that the host has the lobby open. If they have, "
		+ "their router or Windows Firewall may be in the way: their lobby says what to do.")


## Returns "ok", or a sentence saying why it failed.
func _find_and_connect(epoch: int) -> String:
	_progress("Looking for the game")
	var inbox := {"offer": {}}
	var on_message := func(message: Dictionary) -> void:
		if message.get("type") in ["offer", "closed"] and message.get("t", 0.0) >= inbox.offer.get("t", 0.0):
			inbox.offer = message
	introducer.message_received.connect(on_message)
	introducer.open(_code, "12h")
	var waited := 0.0
	var heard := false
	while waited < 15.0 and inbox.offer.is_empty() and epoch == _epoch:
		await get_tree().process_frame
		waited += get_process_delta_time()
		heard = heard or introducer.is_reachable()
		if waited > 5.0 and not heard:
			_progress("The introduction service is slow to answer. Still trying")
	await get_tree().create_timer(0.5).timeout  # newer offers follow older ones
	var result := "Nobody is using that code. Check it with the host, and that their lobby is open."
	if not heard and inbox.offer.is_empty():
		result = "The service that introduces friends didn't answer. Check that this computer is online. If it is, ask the host to press " \
			+ "“Copy the long code” in their lobby and send it to you. It works without the service."
	var probe := PacketPeerUDP.new()
	probe.bind(0)
	var port := probe.get_local_port()
	probe.close()
	for attempt in 3:
		if epoch != _epoch:
			break
		if inbox.offer.get("type", "") == "closed":
			result = "That game has closed. If the host carries on with it, this code will work again. For a new game, ask for the new code."
			break
		if inbox.offer.is_empty():
			break
		if int(inbox.offer.get("v", 0)) != PROTOCOL or str(inbox.offer.get("ver", "")) != _version():
			result = _version_words(str(inbox.offer.get("ver", "")), _version())
			await introducer.send({"type": "knock", "ver": _version(), "t": Time.get_unix_time_from_system(), "c": []})
			break
		_progress("Finding a way through" if attempt == 0 else "Trying again to find a way through, %d of 3" % (attempt + 1))
		var outside := await finder.look_up_public(port)
		if epoch != _epoch:
			break
		var mine := []
		if not outside.is_empty():
			mine.append({"k": "wan", "a": outside.address, "p": outside.port})
		for candidate: Dictionary in AddressFinder.local_candidates(port):
			mine.append(candidate)
		# The service takes a limited number of messages a day from each home, so a long wait for the host knocks sparingly.
		# Nobody waits for the knock to be taken: with an open port the host can be reached without it.
		var news: float = inbox.offer.get("t", 0.0)
		if _state != "reconnecting" or _knocks < FREE_KNOCKS or news != _knocked_for or Time.get_ticks_msec() - _knocked_at > KNOCK_AGAIN_MS:
			_knocked_at = Time.get_ticks_msec()
			_knocks += 1
			_knocked_for = news
			introducer.send({"type": "knock", "ver": _version(), "t": Time.get_unix_time_from_system(), "c": mine})
		_progress("Calling the host")
		for route: Dictionary in _order_routes(inbox.offer.get("c", []), outside):
			if epoch != _epoch:
				break
			var answer := await _try_route(epoch, route.a, int(route.p), port, 2.5 if route.k == "lan" else 6.0)
			if answer == "ok" or not answer.is_empty():
				result = answer
				break
		if result == "ok" or _auth_reply.has("no"):
			break
		result = _blocked_words(str(inbox.offer.get("way", "")), int(inbox.offer.get("port", DEFAULT_PORT)), not outside.is_empty())
	introducer.message_received.disconnect(on_message)
	if epoch == _epoch:
		introducer.close()
	return result


## Why a friend who found the game could not reach it, judged by what both ends know.
static func _blocked_words(way: String, port: int, i_can_send: bool) -> String:
	var start := "The game was found, but the connection was blocked. "
	if not i_can_send:
		return start + "This computer's own network seems to stop game traffic, as those at work, in schools and in hotels often do. " \
			+ "If you use a VPN, turn it off. Or try another network, such as your phone's hotspot."
	match way:
		"firewall":
			return start + "Windows Firewall on the host's computer is keeping friends out. The host's lobby says how to let you in."
		"open":
			return start + "The host's router is open, so the likely cause is Windows Firewall or another security program on the host's computer. " \
				+ WindowsFirewall.FIX + " If that is right already, try another network at your end, such as your phone's hotspot."
		"behind":
			return start + "The host's router has no address of its own on the internet. Press Join once more, and if that fails let someone else host."
	return start + "Press Join once more. If that fails, the host can turn on UPnP in their router's settings or open UDP port %d there, or someone else can host." % port


static func _version_words(host: String, friend: String) -> String:
	if host.is_empty():
		return "The host has an older version of the game than yours, %s. Everyone needs the same one, so the host should get the newer one." % friend
	if host == friend:
		return "You and the host have different versions of the game. Use the same zip."
	var newer := host if host.naturalnocasecmp_to(friend) > 0 else friend
	return "The host has version %s of the game and you have %s. Everyone needs the same one, so %s should get %s." \
		% [host, friend, "you" if newer == host else "the host", newer]


func _version() -> String:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--pretend-version="):  # for tests
			return arg.get_slice("=", 1)
	return str(ProjectSettings.get_setting("application/config/version", ""))


static func _order_routes(candidates: Variant, outside: Dictionary) -> Array:
	var out := []
	if not candidates is Array:
		return out
	var same_home := false
	for c: Variant in candidates:
		if c is Dictionary and c.get("k") in ["wan", "map"] and c.get("a") == outside.get("address", "-"):
			same_home = true
	var order := ["lan", "wan", "map", "v6"] if same_home or outside.is_empty() else ["map", "wan", "v6", "lan"]
	for kind: String in order:
		for c: Variant in candidates:
			if c is Dictionary and c.get("k") == kind and str(c.get("a", "")).is_valid_ip_address() \
					and int(c.get("p", 0)) in range(1, 65536) and out.size() < 10:
				var twin := false
				for other: Dictionary in out:
					twin = twin or (other.a == c.a and int(other.p) == int(c.p))
				if not twin:
					out.append(c)
	return out


## Returns "ok", "" when nothing answered, or a sentence when the host refused.
func _try_route(epoch: int, address: String, port: int, local_port: int, wait_s: float) -> String:
	_shut_peer(false)
	var peer := ENetMultiplayerPeer.new()
	if peer.create_client(address, port, 0, 0, 0, local_port) != OK:
		return ""
	_peer = peer
	_connected = false
	_auth_reply = {}
	(multiplayer as SceneMultiplayer).auth_timeout = AUTH_LIMIT_S
	multiplayer.multiplayer_peer = peer
	var waited := 0.0
	while epoch == _epoch:
		await get_tree().process_frame
		waited += get_process_delta_time()
		if epoch != _epoch:
			return ""
		if _connected:
			_last_route = {"address": address, "port": port}
			_set_patience(1)
			return "ok"
		if _auth_reply.has("no"):
			var reason: String = _auth_reply.no
			_shut_peer(false)
			# A wrong key can mean a stranger's computer at the same home address, so keep looking.
			if reason == "key":
				_auth_reply = {}
				return ""
			return reason
		var status := peer.get_connection_status()
		if status == MultiplayerPeer.CONNECTION_DISCONNECTED:
			break
		if waited > (ASK_LIMIT_S + 5.0 if _auth_reply.has("wait") else wait_s if status == MultiplayerPeer.CONNECTION_CONNECTING else wait_s + 10.0):
			break
	if epoch == _epoch:
		_shut_peer(false)
	return ""


func _on_server_lost() -> void:
	if _hosting or _state in ["offline", "joining", "reconnecting"]:
		return
	_epoch += 1
	_knocks = 0
	_shut_peer(false)
	_progress_quiet = false
	_set_state("reconnecting")  # an event goes on meanwhile: this computer runs its own athlete
	_reconnect(_epoch)


func _reconnect(epoch: int) -> void:
	var started := Time.get_ticks_msec()
	var host := _name_of_host()
	var pause := 0.5
	while epoch == _epoch and Time.get_ticks_msec() - started < REJOIN_LIMIT_S * 1000.0:
		var gone := Time.get_ticks_msec() - started > HOST_GONE_S * 1000.0
		_progress(("%s's game has stopped answering. Stay here and you'll be let in again when it comes back. "
			+ "If you'd rather leave, the same code will let you back in.") % host if gone else "Connection lost. Calling the host again")
		var result := ""
		# Most dropouts are short, and somebody may be in the middle of a race. Never call from the same port as before: the
		# host may still be sending to the old link, and those packets would be taken for the new one's.
		for i in 0 if _last_route.is_empty() else QUICK_TRIES if pause == 0.5 else 1:
			result = await _try_route(epoch, _last_route.address, _last_route.port, 0, 2.5)
			if epoch != _epoch or result == "ok":
				return
			if not result.is_empty():
				break
		if result.is_empty() and _code != null:
			result = await _find_and_connect(epoch)
			if epoch != _epoch or result == "ok":
				return
			if _auth_reply.has("no") or result.begins_with("That game"):
				_fail(result)
				return
			_progress_quiet = Time.get_ticks_msec() - started > HOST_GONE_S * 1000.0
		await get_tree().create_timer(pause).timeout
		pause = minf(pause * 1.6, 12.0)
	if epoch == _epoch:
		_fail("%s's game never came back." % host)


func _progress(text: String) -> void:
	if not _progress_quiet or _state != "reconnecting" or text.contains("stopped answering"):
		connection_progress.emit(text)


func _fail(reason: String) -> void:
	_epoch += 1
	_shut_peer(false)
	introducer.close()
	finder.close_router_port()
	_hosting = false
	_offer = {}
	_reset_session()
	_set_state("offline")
	join_failed.emit(reason)


# ---------------------------------------------------------------- One clock for everybody


func _host_usec() -> int:
	return Time.get_ticks_usec() + (0 if _hosting or _time_samples.is_empty() else int(_best_sample()[1]))


## The quickest round trip had the least time to go wrong in.
func _best_sample() -> Array:
	var best: Array = _time_samples[0]
	for sample: Array in _time_samples:
		if sample[0] < best[0]:
			best = sample
	return best


func _keep_time(delta: float) -> void:
	_time_timer -= delta
	if _time_timer <= 0.0:
		_time_timer = 0.1 if _time_samples.size() < TIME_SAMPLES else 1.0
		_ask_time.rpc_id(1, Time.get_ticks_usec())


@rpc("any_peer", "call_remote", "unreliable", CH_TIME)
func _ask_time(asked_usec: int) -> void:
	var seat := _sender()
	if not seat.is_empty() and seat.live and _spend(seat, true):
		_tell_time.rpc_id(seat.peer_id, asked_usec, Time.get_ticks_usec())


@rpc("authority", "call_remote", "unreliable", CH_TIME)
func _tell_time(asked_usec: int, host_usec: int) -> void:
	var now := Time.get_ticks_usec()
	var trip := now - asked_usec
	if trip < 0 or trip > 5000000:
		return
	_time_samples.append([trip, host_usec + trip / 2 - now])
	if _time_samples.size() > TIME_SAMPLES:
		_time_samples.pop_front()


# ---------------------------------------------------------------- Proving you know the code


func _on_peer_authenticating(id: int) -> void:
	if _hosting:
		_challenges[id] = Crypto.new().generate_random_bytes(16)
		(multiplayer as SceneMultiplayer).send_auth(id, var_to_bytes({"s": _challenges[id]}))


func _on_auth(id: int, data: PackedByteArray) -> void:
	if data.size() > 1024:
		return
	var message: Variant = bytes_to_var(data)
	if not message is Dictionary:
		return
	if _hosting:
		_judge(id, message)
	elif message.has("s") and message.s is PackedByteArray and _client_nonce.is_empty():
		_client_nonce = Crypto.new().generate_random_bytes(16)
		var who := {"v": PROTOCOL, "ver": _version(), "id": player_id, "name": _player_name(), "c": _client_nonce, "open": _code == null}
		var mine := _own_profile()   # the rest of it follows, but these have to be there if an event starts at once
		who["country"] = mine.country
		who["level"] = mine.level
		who["proof"] = RoomCode.hmac(_key(), "join".to_utf8_buffer() + message.s + _client_nonce + player_id.to_utf8_buffer())
		_auth_reply["s"] = message.s
		(multiplayer as SceneMultiplayer).send_auth(1, var_to_bytes(who))
	elif message.has("wait"):
		_auth_reply["wait"] = true
		(multiplayer as SceneMultiplayer).auth_timeout = ASK_LIMIT_S + 10.0
		_progress("Waiting for the host to let you in")
	elif message.has("no"):
		_auth_reply["no"] = str(message.no).left(200)
	elif message.get("proof") is PackedByteArray and _auth_reply.has("s"):
		if RoomCode.same(message.proof, RoomCode.hmac(_key(), "host".to_utf8_buffer() + _client_nonce + _auth_reply.s)):
			(multiplayer as SceneMultiplayer).complete_auth(1)
		else:
			_auth_reply["no"] = "key"


func _key() -> PackedByteArray:
	return _code.auth_key if _code != null else HOME_KEY.to_utf8_buffer()


func _judge(id: int, who: Dictionary) -> void:
	if not _challenges.has(id):
		return
	var challenge: PackedByteArray = _challenges[id]
	_challenges.erase(id)
	var well_formed: bool = who.get("v") is int and who.get("id") is String and who.get("name") is String \
		and who.get("c") is PackedByteArray and who.get("proof") is PackedByteArray and who.id.length() == 64
	if not well_formed:
		_refuse(id, "key")
		return
	var theirs := clean_name(str(who.get("ver", "")).left(12)) if who.has("ver") else ""
	if who.v != PROTOCOL or theirs != _version():
		_refuse(id, _version_words(_version(), theirs))
		return
	var key := _code.auth_key
	if who.get("open", false) == true:
		# Joining by bare address is only for the host's own home network.
		var link := _peer.get_peer(id)
		if link == null or not AddressFinder.is_private(link.get_remote_address()):
			_refuse(id, "Joining by address from outside the host's home needs the room code too, as CODE@address.")
			return
		key = HOME_KEY.to_utf8_buffer()
	if not RoomCode.same(who.proof, RoomCode.hmac(key, "join".to_utf8_buffer() + challenge + who.c + who.id.to_utf8_buffer())):
		_refuse(id, "key")
		return
	if _banned.has(who.id):
		_refuse(id, "The host removed you from this game.")
		return
	var seat := _seat_with_key(who.id)
	# The same computer again, while its old link is still up. Is it a second copy of the game, or did the first one stop and
	# start again? A copy that still runs speaks at least once a second, so listen for a moment.
	var epoch := _epoch
	var asked := Time.get_ticks_msec()
	while not seat.is_empty() and seat.peer_id != 1 and seat.connected and seat.heard <= asked and Time.get_ticks_msec() - seat.heard < STILL_THERE_MS:
		await get_tree().process_frame
		if epoch != _epoch or id not in (multiplayer as SceneMultiplayer).get_authenticating_peers():
			return
		seat = _seat_with_key(who.id)
	if not seat.is_empty() and (seat.peer_id == 1 or seat.connected and seat.heard > asked):
		seat = {}
		who.id = (who.id + str(id)).sha256_text()
	if seat.is_empty():
		var policy: String = _setting("multiplayer/join_policy", "code")
		if policy == "closed" and not _known.has(who.id):
			_refuse(id, "The host has closed the game to new players.")
			return
		if _seats.size() >= MAX_PLAYERS:
			_refuse(id, FULL)
			return
		if policy == "ask" and not _allowed.has(who.id) and not _known.has(who.id):
			_ask_host(id, who, key, challenge)
			return
	_let_in(id, who, key, challenge)


func _seat_with_key(key: String) -> Dictionary:
	for seat in _seats:
		if seat.key == key:
			return seat
	return {}


func _let_in(id: int, who: Dictionary, key: PackedByteArray, challenge: PackedByteArray) -> void:
	_challenges[-id] = {"id": who.id, "name": clean_name(who.name), "profile": _checked_profile({"country": who.get("country", ""), "level": who.get("level")})}
	var api := multiplayer as SceneMultiplayer
	api.send_auth(id, var_to_bytes({"proof": RoomCode.hmac(key, "host".to_utf8_buffer() + who.c + challenge)}))
	api.complete_auth(id)


## Keeps a newcomer waiting at the door while the host decides.
func _ask_host(id: int, who: Dictionary, key: PackedByteArray, challenge: PackedByteArray) -> void:
	var api := multiplayer as SceneMultiplayer
	api.auth_timeout = ASK_LIMIT_S + 10.0
	api.send_auth(id, var_to_bytes({"wait": true}))
	_asking[id] = {"who": who, "key": key, "challenge": challenge}
	join_requested.emit(id, clean_name(who.name))
	var epoch := _epoch
	await get_tree().create_timer(ASK_LIMIT_S).timeout
	if epoch == _epoch and _asking.has(id):
		_stop_asking(id)
		_refuse(id, "The host didn't answer. Try again in a moment.")


## The host's reply to join_requested.
func answer_join(id: int, yes: bool) -> void:
	if not _hosting or not _asking.has(id):
		return
	var asked: Dictionary = _asking[id]
	_stop_asking(id)
	if not yes:
		_refuse(id, "The host didn't let you in this time.")
		return
	_allowed[asked.who.id] = true
	if _seats.size() >= MAX_PLAYERS:
		_refuse(id, FULL)
	elif id in (multiplayer as SceneMultiplayer).get_authenticating_peers():
		_let_in(id, asked.who, asked.key, asked.challenge)


func _stop_asking(id: int) -> void:
	if _asking.erase(id):
		join_request_ended.emit(id)
	if _asking.is_empty():
		(multiplayer as SceneMultiplayer).auth_timeout = AUTH_LIMIT_S


func _refuse(id: int, reason: String) -> void:
	(multiplayer as SceneMultiplayer).send_auth(id, var_to_bytes({"no": reason}))
	_disconnect_soon(id)


func _disconnect_soon(id: int) -> void:
	var peer := _peer
	await get_tree().create_timer(0.7).timeout
	if peer != null and peer == _peer:
		var link := peer.get_peer(id) if id in multiplayer.get_peers() \
			or id in (multiplayer as SceneMultiplayer).get_authenticating_peers() else null
		if link != null:
			link.peer_disconnect_later()


func _on_peer_connected(id: int) -> void:
	if not _hosting:
		return
	var who: Dictionary = _challenges.get(-id, {})
	_challenges.erase(-id)
	if who.is_empty():
		_peer.disconnect_peer(id)
		return
	var seat := _seat_with_key(who.id)
	var back := not seat.is_empty()
	if back:
		var old: int = seat.peer_id
		if seat.connected and old != id and old in multiplayer.get_peers():
			seat.peer_id = id  # first, so the old link's farewell isn't taken for this player leaving
			_peer.disconnect_peer(old, true)
			_peer.peer_disconnected.emit(old)  # nobody else says so after a forced end, and we would go on sending to a dead link
		seat.peer_id = id
		seat.connected = true
	elif _seats.size() >= MAX_PLAYERS:
		_peer.disconnect_peer(id)
		return
	else:
		back = _known.has(who.id)
		seat = _add_seat(id, who.id, who.name)
	seat.profile = seat.profile.merged(who.profile, true)
	seat.heard = Time.get_ticks_msec()
	seat.ready = false
	seat.live = false
	seat.loaded = false
	_budget[id] = 80.0
	_set_patience(id)
	var busy: bool = _state in ["loading", "in_event"] and seat.playing
	_welcome.rpc_id(id, {"id": seat.id, "options": _options, "event": _current if busy else {}, "last": _last_result,
		"contest": contest.to_data() if contest != null else {}})
	_push_roster()
	_tell_all("%s is back." % seat.name if back else "%s has joined." % seat.name if seat.playing
		else "%s has joined, and takes part from the next event." % seat.name)


func _on_peer_disconnected(id: int) -> void:
	if not _hosting:
		return
	_budget.erase(id)
	var seat := _seat_of(id)
	if seat.is_empty():
		return
	seat.connected = false
	seat.ready = false
	if _state in ["loading", "in_event"] and seat.playing:
		_tell_all("%s has dropped out, and can still come back." % seat.name)
	else:
		_seats.erase(seat)
		_tell_all("%s has left." % seat.name)
	_push_roster()


func _tell_all(text: String) -> void:
	notice.emit(text)
	for seat in _friends():
		_take_notice.rpc_id(seat.peer_id, text)


# ---------------------------------------------------------------- Messages to the host


func _to_host(method: Callable, args: Array) -> void:
	if _hosting:
		method.callv(args)
	elif _peer != null and _connected:
		method.rpc_id.callv([1] + args)


## A mark must arrive even if the link is down just now.
func _say_surely(method: Callable, args: Array) -> void:
	if not _hosting:
		_outbox.append([method, args])
	if _state == "in_event":
		_to_host(method, args)


## The seat of whoever sent the current message, or empty if it should be ignored.
func _sender() -> Dictionary:
	if not _hosting:
		return {}
	var id := multiplayer.get_remote_sender_id()
	var seat := _seat_of(1 if id == 0 else id)
	if not seat.is_empty():
		seat.heard = Time.get_ticks_msec()
	return seat


## Chatter leaves some of the allowance for messages the game waits for.
func _spend(seat: Dictionary, chatter := false) -> bool:
	if seat.peer_id == 1:
		return true
	if _budget.get(seat.peer_id, 0.0) < (30.0 if chatter else 1.0):
		return false
	_budget[seat.peer_id] -= 1.0
	return true


## Until this arrives the newcomer is still finishing its handshake, and hears nothing but ordered messages.
@rpc("any_peer", "call_remote", "reliable")
func _ask_hello() -> void:
	var seat := _sender()
	if not seat.is_empty():
		seat.live = true


@rpc("any_peer", "call_remote", "reliable")
func _ask_ready(ready: bool) -> void:
	var seat := _sender()
	if not seat.is_empty() and _spend(seat):
		seat.ready = ready
		_push_roster()


@rpc("any_peer", "call_remote", "reliable")
func _ask_profile(profile: Dictionary) -> void:
	var seat := _sender()
	if not seat.is_empty() and _spend(seat) and _is_plain(profile):
		seat.profile = _checked_profile(profile)
		_push_roster()


@rpc("any_peer", "call_remote", "reliable")
func _ask_loaded(key: String) -> void:
	var seat := _sender()
	if seat.is_empty() or not seat.playing or key != _current.get("key", "") or _state not in ["loading", "in_event"]:
		return
	seat.loaded = true
	_push_roster()
	if _state == "loading":
		_check_loaded()
	elif seat.peer_id != 1:
		# Late, or back after a dropout: the race is on, and this is what has happened so far.
		_start_clock.rpc_id(seat.peer_id, key, _gun_usec)
		for id: int in _attempts:
			for number: int in _attempts[id]:
				_take_attempt.rpc_id(seat.peer_id, key, id, _attempts[id][number])
		for id: int in _marks:
			_take_mark.rpc_id(seat.peer_id, key, id, _marks[id][0], _marks[id][1])


@rpc("any_peer", "call_remote", "unreliable_ordered", CH_STATE)
func _ask_state(tag: int, at_s: float, packed: PackedByteArray) -> void:
	var seat := _sender()
	if seat.is_empty() or not seat.playing or tag != _tag() or packed.size() > StatePack.LIMIT or not is_finite(at_s):
		return
	var state: Variant = StatePack.unpack(packed)
	if state is Dictionary:
		_fresh[seat.id] = [at_s, packed]
		entrant_state_received.emit(seat.id, state, at_s)


@rpc("any_peer", "call_remote", "reliable")
func _ask_attempt(key: String, attempt: Dictionary) -> void:
	var seat := _judged(key)
	if seat.is_empty() or not _is_plain(attempt) or not attempt.get("attempt") is int:
		return
	var number: int = attempt.attempt
	var mine: Dictionary = _attempts.get_or_add(seat.id, {})
	if number < 1 or number > 100 or mine.has(number):
		return
	var checked := attempt.duplicate()
	if not MarkCheck.is_possible(_current.id, attempt.get("mark"), attempt.get("status"), event_clock() * clock_rate):
		checked = {"mark": 0.0, "status": SportEvent.FOUL, "attempt": number}
		_tell_all("%s's mark can't be right, so it doesn't count." % seat.name)
	mine[number] = checked
	for other in _friends():
		if other.playing and other != seat:
			_take_attempt.rpc_id(other.peer_id, key, seat.id, checked)
	if seat.peer_id != 1:
		_take_attempt(key, seat.id, checked)


@rpc("any_peer", "call_remote", "reliable")
func _ask_mark(key: String, mark: float, status: String) -> void:
	var seat := _judged(key)
	if seat.is_empty() or _marks.has(seat.id):
		return
	if MarkCheck.is_possible(_current.id, mark, status, event_clock() * clock_rate) and _agrees(seat.id, mark, status):
		_settle(seat.id, mark, status)
	else:
		_tell_all("%s's mark can't be right, so it doesn't count." % seat.name)
		_settle(seat.id, 0.0, SportEvent.DID_NOT_FINISH)


## In a field event the final mark can't be better than the tries that led to it.
func _agrees(id: int, mark: float, status: String) -> bool:
	if Scoring.is_race(_current.id) or status != SportEvent.OK or not _attempts.has(id):
		return true
	return _attempts[id].values().any(func(a: Dictionary) -> bool: return a.status == SportEvent.OK and a.mark >= mark - 0.001)


## The sender's seat, if it takes part in this event and the event is still on.
func _judged(key: String) -> Dictionary:
	var seat := _sender()
	if seat.is_empty() or not _spend(seat) or not seat.playing or _state != "in_event" or key != _current.key:
		return {}
	return seat


@rpc("any_peer", "call_remote", "reliable")
func _ask_moment(tag: int, moment_name: String, data: Dictionary) -> void:
	var seat := _sender()
	if seat.is_empty() or not seat.playing or tag != _tag() or not _spend(seat, true) or moment_name.length() > 24 or not _is_plain(data):
		return
	for other in _friends():
		if other.playing and other != seat:
			_take_moment.rpc_id(other.peer_id, tag, seat.id, moment_name, data)
	if seat.peer_id != 1:
		moment_received.emit(seat.id, StringName(moment_name), data)


static func _is_plain(args: Dictionary) -> bool:
	if args.size() > 8:
		return false
	for key: Variant in args:
		if not key is String:
			return false
		var values: Array = args[key] if args[key] is Array else [args[key]]
		if values.size() > 16:
			return false
		for value: Variant in values:
			if not (value is int or value is bool or value == null or (value is float and is_finite(value)) \
					or (value is String and value.length() <= 80)):
				return false
	return true


# ---------------------------------------------------------------- Messages from the host


@rpc("authority", "call_remote", "reliable")
func _welcome(about: Dictionary) -> void:
	_welcomed = true
	_ask_hello.rpc_id(1)
	_my_id = about.id
	_ask_profile.rpc_id(1, _own_profile())
	_options = about.options
	options_changed.emit()
	if not about.event.is_empty():
		_enter_event(about.event)
		return
	_take_contest(about.contest)
	# The event this computer was in is over. It may have ended while the link was down.
	var was: String = _current.get("key", "") if _state == "reconnecting" else ""
	var unheard: bool = was != "" and _last_result.get("key", "") != was
	_set_state("lobby")
	if unheard and about.last.get("key", "") == was:
		_take_result(about.last)
	elif unheard:
		event_cancelled.emit()


@rpc("authority", "call_remote", "reliable")
func _begin_loading(event: Dictionary) -> void:
	_enter_event(event)


func _enter_event(event: Dictionary) -> void:
	if event.key == _loaded_key:  # back after a dropout, with the event still in memory
		_set_state("in_event" if _clock_told else "loading")
		_ask_loaded.rpc_id(1, event.key)
		for said: Array in _outbox:
			_to_host(said[0], said[1])
		return
	_current = event
	_loaded_key = ""
	clock_rate = 1.0
	_clock_told = false
	_heard.clear()
	_outbox.clear()
	if not _hosting:
		_gun_usec = 0
		if not event.contest.is_empty():
			_take_contest(event.contest)
	_set_state("loading")
	event_starting.emit(event.id, event.options.duplicate(true))


@rpc("authority", "call_remote", "reliable")
func _start_clock(key: String, gun_usec: int) -> void:
	var epoch := _epoch
	while epoch == _epoch and _time_samples.is_empty():
		await get_tree().process_frame
	if epoch != _epoch or key != _loaded_key:
		return
	_gun_usec = gun_usec
	if _clock_told:
		return
	_clock_told = true
	if _state == "loading":
		_set_state("in_event")
	event_clock_set.emit(event_clock())


@rpc("authority", "call_remote", "unreliable_ordered", CH_STATE)
func _take_states(tag: int, bundle: PackedByteArray) -> void:
	if tag != _tag():
		return
	var at := 0
	while at + 6 <= bundle.size():
		var size := bundle.decode_u8(at + 5)
		var state: Variant = StatePack.unpack(bundle.slice(at + 6, at + 6 + size))
		if state is Dictionary:
			entrant_state_received.emit(bundle.decode_u8(at), state, bundle.decode_float(at + 1))
		at += 6 + size


@rpc("authority", "call_remote", "reliable")
func _take_attempt(key: String, id: int, attempt: Dictionary) -> void:
	var name_of := "%d/%d" % [id, attempt.attempt]
	if key == _current.get("key", "") and not _heard.has(name_of):
		_heard[name_of] = true
		attempt_received.emit(id, attempt)


@rpc("authority", "call_remote", "reliable")
func _take_mark(key: String, id: int, mark: float, status: String) -> void:
	if key == _current.get("key", "") and not _heard.has(id):
		_heard[id] = true
		mark_received.emit(id, mark, status)


@rpc("authority", "call_remote", "reliable")
func _take_moment(tag: int, id: int, moment_name: String, data: Dictionary) -> void:
	if tag == _tag():
		moment_received.emit(id, StringName(moment_name), data)


@rpc("authority", "call_remote", "reliable")
func _take_result(result: Dictionary) -> void:
	_last_result = result
	_outbox.clear()
	if contest != null:
		contest.done[result.id] = result.results
	_set_state("lobby")
	result_received.emit(result.id, result.results)


@rpc("authority", "call_remote", "reliable")
func _take_cancel() -> void:
	_current = {}
	_loaded_key = ""
	_outbox.clear()
	_set_state("lobby")
	event_cancelled.emit()


## An empty one means that there is no contest any more.
@rpc("authority", "call_remote", "reliable")
func _take_contest(data: Dictionary) -> void:
	contest = Contest.from_data(data) if not data.is_empty() else null
	if contest != null:
		for player: Dictionary in contest.players:
			player.kind = "local" if player.id == _my_id else "remote"
	contest_changed.emit()


@rpc("authority", "call_remote", "reliable")
func _take_options(options: Dictionary) -> void:
	_options = options
	options_changed.emit()


@rpc("authority", "call_remote", "reliable")
func _take_roster(roster: Array) -> void:
	_roster = roster
	roster_changed.emit()


@rpc("authority", "call_remote", "unreliable")
func _take_pings(pings: Dictionary) -> void:
	_pings = pings


@rpc("authority", "call_remote", "reliable")
func _take_notice(text: String) -> void:
	notice.emit(text)


@rpc("authority", "call_remote", "reliable")
func _closing(reason: String) -> void:
	_fail(reason)


# ---------------------------------------------------------------- Odds and ends


## Marks the quick messages of one event, so that late ones can't be taken for the next.
func _tag() -> int:
	return str(_current.get("key", "")).left(6).hex_to_int()


func _set_state(state: String) -> void:
	var before := _state
	_state = state
	if _peer != null:
		if _hosting:
			for seat in _friends():
				_set_patience(seat.peer_id)
		elif _connected:
			_set_patience(1)
	if state != before:
		state_changed.emit(state)


func _reset_session() -> void:
	_seats.clear()
	_roster = []
	_my_id = 1
	contest = null
	_contest_file = ""
	_kept_code = ""
	_code = null
	_code_ready = false
	_solo = false
	_options = {}
	_pings.clear()
	_punches.clear()
	_banned.clear()
	_challenges.clear()
	_known.clear()
	_asking.clear()
	_allowed.clear()
	_budget.clear()
	_current = {}
	_loaded_key = ""
	_gun_usec = 0
	_clock_told = false
	_fresh.clear()
	_attempts.clear()
	_marks.clear()
	_heard.clear()
	_outbox.clear()
	_last_result = {}
	_time_samples.clear()
	roster_changed.emit()


func _shut_peer(gently: bool) -> void:
	_client_nonce = PackedByteArray()
	_connected = false
	_welcomed = false
	_time_samples.clear()  # the host may come back as another process, with another clock
	_time_timer = 0.0
	var peer := _peer
	_peer = null
	if peer == null:
		return
	if gently and peer.host != null:
		multiplayer.poll()
		for link in peer.host.get_peers():
			link.peer_disconnect_later()
		peer.host.refuse_new_connections(true)
		peer.host.service()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	if gently:
		_parting.append(peer)
		_say_goodbye(peer)
	else:
		peer.close()


## Goes on sending the last words until the others have them, since over a poor link the first try may be lost. Nobody waits for it.
func _say_goodbye(peer: ENetMultiplayerPeer) -> void:
	var until := Time.get_ticks_msec() + GOODBYE_MS
	while peer in _parting and _still_listens(peer) and Time.get_ticks_msec() < until:
		await get_tree().process_frame
	_end_goodbye(peer)


func _still_listens(peer: ENetMultiplayerPeer) -> bool:
	if peer.host == null:
		return false
	peer.host.service()
	return peer.host.get_peers().any(func(link: ENetPacketPeer) -> bool: return link.get_state() != ENetPacketPeer.STATE_DISCONNECTED)


func _end_goodbye(peer: ENetMultiplayerPeer) -> void:
	if peer in _parting:
		_parting.erase(peer)
		peer.close()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and _peer != null:
		if _hosting:
			_closing.rpc(_farewell())
		_shut_peer(true)
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		for peer: ENetMultiplayerPeer in _parting.duplicate():
			for i in 25:   # the window is closing, so this has to be short
				if not _still_listens(peer):
					break
				OS.delay_msec(15)
			_end_goodbye(peer)


func _setting(key: String, fallback: Variant) -> Variant:
	var settings := get_node_or_null("/root/Settings")
	var value: Variant = settings.call("get_value", key) if settings != null else null
	return value if value != null else fallback


static func _game_name() -> String:
	return str(ProjectSettings.get_setting("application/config/name"))


func _player_name() -> String:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--player-name="):
			return clean_name(arg.get_slice("=", 1))
	return clean_name(str(_setting("multiplayer/player_name", "")))


static func clean_name(raw: String) -> String:
	var out := ""
	for c in raw.strip_edges().left(24):
		if c.unicode_at(0) >= 32 and c not in "[]<>":
			out += c
	return out if not out.is_empty() else "Player"


## A random number kept on this computer, so the host can give a returning player their place back.
func _load_player_id() -> String:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--player-id="):
			return arg.get_slice("=", 1).sha256_text()
	var path := "user://player_id"
	var id := FileAccess.get_file_as_string(path) if FileAccess.file_exists(path) else ""
	if id.length() != 64 or not id.is_valid_hex_number():
		id = Crypto.new().generate_random_bytes(32).hex_encode()
		var file := FileAccess.open(path, FileAccess.WRITE)
		if file != null:
			file.store_string(id)
	return id
