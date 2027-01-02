extends Node
# Host-authoritative multiplayer. The host simulates everything; clients send input and requests.
# Transports: ENet (LAN / direct) and a WebSocket relay (online rooms). Game code is identical on both.
#
# Systems that need syncing join the group "replicated" and implement any of:
#   net_full() -> Variant / net_apply_full(data)        late joiners and reconnects
#   net_delta(peer, centre) -> Variant / net_apply_delta(data)   20 Hz, unreliable
#   net_request(peer, method, args)                      host only; the system validates
#   net_event(method, args)                              host -> everyone, reliable
signal changed            # roster, room or status changed: menus redraw
signal notice(text: String)

const Veg = preload("res://characters/veg.gd")
const PLAYERS_PER_PACKET := 5
const A = preload("res://assets.gd")
const Profile = preload("res://core/profile.gd")
const Loc = preload("res://core/loc.gd")
const LAN = preload("res://net/lan.gd")
const RELAY = preload("res://net/relay.gd")
const PORT := 24545
const VERSION := "0.2"
const ACTS := ["jump", "grab", "slide", "ragdoll", "dance", "use_car"]
const SEND_HZ := 20.0
const INTERP := 0.11         # remote entities are shown this far in the past
const KEEP_SECONDS := 300.0  # a dropped player can come back to the same spot
const SIZES := [4, 8, 12, 16]
const MODES := ["Sərbəst oyun", "Dolma ovu", "Yıxma döyüşü"]
const DISTRICTS := ["Mərkəz meydanı", "Sahil bulvarı", "Köhnə Şəhər", "Şüşə qüllələr"]

var main
var client := false
var hosting := false
var online := false       # current session goes through the relay
var frame := 0
var avatars := {}         # peer id -> CharacterBody3D (not the local player)
var inputs := {}          # host: peer id -> [dir, driving, seq]
var players := {}         # peer id -> {pid, name, character, colors, ping}
var room := {}
var owner_peer := 1       # lobby admin (start, settings, kick); simulation authority stays with the host
var status := ""          # "", "connecting", "connected", "reconnecting"
var ping_ms := 0
var relay                 # relay connection (rooms, presence, packets)
var lan                   # LAN room discovery

var _join_info := {}      # enough to reconnect
var _retries := 0
var _retry_at := 0.0
var _pending := {}        # host: peer id -> time it connected (waiting for hello)
var _kept := {}           # host: pid -> {pos, yaw, time}
var _rate := {}           # host: peer id -> [window start, count]
var _clock := 0.0
var _send_at := 0.0
var _ping_at := 0.0
var _seq := 0
var _history := []        # client prediction: [seq, position]
var _buffers := {}        # client: peer id -> [[time, state], ...]
var _offset := 0.0        # client: host time - local time
var _have_offset := false

func _ready() -> void:
	relay = RELAY.new()
	relay.name = "Relay"
	add_child(relay)
	lan = LAN.new()
	lan.name = "Lan"
	lan.net = self
	add_child(lan)
	multiplayer.peer_connected.connect(_peer_in)
	multiplayer.peer_disconnected.connect(_peer_out)
	multiplayer.connection_failed.connect(_connect_failed)
	multiplayer.server_disconnected.connect(_dropped)
	relay.peer_ready.connect(_relay_ready)
	relay.failed.connect(_relay_failed)
	_reset_roster()

func _reset_roster() -> void:
	var me: Dictionary = Profile.get_data()
	players = {1: {"pid": me.id, "name": me.name, "character": me.character, "colors": me.character_colors, "ping": 0}}
	owner_peer = 1
	room = {}

func in_session() -> bool:
	return client or hosting

func my_id() -> int:
	return multiplayer.get_unique_id() if in_session() else 1

func is_authority() -> bool:
	return not client

func player_node(peer: int) -> CharacterBody3D:
	if peer == my_id(): return main.player
	return avatars.get(peer)

func peer_of(node: Node) -> int:
	if node == main.player: return my_id()
	for id in avatars:
		if avatars[id] == node: return id
	return 0

# ------------------------------------------------------------------ rooms

static func clean_name(text: String, limit := 20) -> String:
	var out := ""
	for c in text.strip_edges():
		if c.unicode_at(0) >= 32: out += c
	return out.substr(0, limit)

