extends Node
# LAN room discovery: a searcher broadcasts a probe, every host answers with its room card.
const PORT := 24546
const PROBE := "BADIMCAN?"

var net
var found := {}  # "ip:port" -> room card
var _server: UDPServer
var _search: PacketPeerUDP
var _peers: Array[PacketPeerUDP] = []
var _resend := 0.0
var _age := {}

func announce(on: bool) -> void:
	if _server:
		_server.stop()
		_server = null
		_peers.clear()
	if on:
		_server = UDPServer.new()
		if _server.listen(PORT) != OK: _server = null

func search(on: bool) -> void:
	if _search:
		_search.close()
		_search = null
	found.clear()
	_age.clear()
	if on:
		_search = PacketPeerUDP.new()
		_search.set_broadcast_enabled(true)
		if _search.bind(0) != OK:
			_search = null
			return
		_resend = 0.0

func _process(dt: float) -> void:
	if _server:
		_server.poll()
		while _server.is_connection_available():
			var p := _server.take_connection()
			if p.get_packet().get_string_from_utf8() == PROBE:
				var card := {"name": net.room.get("name", ""), "count": net.players.size(), "max": net.room.get("max", 8),
					"locked": net.room.get("password", "") != "", "mode": net.room.get("mode", 0),
					"private": net.room.get("private", false), "port": net.PORT, "version": net.VERSION}
				if not card.private: p.put_packet(JSON.stringify(card).to_utf8_buffer())
	if _search == null: return
	_resend -= dt
	if _resend <= 0.0:
		_resend = 1.5
		for target in ["255.255.255.255", "127.0.0.1"]:
			_search.set_dest_address(target, PORT)
			_search.put_packet(PROBE.to_utf8_buffer())
		for key in found.keys():
			_age[key] += 1
			if _age[key] > 3: found.erase(key)
	while _search.get_available_packet_count() > 0:
		var text := _search.get_packet().get_string_from_utf8()
		var ip := _search.get_packet_ip()
		var card = JSON.parse_string(text)
		if card is Dictionary and card.has("name") and card.get("version") == net.VERSION:
			card["address"] = ip
			found["%s:%d" % [ip, int(card.port)]] = card
			_age["%s:%d" % [ip, int(card.port)]] = 0
