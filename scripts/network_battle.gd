extends Node

signal status_updated(message: String)
signal health_updated(local_hp: int, enemy_hp: int, online: bool)

const PORT := 47777
const DAMAGE := 10
const HEARTBEAT_SECONDS := 1.0
const STATE_SECONDS := 0.1
const TIMEOUT_SECONDS := 6.0
const MAX_PACKET_BYTES := 1024

var udp: PacketPeerUDP
var hosting := false
var connected := false
var local_hp := 100
var enemy_hp := 100
var host_ip := ""
var peer_ip := ""
var peer_port := 0
var status := "LAN: OFFLINE"
var heartbeat_clock := 0.0
var state_clock := 0.0
var last_packet_clock := 0.0

func _process(delta: float) -> void:
	if udp == null:
		return
	while udp.get_available_packet_count() > 0:
		var packet := udp.get_packet()
		if packet.size() > MAX_PACKET_BYTES:
			continue
		var parsed: Variant = JSON.parse_string(packet.get_string_from_utf8())
		if parsed is Dictionary:
			_handle_packet(parsed, udp.get_packet_ip(), udp.get_packet_port())
	heartbeat_clock += delta
	state_clock += delta
	if not hosting and heartbeat_clock >= HEARTBEAT_SECONDS:
		heartbeat_clock = 0.0
		_send({"type": "PING" if connected else "HELLO"}, host_ip, PORT)
	if hosting and connected and state_clock >= STATE_SECONDS:
		state_clock = 0.0
		_send_state()
	if connected and Time.get_ticks_msec() / 1000.0 - last_packet_clock > TIMEOUT_SECONDS:
		connected = false
		if hosting:
			peer_ip = ""
			peer_port = 0
			_set_status("HOST: WAITING FOR PLAYER")
		else:
			_set_status("LAN: CONNECTION LOST")
		_emit_health()

func start_host() -> void:
	stop_network()
	udp = PacketPeerUDP.new()
	var error := udp.bind(PORT, "0.0.0.0")
	if error != OK:
		udp = null
		_set_status("HOST ERROR: UDP PORT UNAVAILABLE")
		return
	hosting = true
	local_hp = 100
	enemy_hp = 100
	_set_status("HOST: WAITING ON PORT %d" % PORT)
	_emit_health()

func join_host(address: String) -> void:
	var ip := address.strip_edges()
	if not ip.is_valid_ip_address() or ip.contains(":"):
		_set_status("ENTER A VALID HOST IPv4")
		return
	stop_network()
	udp = PacketPeerUDP.new()
	var error := udp.bind(0, "0.0.0.0")
	if error != OK:
		udp = null
		_set_status("JOIN ERROR: UDP SOCKET")
		return
	hosting = false
	host_ip = ip
	local_hp = 100
	enemy_hp = 100
	heartbeat_clock = HEARTBEAT_SECONDS
	_set_status("CONNECTING TO " + ip)
	_emit_health()

func leave_game() -> void:
	if udp != null and connected:
		if hosting:
			_send({"type": "BYE"}, peer_ip, peer_port)
		else:
			_send({"type": "BYE"}, host_ip, PORT)
	stop_network()
	_set_status("LAN: OFFLINE")
	_emit_health()

func register_local_shot() -> void:
	if not connected or udp == null:
		return
	if hosting:
		enemy_hp = maxi(0, enemy_hp - DAMAGE)
		_emit_health()
		_send_state()
	else:
		_send({"type": "FIRE", "damage": DAMAGE}, host_ip, PORT)

func _handle_packet(data: Dictionary, sender_ip: String, sender_port: int) -> void:
	var kind := str(data.get("type", ""))
	if hosting:
		if kind == "HELLO":
			if connected and (sender_ip != peer_ip or sender_port != peer_port):
				return
			peer_ip = sender_ip
			peer_port = sender_port
			connected = true
			last_packet_clock = Time.get_ticks_msec() / 1000.0
			_set_status("HOST: PLAYER CONNECTED")
			_send({"type": "WELCOME", "host_hp": local_hp, "client_hp": enemy_hp}, peer_ip, peer_port)
			_send_state()
			_emit_health()
			return
		if not connected or sender_ip != peer_ip or sender_port != peer_port:
			return
		last_packet_clock = Time.get_ticks_msec() / 1000.0
		if kind == "PING":
			_send_state()
		elif kind == "FIRE":
			local_hp = maxi(0, local_hp - clampi(int(data.get("damage", DAMAGE)), 1, 25))
			_emit_health()
			_send_state()
		elif kind == "BYE":
			connected = false
			peer_ip = ""
			peer_port = 0
			_set_status("HOST: PLAYER LEFT")
			_emit_health()
	else:
		if sender_ip != host_ip:
			return
		if kind == "WELCOME" or kind == "STATE":
			connected = true
			last_packet_clock = Time.get_ticks_msec() / 1000.0
			local_hp = clampi(int(data.get("client_hp", 100)), 0, 100)
			enemy_hp = clampi(int(data.get("host_hp", 100)), 0, 100)
			_set_status("LAN: CONNECTED")
			_emit_health()
		elif kind == "BYE":
			connected = false
			_set_status("LAN: HOST LEFT")
			_emit_health()

func _send_state() -> void:
	if hosting and connected:
		_send({"type": "STATE", "host_hp": local_hp, "client_hp": enemy_hp}, peer_ip, peer_port)

func _send(data: Dictionary, address: String, port: int) -> void:
	if udp == null or address.is_empty() or port <= 0:
		return
	var bytes := JSON.stringify(data).to_utf8_buffer()
	if bytes.size() <= MAX_PACKET_BYTES:
		udp.set_dest_address(address, port)
		udp.put_packet(bytes)

func _set_status(message: String) -> void:
	status = message
	status_updated.emit(status)

func _emit_health() -> void:
	health_updated.emit(local_hp, enemy_hp, connected)

func stop_network() -> void:
	if udp != null:
		udp.close()
		udp = null
	hosting = false
	connected = false
	peer_ip = ""
	peer_port = 0
	host_ip = ""
	heartbeat_clock = 0.0
	state_clock = 0.0

func _exit_tree() -> void:
	stop_network()