func _room_from(options: Dictionary) -> Dictionary:
	var size: int = options.get("max", 8)
	return {"name": clean_name(options.get("name", "BADIMCAN otağı"), 32), "max": size if size in SIZES else 8,
		"private": bool(options.get("private", false)), "password": String(options.get("password", "")).substr(0, 32),
		"mode": clampi(options.get("mode", 0), 0, MODES.size() - 1), "district": clampi(options.get("district", 0), 0, DISTRICTS.size() - 1),
		"code": "", "started": false}

func host_lan(options := {}) -> bool:
	if in_session(): return false
	var r := _room_from(options)
	var peer := ENetMultiplayerPeer.new()
	if peer.create_server(int(options.get("port", PORT)), r.max) != OK:
		notice.emit(Loc.t("Otaq yaradılmadı (port tutulub?)"))
		return false
	_become_host(peer, r)
	online = false
	lan.announce(true)
	return true

func host_online(options: Dictionary) -> void:
	if in_session(): return
	online = true
	status = "connecting"
	_join_info = {"host_options": _room_from(options)}
	relay.create_room(_join_info.host_options)
	changed.emit()

func join_lan(address: String, password := "", port := PORT) -> bool:
	if in_session() and status != "reconnecting": return false
	var peer := ENetMultiplayerPeer.new()
	if peer.create_client(address, port) != OK:
		notice.emit(Loc.t("Ünvan səhvdir"))
		return false
	online = false
	_join_info = {"address": address, "port": port, "password": password}
	_become_client(peer)
	return true

func join_code(code: String, password := "") -> void:
	if in_session() and status != "reconnecting": return
	online = true
	status = "connecting" if status == "" else status
	_join_info = {"code": code.strip_edges().to_upper(), "password": password}
	relay.join_room(_join_info.code, password)
	changed.emit()

func _become_host(peer: MultiplayerPeer, r: Dictionary) -> void:
	multiplayer.multiplayer_peer = peer
	(multiplayer as SceneMultiplayer).server_relay = false
	hosting = true
	status = "connected"
	_reset_roster()
	room = r
	changed.emit()

func _become_client(peer: MultiplayerPeer) -> void:
	multiplayer.multiplayer_peer = peer
	(multiplayer as SceneMultiplayer).server_relay = false
	client = true
	status = "connecting" if status != "reconnecting" else status
	_have_offset = false
	_history.clear()
	changed.emit()

func _relay_ready(peer: MultiplayerPeer, is_host: bool, code: String) -> void:
	if is_host:
		var r: Dictionary = _join_info.host_options
		r.code = code
		_become_host(peer, r)
	else:
		_become_client(peer)

func _relay_failed(reason: String) -> void:
	if status == "reconnecting":
		_schedule_retry()
		return
	notice.emit(Loc.t(reason))
	leave(true)

# owner actions; the owner may be a client, so they travel as requests
func start_match() -> void:
	_owner_action("start", null)

func set_mode(mode: int) -> void:
	_owner_action("mode", mode)

func kick(peer: int) -> void:
	_owner_action("kick", peer)

func give_ownership(peer: int) -> void:
	_owner_action("owner", peer)

func _owner_action(what: String, value) -> void:
	if client: owner_request.rpc_id(1, what, value)
	else: _apply_owner(1, what, value)

@rpc("any_peer", "call_remote", "reliable")
func owner_request(what: String, value) -> void:
	_apply_owner(multiplayer.get_remote_sender_id(), what, value)

func _apply_owner(from: int, what: String, value) -> void:
	if client or (from != 1 and (from != owner_peer or not players.has(from))): return
	match what:
		"start":
			room.started = true
			get_tree().call_group("match", "start_match", int(room.get("mode", 0)))
		"mode":
			if value is int and value >= 0 and value < MODES.size():
				room.mode = value
				room.started = false
				get_tree().call_group("match", "stop_match")
		"kick":
			if value is int and value != 1 and value != from and players.has(value):
				refused.rpc_id(value, "Otaqdan çıxarıldınız")
				_drop_later(value)
		"owner":
			if value is int and players.has(value):
				owner_peer = value
	_send_roster()

# ------------------------------------------------------------------ looks

# the local player picked another character
func change_look() -> void:
	var me: Dictionary = Profile.get_data()
	main.dress_player(main.player, me)
	if client:
		if status == "connected": look_request.rpc_id(1, int(me.character), me.character_colors)
	else:
		_set_look(1, int(me.character), me.character_colors)

