extends MultiplayerPeerExtension
# Lets Godot's high-level multiplayer run over the relay's WebSocket.
# Frame: int32 other-peer id, uint8 transfer mode, uint8 channel, payload.
var link            # relay.gd, owns the socket
var unique_id := 1
var status := MultiplayerPeer.CONNECTION_CONNECTED
var _queue: Array = []
var _target := 0
var _mode := MultiplayerPeer.TRANSFER_MODE_RELIABLE
var _channel := 0
var _peers := {}
var _events: Array = []

func add_peer(id: int) -> void:
	_events.append([true, id])

func drop_peer(id: int) -> void:
	_events.append([false, id])

func receive(frame: PackedByteArray) -> void:
	if frame.size() < 6: return
	_queue.append([frame.decode_s32(0), frame.decode_u8(4), frame.decode_u8(5), frame.slice(6)])

func lost() -> void:
	for id in _peers.keys(): drop_peer(id)
	status = MultiplayerPeer.CONNECTION_DISCONNECTED

func _poll() -> void:
	while not _events.is_empty():
		var e: Array = _events.pop_front()
		if e[0] and not _peers.has(e[1]):
			_peers[e[1]] = true
			peer_connected.emit(e[1])
		elif not e[0] and _peers.has(e[1]):
			_peers.erase(e[1])
			peer_disconnected.emit(e[1])

func _get_available_packet_count() -> int:
	return _queue.size()

func _get_packet_script() -> PackedByteArray:
	return _queue.pop_front()[3] if not _queue.is_empty() else PackedByteArray()

func _get_packet_peer() -> int:
	return _queue[0][0] if not _queue.is_empty() else 0

func _get_packet_mode() -> MultiplayerPeer.TransferMode:
	return _queue[0][1] if not _queue.is_empty() else MultiplayerPeer.TRANSFER_MODE_RELIABLE

func _get_packet_channel() -> int:
	return _queue[0][2] if not _queue.is_empty() else 0

func _put_packet_script(buffer: PackedByteArray) -> Error:
	if status != MultiplayerPeer.CONNECTION_CONNECTED: return ERR_UNAVAILABLE
	var frame := PackedByteArray()
	frame.resize(6)
	frame.encode_s32(0, _target)
	frame.encode_u8(4, _mode)
	frame.encode_u8(5, _channel)
	frame.append_array(buffer)
	return link.send_frame(frame, _mode != MultiplayerPeer.TRANSFER_MODE_RELIABLE)

func _set_target_peer(peer: int) -> void:
	_target = peer

func _set_transfer_mode(mode: MultiplayerPeer.TransferMode) -> void:
	_mode = mode

func _get_transfer_mode() -> MultiplayerPeer.TransferMode:
	return _mode

func _set_transfer_channel(channel: int) -> void:
	_channel = channel

func _get_transfer_channel() -> int:
	return _channel

func _get_unique_id() -> int:
	return unique_id

func _is_server() -> bool:
	return unique_id == 1

func _is_server_relay_supported() -> bool:
	return false

func _get_connection_status() -> MultiplayerPeer.ConnectionStatus:
	return status

func _get_max_packet_size() -> int:
	return 1 << 20

func _close() -> void:
	status = MultiplayerPeer.CONNECTION_DISCONNECTED
	_peers.clear()
	_queue.clear()

func _disconnect_peer(peer: int, _force: bool) -> void:
	link.send_control({"t": "drop", "peer": peer})
	drop_peer(peer)

func _set_refuse_new_connections(_on: bool) -> void:
	pass

func _is_refusing_new_connections() -> bool:
	return false
