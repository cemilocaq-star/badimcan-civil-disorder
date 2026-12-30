extends Node
# Connection to the lobby/relay server (server/relay.py): room codes, public list,
# presence, invites and packet forwarding. Online play is unavailable until a relay URL is set.
signal peer_ready(peer: MultiplayerPeer, is_host: bool, code: String)
signal failed(reason: String)
signal rooms(list: Array)
signal presence(online: Dictionary)   # pid -> {name, code}
signal invited(from_name: String, code: String)
signal state_changed

const Settings = preload("res://core/settings.gd")
const Profile = preload("res://core/profile.gd")
const PEER = preload("res://net/relay_peer.gd")

var socket: WebSocketPeer
var region := ""
var ping_ms := 0
var connected := false
var peer
var _todo: Array = []
var _ping_at := 0.0
var _opened_at := 0.0
var _clock := 0.0

func url() -> String:
	var u: String = Settings.get_value("relay_url")
	if u == "": u = ProjectSettings.get_setting("badimcan/relay_url", "")
	return u

func configured() -> bool:
	return url() != ""

func connect_relay() -> void:
	if socket or not configured(): return
	socket = WebSocketPeer.new()
	socket.inbound_buffer_size = 1 << 20
	socket.outbound_buffer_size = 1 << 20
	_opened_at = _clock
	if socket.connect_to_url(url()) != OK:
		socket = null
		_fail("Server ünvanı səhvdir")

func _queue(msg: Dictionary) -> void:
	if not configured():
		_fail("Onlayn server ayarlanmayıb (Ayarlar → Şəbəkə)")
		return
	_todo.append(msg)
	connect_relay()

func create_room(r: Dictionary) -> void:
	_queue({"t": "create", "name": r.name, "max": r.max, "private": r.private, "password": r.password, "mode": r.mode})

func join_room(code: String, password: String) -> void:
	_queue({"t": "join", "code": code, "password": password})

func list_rooms() -> void:
	if configured(): _queue({"t": "list"})

func ask_presence(ids: Array) -> void:
	if configured(): _queue({"t": "presence", "ids": ids.slice(0, 50)})

func invite(to: String) -> void:
	_queue({"t": "invite", "to": to})

func leave_room() -> void:
	_todo.clear()
	peer = null
	if connected: send_control({"t": "leave"})

func send_control(msg: Dictionary) -> void:
	if socket and socket.get_ready_state() == WebSocketPeer.STATE_OPEN:
		socket.send_text(JSON.stringify(msg))

func send_frame(frame: PackedByteArray, droppable: bool) -> Error:
	if socket == null or socket.get_ready_state() != WebSocketPeer.STATE_OPEN: return ERR_UNAVAILABLE
	# WebSocket is reliable and ordered; drop stale snapshots instead of letting them queue up
	if droppable and socket.get_current_outbound_buffered_amount() > 64 * 1024: return OK
	return socket.send(frame)

func _fail(reason: String) -> void:
	_todo.clear()
	failed.emit.call_deferred(reason)

func _process(dt: float) -> void:
	_clock += dt
	if socket == null: return
	socket.poll()
	var state := socket.get_ready_state()
	if state == WebSocketPeer.STATE_CONNECTING:
		if _clock - _opened_at > 8.0:
			socket = null
			_fail("Server cavab vermir")
		return
	if state == WebSocketPeer.STATE_CLOSED:
		var was := connected
		socket = null
		connected = false
		if peer: peer.lost()
		peer = null
		state_changed.emit()
		if not was: _fail("Serverə qoşulmaq alınmadı")
		return
	if state != WebSocketPeer.STATE_OPEN: return
	if not connected:
		connected = true
		var me: Dictionary = Profile.get_data()
		send_control({"t": "hello", "id": me.id, "name": me.name})
		state_changed.emit()
	while not _todo.is_empty():
		send_control(_todo.pop_front())
	_ping_at -= dt
	if _ping_at <= 0.0:
		_ping_at = 2.0
		send_control({"t": "ping", "ms": Time.get_ticks_msec()})
	while socket and socket.get_available_packet_count() > 0:
		var data := socket.get_packet()
		if socket.was_string_packet():
			var msg = JSON.parse_string(data.get_string_from_utf8())
			if msg is Dictionary: _handle(msg)
		elif peer:
			peer.receive(data)

func _handle(m: Dictionary) -> void:
	match m.get("t", ""):
		"welcome":
			region = str(m.get("region", ""))
			state_changed.emit()
		"pong":
			ping_ms = Time.get_ticks_msec() - int(m.get("ms", 0))
		"created", "joined":
			peer = PEER.new()
			peer.link = self
			peer.unique_id = int(m.peer)
			if m.t == "joined":
				peer.add_peer(1)
			peer_ready.emit(peer, m.t == "created", str(m.get("code", "")))
		"peer_in":
			if peer: peer.add_peer(int(m.peer))
		"peer_out":
			if peer: peer.drop_peer(int(m.peer))
		"closed":
			if peer: peer.lost()
			peer = null
		"rooms":
			rooms.emit(m.get("rooms", []))
		"presence":
			presence.emit(m.get("online", {}))
		"invite":
			invited.emit(str(m.get("name", "?")), str(m.get("code", "")))
		"error":
			_fail(str(m.get("reason", "Xəta")))