@rpc("any_peer", "call_remote", "reliable")
func look_request(character: int, colors: Dictionary) -> void:
	var id := multiplayer.get_remote_sender_id()
	if hosting and colors.size() <= 4 and _allowed(id): _set_look(id, character, colors)

func _set_look(id: int, character: int, colors: Dictionary) -> void:
	if not players.has(id): return
	players[id].character = clampi(character, 0, Veg.count())
	players[id].colors = Profile.clean_colors(colors)
	if avatars.has(id): main.dress_player(avatars[id], players[id])
	_send_roster()

# ------------------------------------------------------------------ leaving, reconnecting

func leave(silent := false) -> void:
	var was := in_session() or status != ""
	get_tree().call_group("match", "abandon")
	lan.announce(false)
	relay.leave_room()
	if multiplayer.multiplayer_peer and not multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	var was_client := client
	client = false
	hosting = false
	status = ""
	_join_info = {}
	_retries = 0
	_pending.clear()
	_kept.clear()
	_buffers.clear()
	for id in avatars.keys(): _remove_avatar(id)
	inputs.clear()
	_reset_roster()
	if was_client: main.set_client(false)
	if was and not silent: notice.emit(Loc.t("Otaqdan çıxdınız"))
	changed.emit()

func _connect_failed() -> void:
	if status == "reconnecting":
		_schedule_retry()
	else:
		notice.emit(Loc.t("Qoşulmaq alınmadı"))
		leave(true)

func _dropped() -> void:
	if not client: return
	if _join_info.is_empty():
		leave()
		return
	status = "reconnecting"
	_retries = 0
	for id in avatars.keys(): _remove_avatar(id)
	_buffers.clear()
	notice.emit(Loc.t("Bağlantı kəsildi, yenidən qoşuluruq…"))
	_schedule_retry()

func _schedule_retry() -> void:
	_retries += 1
	if _retries > 5:
		notice.emit(Loc.t("Yenidən qoşulmaq mümkün olmadı"))
		leave(true)
		return
	_retry_at = _clock + minf(pow(2.0, _retries - 1), 8.0)
	changed.emit()

func _retry() -> void:
	_retry_at = 0.0
	if multiplayer.multiplayer_peer:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	var info := _join_info
	if info.has("code"): join_code(info.code, info.password)
	else: join_lan(info.address, info.password, info.port)

# ------------------------------------------------------------------ handshake

func _peer_in(id: int) -> void:
	if not hosting: return
	_pending[id] = _clock
	challenge.rpc_id(id, Profile.get_data().server_id)

@rpc("authority", "call_remote", "reliable")
func challenge(server_id: String) -> void:
	var me: Dictionary = Profile.get_data()
	hello.rpc_id(1, {"pid": me.id, "name": me.name, "character": me.character, "colors": me.character_colors,
		"token": Profile.token_for(server_id), "password": _join_info.get("password", ""), "version": VERSION})

@rpc("any_peer", "call_remote", "reliable")
func hello(info: Dictionary) -> void:
	var id := multiplayer.get_remote_sender_id()
	if not hosting or not _pending.has(id): return
	# nothing is used, and the peer stays on the clock, unless every field has the right type
	for key in ["pid", "name", "token", "password", "version"]:
		if not info.get(key, "") is String or str(info.get(key, "")).length() > 200: return
	if not info.get("character", 0) is int: return
	var reason := ""
	var pid := clean_name(str(info.get("pid", "")), 32)
	if str(info.get("version", "")) != VERSION: reason = "Oyun versiyası uyğun deyil"
	elif pid.length() < 8: reason = "Yararsız oyunçu"
	elif room.password != "" and str(info.get("password", "")) != room.password: reason = "Şifrə səhvdir"
	elif players.size() >= room.max: reason = "Otaq doludur"
	elif players.values().any(func(p): return p.pid == pid): reason = "Bu oyunçu artıq otaqdadır"
	elif not main.economy.check_token(pid, str(info.get("token", ""))): reason = "Kimlik təsdiqlənmədi"
	if reason != "":
		refused.rpc_id(id, reason)
		_drop_later(id)
		return
	_pending.erase(id)
	players[id] = {"pid": pid, "name": clean_name(str(info.get("name", "?"))), "character": clampi(info.get("character", 0), 0, Veg.count()),
		"colors": Profile.clean_colors(info.get("colors")), "ping": 0}
	var a := _add_avatar(id)
	if _kept.has(pid) and _clock - _kept[pid].time < KEEP_SECONDS:
		a.position = _kept[pid].pos
	var full := {}
	for node in get_tree().get_nodes_in_group("replicated"):
		if node.has_method("net_full"): full[str(node.name)] = node.net_full()
	accepted.rpc_id(id, full, a.position, _clock)
	_send_roster()
	get_tree().call_group("replicated", "net_player_joined", id)
	notice.emit(players[id].name + " " + Loc.t("qoşuldu"))
	for other in avatars:
		if other != id: toast.rpc_id(other, players[id].name, "qoşuldu")

func _drop_later(id: int) -> void:
	get_tree().create_timer(0.4).timeout.connect(func():
		if hosting and id in multiplayer.get_peers(): multiplayer.multiplayer_peer.disconnect_peer(id))

@rpc("authority", "call_remote", "reliable")
func refused(reason: String) -> void:
	_join_info = {}
	notice.emit(Loc.t(reason))
	leave.call_deferred(true)

@rpc("authority", "call_remote", "reliable")
func accepted(full: Dictionary, at: Vector3, host_time: float) -> void:
	status = "connected"
	_retries = 0
	_offset = host_time - _clock
	_have_offset = true
	main.set_client(true)
	get_tree().call_group("match", "net_apply_full", [0, 0.0, {}, [], []])
	main.player.position = at
	main.player.velocity = Vector3.ZERO
	for node in get_tree().get_nodes_in_group("replicated"):
		if full.has(str(node.name)) and node.has_method("net_apply_full"):
			node.net_apply_full(full[str(node.name)])
	notice.emit(Loc.t("Qoşuldu"))
	changed.emit()

@rpc("authority", "call_remote", "reliable")
func toast(who: String, what: String) -> void:
	notice.emit(who + " " + Loc.t(what))

func _send_roster() -> void:
	if hosting: roster.rpc(players, room_public(), owner_peer)
	changed.emit()

func room_public() -> Dictionary:
	var r := room.duplicate()
	r.erase("password")
	return r

@rpc("authority", "call_remote", "reliable")
func roster(list: Dictionary, info: Dictionary, admin: int) -> void:
	players = list
	room = info
	owner_peer = admin
	for id in avatars.keys():
		if not players.has(id): _remove_avatar(id)
	for id in players:
		if id != my_id() and not avatars.has(id): _add_avatar(id)
		elif avatars.has(id): main.dress_player(avatars[id], players[id])
	changed.emit()

func _add_avatar(id: int) -> CharacterBody3D:
	var a: CharacterBody3D = main.make_player(main.spawn_point(int(room.get("district", 0))), players[id])
	a.authoritative = not client
	if client: a.get_child(0).disabled = true
	avatars[id] = a
	return a

func _remove_avatar(id: int) -> void:
	if not avatars.has(id): return
	avatars[id].leave()
	avatars[id].queue_free()
	avatars.erase(id)
	inputs.erase(id)
	_buffers.erase(id)

func _peer_out(id: int) -> void:
	if not hosting: return
	_pending.erase(id)
	_rate.erase(id)
	if not players.has(id): return
	if avatars.has(id):
		_kept[players[id].pid] = {"pos": avatars[id].position, "time": _clock}
	var who: String = players[id].name
	_remove_avatar(id)
	players.erase(id)
	if owner_peer == id: owner_peer = 1
	_send_roster()
	get_tree().call_group("replicated", "net_player_left", id)
	notice.emit(who + " " + Loc.t("çıxdı"))
	for other in avatars: toast.rpc_id(other, who, "çıxdı")

# ------------------------------------------------------------------ requests and events

# at most 20 requests a second from any one client
func _allowed(id: int) -> bool:
	if not players.has(id): return false
	var r: Array = _rate.get(id, [_clock, 0])
	if _clock - r[0] >= 1.0: r = [_clock, 0]
	r[1] += 1
	_rate[id] = r
	return r[1] <= 20

func act(a: String) -> void:
	if client:
		if status != "connected": return
		if a == "jump": main.player.jump()  # predicted
		remote_act.rpc_id(1, a)
	else:
		main.player.call(a)

@rpc("any_peer", "call_remote", "reliable")
func remote_act(a: String) -> void:
	var id := multiplayer.get_remote_sender_id()
	if hosting and a in ACTS and avatars.has(id) and _allowed(id):
		avatars[id].call(a)

# ask the authority to do something; runs directly when we are the authority
func request(system: String, method: String, args: Array = []) -> void:
	if client:
		if status == "connected": remote_request.rpc_id(1, system, method, args)
	else:
		_dispatch(1, system, method, args)

@rpc("any_peer", "call_remote", "reliable")
func remote_request(system: String, method: String, args: Array) -> void:
	var id := multiplayer.get_remote_sender_id()
	if hosting and args.size() <= 8 and _allowed(id):
		_dispatch(id, system, method, args)

func _dispatch(peer: int, system: String, method: String, args: Array) -> void:
	for node in get_tree().get_nodes_in_group("replicated"):
		if str(node.name) == system and node.has_method("net_request"):
			node.net_request(peer, method, args)
			return

# authority only: run net_event on this machine and every client (or just one peer)
func event(system: String, method: String, args: Array = [], only := 0) -> void:
	if client: return
	if only == 0 or only == 1: remote_event_local(system, method, args)
	if hosting:
		for id in avatars:
			if only == 0 or only == id: remote_event.rpc_id(id, system, method, args)

@rpc("authority", "call_remote", "reliable")
func remote_event(system: String, method: String, args: Array) -> void:
	remote_event_local(system, method, args)

func remote_event_local(system: String, method: String, args: Array) -> void:
	for node in get_tree().get_nodes_in_group("replicated"):
		if str(node.name) == system and node.has_method("net_event"):
			node.net_event(method, args)
			return

# ------------------------------------------------------------------ simulation and snapshots

func tick(dir: Vector3, dt: float) -> void:
	_clock += dt
	if _retry_at > 0.0 and _clock >= _retry_at: _retry()
	for id in _pending.keys():
		if _clock - _pending[id] > 10.0:
			_pending.erase(id)
			_drop_later(id)
	if client:
		_client_tick(dir, dt)
		return
	main.player.call("drive", dir, dt, main.driving)
	if not hosting: return
	for id in avatars:
		var i = inputs.get(id, [Vector3.ZERO, false, 0])
		avatars[id].drive(i[0], dt, i[1])
	_send_at -= dt
	if _send_at > 0.0: return
	_send_at += 1.0 / SEND_HZ
	var list := {1: _pack(main.player)}
	for id in avatars:
		list[id] = _pack(avatars[id])
	var systems := get_tree().get_nodes_in_group("replicated").filter(func(n): return n.has_method("net_delta"))
	for id in avatars:
		var extra := {}
		for node in systems:
			var d = node.net_delta(id, avatars[id].position)
			if d != null: extra[str(node.name)] = d
		# several small packets: one lost fragment would throw away a single big one
		var ack: int = inputs.get(id, [Vector3.ZERO, false, 0])[2]
		var ids: Array = list.keys()
		for from in range(0, ids.size(), PLAYERS_PER_PACKET):
			var part := {}
			for who in ids.slice(from, from + PLAYERS_PER_PACKET): part[who] = list[who]
			state.rpc_id(id, _clock, part, ack, {})
		for system in extra:
			var d = extra[system]
			if d is Dictionary and d.size() > 16:    # moved objects, a packetful at a time
				var keys: Array = d.keys()
				for from in range(0, keys.size(), 16):
					var some := {}
					for k in keys.slice(from, from + 16): some[k] = d[k]
					state.rpc_id(id, _clock, {}, ack, {system: some})
			else:
				state.rpc_id(id, _clock, {}, ack, {system: d})

func _pack(p) -> Array:
	var h: Node3D = main.weapons.holder(p)
	var flags: int = int(p.mouth.visible) | (int(p.rag != null) << 1) | (int(p.carrier != null) << 2)
	return [p.position, p.velocity, p.pivot.global_transform, p.model.transform, flags, p.ride_index(), h.get_meta("w"), h.get_meta("s"), p.pose]

@rpc("authority", "call_remote", "unreliable_ordered")
func state(time: float, list: Dictionary, ack: int, extra: Dictionary) -> void:
	if not client or status != "connected": return
	var off := time - _clock
	_offset = off if not _have_offset or absf(off - _offset) > 0.5 else lerpf(_offset, off, 0.05)
	_have_offset = true
	for id in list:
		if id == my_id():
			_reconcile(list[id], ack)
		elif avatars.has(id):
			if not _buffers.has(id): _buffers[id] = []
			_buffers[id].append([time, list[id]])
			while _buffers[id].size() > 12: _buffers[id].pop_front()
	for node in get_tree().get_nodes_in_group("replicated"):
		if extra.has(str(node.name)) and node.has_method("net_apply_delta"):
			node.net_apply_delta(extra[str(node.name)])

func _client_tick(dir: Vector3, dt: float) -> void:
	if status != "connected": return
	_seq += 1
	var p = main.player
	if p.rag == null and not p.server_rag and not p.server_carried:
		p.drive(dir, dt, main.driving)
		_history.append([_seq, p.position])
		if _history.size() > 180: _history.pop_front()
	if _seq % 2 == 0:
		send_input.rpc_id(1, dir, main.driving, _seq)
	_ping_at -= dt
	if _ping_at <= 0.0:
		_ping_at = 1.0
		ping.rpc_id(1, Time.get_ticks_msec(), ping_ms)
	var show := _clock + _offset - INTERP
	for id in _buffers:
		if avatars.has(id): _apply(avatars[id], _sample(_buffers[id], show))

# client prediction: compare the host position with where we were when we sent that input
func _reconcile(s: Array, ack: int) -> void:
	var p = main.player
	var flags: int = s[4]
	p.set_server_state(bool(flags & 2), bool(flags & 4), s[5], s[8])
	main.weapons.show_weapon(p, s[6], s[7])
	if flags & 6:
		p.position = s[0]
		p.velocity = Vector3.ZERO
		p.pivot.global_transform = s[2]
		p.model.transform = s[3]
		p.mouth.visible = bool(flags & 1)
		_history.clear()
		return
	while not _history.is_empty() and _history[0][0] < ack: _history.pop_front()
	if _history.is_empty() or _history[0][0] != ack:
		if p.position.distance_to(s[0]) > 4.0: p.position = s[0]
		return
	var error: Vector3 = s[0] - _history[0][1]
	if error.length() < 0.05: return
	var fix := error if error.length() > 3.0 else error * 0.25
	p.position += fix
	if error.length() > 3.0: p.velocity = s[1]
	for h in _history: h[1] += fix

func _sample(buffer: Array, time: float) -> Array:
	for i in range(buffer.size() - 1, -1, -1):
		if buffer[i][0] <= time:
			if i == buffer.size() - 1: return buffer[i][1]
			var a: Array = buffer[i][1]
			var b: Array = buffer[i + 1][1]
			var k: float = clampf((time - buffer[i][0]) / maxf(buffer[i + 1][0] - buffer[i][0], 0.001), 0.0, 1.0)
			var out := b.duplicate()
			out[0] = (a[0] as Vector3).lerp(b[0], k)
			out[2] = (a[2] as Transform3D).interpolate_with(b[2], k)
			out[3] = (a[3] as Transform3D).interpolate_with(b[3], k)
			return out
	return buffer[0][1]

func _apply(p, s: Array) -> void:
	var flags: int = s[4]
	p.position = s[0]
	p.pivot.global_transform = s[2]
	p.model.transform = s[3]
	p.mouth.visible = bool(flags & 1)
	p.set_server_state(bool(flags & 2), bool(flags & 4), s[5], s[8])
	main.weapons.show_weapon(p, s[6], s[7])

@rpc("any_peer", "call_remote", "unreliable_ordered")
func send_input(dir: Vector3, driving: bool, seq: int) -> void:
	var id := multiplayer.get_remote_sender_id()
	if hosting and avatars.has(id) and dir.is_finite():
		dir.y = 0.0
		inputs[id] = [dir.limit_length(), driving, seq]

@rpc("any_peer", "call_remote", "unreliable_ordered")
func ping(sent: int, measured: int) -> void:
	var id := multiplayer.get_remote_sender_id()
	if hosting and players.has(id):
		players[id].ping = clampi(measured, 0, 9999)
		pong.rpc_id(id, sent)

@rpc("authority", "call_remote", "unreliable_ordered")
func pong(sent: int) -> void:
	ping_ms = Time.get_ticks_msec() - sent
	if players.has(my_id()): players[my_id()].ping = ping_ms
