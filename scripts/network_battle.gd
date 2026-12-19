extends Node

signal status_updated(message: String)
signal health_updated(local_hp: int, enemy_hp: int, online: bool)
signal ammo_updated(magazine: int, reserve: int, reloading: bool, reload_seconds: float)
signal medkit_updated(ready: bool, cooldown_seconds: float)
signal action_confirmed(action: String, accepted: bool)

const PORT := 47777
const MAX_CLIENTS := 1
const ENET_CHANNELS := 2
const STATE_CHANNEL := 1
const MAX_HP := 100
const MAGAZINE_SIZE := 30
const START_RESERVE := 120
const DAMAGE_PER_HIT := 12
const FIRE_COOLDOWN_MS := 180
const RELOAD_DURATION_MS := 1250
const MEDKIT_AMOUNT := 35
const MEDKIT_COOLDOWN_MS := 12000
# Compact state snapshots at 20 Hz use a separate unordered-by-reliability channel.
const STATE_INTERVAL := 0.05
const CONNECT_TIMEOUT_MS := 12000

var peer: ENetMultiplayerPeer
var hosting := false
var connected := false
var client_peer_id := 0
var status := "LAN: OFFLINE"
var state_clock := 0.0
var snapshot_sequence := 0
var last_snapshot_sequence := -1
var next_request_id := 0
var last_client_request_id := 0
var connect_started_ms := 0
var last_state_received_ms := 0

# Host-authoritative match state. Only the host changes combat-critical values.
var host_hp := MAX_HP
var client_hp := MAX_HP
var host_magazine := MAGAZINE_SIZE
var client_magazine := MAGAZINE_SIZE
var host_reserve := START_RESERVE
var client_reserve := START_RESERVE
var host_last_fire_ms := 0
var client_last_fire_ms := 0
var host_reload_until_ms := 0
var client_reload_until_ms := 0
var host_medkit_ready_ms := 0
var client_medkit_ready_ms := 0

# Local practice state for offline play.
var practice_hp := MAX_HP
var practice_magazine := MAGAZINE_SIZE
var practice_reserve := START_RESERVE
var practice_last_fire_ms := 0
var practice_reload_until_ms := 0
var practice_medkit_ready_ms := 0

func _ready() -> void:
    _connect_multiplayer_signals()
    _emit_local_state()

func _connect_multiplayer_signals() -> void:
    if not multiplayer.peer_connected.is_connected(_on_peer_connected):
        multiplayer.peer_connected.connect(_on_peer_connected)
    if not multiplayer.peer_disconnected.is_connected(_on_peer_disconnected):
        multiplayer.peer_disconnected.connect(_on_peer_disconnected)
    if not multiplayer.connected_to_server.is_connected(_on_connected_to_server):
        multiplayer.connected_to_server.connect(_on_connected_to_server)
    if not multiplayer.connection_failed.is_connected(_on_connection_failed):
        multiplayer.connection_failed.connect(_on_connection_failed)
    if not multiplayer.server_disconnected.is_connected(_on_server_disconnected):
        multiplayer.server_disconnected.connect(_on_server_disconnected)

func start_host() -> void:
    leave_game(false)
    var candidate := ENetMultiplayerPeer.new()
    var error := candidate.create_server(PORT, MAX_CLIENTS, ENET_CHANNELS)
    if error != OK:
        _set_status("HOST ERROR: PORT %d UNAVAILABLE (%s)" % [PORT, error_string(error)])
        return

    peer = candidate
    multiplayer.multiplayer_peer = peer
    hosting = true
    connected = false
    client_peer_id = 0
    _reset_match_state()
    _set_status("HOST: WAITING FOR PLAYER")
    _emit_local_state()

func join_host(address: String) -> void:
    var ip := address.strip_edges()
    if not ip.is_valid_ip_address() or ip.contains(":"):
        _set_status("ENTER A VALID HOST IPv4")
        return

    leave_game(false)
    var candidate := ENetMultiplayerPeer.new()
    var error := candidate.create_client(ip, PORT, ENET_CHANNELS)
    if error != OK:
        _set_status("JOIN ERROR: COULD NOT START CLIENT (%s)" % error_string(error))
        return

    peer = candidate
    multiplayer.multiplayer_peer = peer
    hosting = false
    connected = false
    client_peer_id = 0
    connect_started_ms = Time.get_ticks_msec()
    last_state_received_ms = 0
    last_snapshot_sequence = -1
    _set_status("CONNECTING TO " + ip)
    _emit_local_state()

func leave_game(show_status := true) -> void:
    _reset_transport()
    hosting = false
    connected = false
    client_peer_id = 0
    _reset_match_state()
    _reset_practice_state()
    if show_status:
        _set_status("LAN: OFFLINE")
    _emit_local_state()

func request_fire() -> bool:
    return _request_action("fire")

func request_reload() -> bool:
    return _request_action("reload")

func request_medkit() -> bool:
    return _request_action("heal")

func _request_action(action: String) -> bool:
    if hosting:
        var host_accepted := _server_action(action, 1)
        action_confirmed.emit(action, host_accepted)
        return host_accepted

    if connected:
        next_request_id += 1
        _rpc_request_action.rpc_id(1, action, next_request_id)
        return true

    var practice_accepted := _practice_action(action)
    action_confirmed.emit(action, practice_accepted)
    return practice_accepted

func _process(delta: float) -> void:
    var now := Time.get_ticks_msec()

    if not hosting and not connected and connect_started_ms > 0 and now - connect_started_ms > CONNECT_TIMEOUT_MS:
        leave_game(false)
        _set_status("LAN: CONNECTION TIMED OUT")
        return

    if hosting:
        var changed := _finish_server_reloads(now)
        state_clock += delta
        if connected and (changed or state_clock >= STATE_INTERVAL):
            state_clock = 0.0
            # Update the host HUD and the remote peer on the same 20 Hz tick.
            _emit_local_state()
            _send_state_snapshot()
        elif changed or state_clock >= STATE_INTERVAL:
            state_clock = 0.0
            _emit_local_state()
    elif not connected:
        var changed := false
        if practice_reload_until_ms > 0 and now >= practice_reload_until_ms:
            _finish_practice_reload()
            changed = true
        state_clock += delta
        if changed or state_clock >= STATE_INTERVAL:
            state_clock = 0.0
            _emit_local_state()

func _reset_transport() -> void:
    var old_peer := peer
    multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
    if old_peer != null:
        old_peer.close()
    peer = null
    hosting = false
    connected = false
    client_peer_id = 0
    state_clock = 0.0
    snapshot_sequence = 0
    last_snapshot_sequence = -1
    next_request_id = 0
    last_client_request_id = 0
    connect_started_ms = 0
    last_state_received_ms = 0

func _reset_match_state() -> void:
    host_hp = MAX_HP
    client_hp = MAX_HP
    host_magazine = MAGAZINE_SIZE
    client_magazine = MAGAZINE_SIZE
    host_reserve = START_RESERVE
    client_reserve = START_RESERVE
    host_last_fire_ms = 0
    client_last_fire_ms = 0
    host_reload_until_ms = 0
    client_reload_until_ms = 0
    host_medkit_ready_ms = 0
    client_medkit_ready_ms = 0

func _reset_practice_state() -> void:
    practice_hp = MAX_HP
    practice_magazine = MAGAZINE_SIZE
    practice_reserve = START_RESERVE
    practice_last_fire_ms = 0
    practice_reload_until_ms = 0
    practice_medkit_ready_ms = 0
    practice_reload_until_ms = 0

func _on_peer_connected(id: int) -> void:
    if not hosting:
        return
    if client_peer_id != 0 and client_peer_id != id:
        return
    client_peer_id = id
    connected = true
    client_hp = MAX_HP
    client_magazine = MAGAZINE_SIZE
    client_reserve = START_RESERVE
    client_last_fire_ms = 0
    client_reload_until_ms = 0
    client_medkit_ready_ms = 0
    last_client_request_id = 0
    _set_status("LAN: PLAYER CONNECTED")
    _emit_local_state()
    _send_state_snapshot()

func _on_peer_disconnected(id: int) -> void:
    if hosting and id == client_peer_id:
        connected = false
        client_peer_id = 0
        client_hp = MAX_HP
        client_magazine = MAGAZINE_SIZE
        client_reserve = START_RESERVE
        client_reload_until_ms = 0
        client_medkit_ready_ms = 0
        last_client_request_id = 0
        _set_status("HOST: PLAYER LEFT - WAITING")
        _emit_local_state()

func _on_connected_to_server() -> void:
    connected = true
    connect_started_ms = 0
    _set_status("LAN: CONNECTED - SYNCING")
    _rpc_request_snapshot.rpc_id(1)

func _on_connection_failed() -> void:
    leave_game(false)
    _set_status("LAN: CONNECTION FAILED - CHECK WI-FI/IP")

func _on_server_disconnected() -> void:
    leave_game(false)
    _set_status("LAN: HOST DISCONNECTED")

@rpc("any_peer", "call_remote", "reliable", 0)
func _rpc_request_snapshot() -> void:
    if not hosting:
        return
    var sender := multiplayer.get_remote_sender_id()
    if sender == client_peer_id and connected:
        _send_state_snapshot()

@rpc("any_peer", "call_remote", "reliable", 0)
func _rpc_request_action(action: String, request_id: int) -> void:
    if not hosting or not connected:
        return
    var sender := multiplayer.get_remote_sender_id()
    if sender != client_peer_id or request_id <= 0:
        return
    if request_id <= last_client_request_id:
        _rpc_action_result.rpc_id(sender, request_id, action, false)
        return

    last_client_request_id = request_id
    var accepted := _server_action(action, sender)
    _rpc_action_result.rpc_id(sender, request_id, action, accepted)

@rpc("authority", "call_remote", "reliable", 0)
func _rpc_action_result(request_id: int, action: String, accepted: bool) -> void:
    if hosting or request_id <= 0:
        return
    action_confirmed.emit(action, accepted)

@rpc("authority", "call_remote", "unreliable_ordered", 1)
func _rpc_receive_state(snapshot: PackedInt32Array) -> void:
    if hosting or snapshot.size() != 11:
        return
    var incoming_sequence := snapshot[0]
    if incoming_sequence <= last_snapshot_sequence:
        return
    last_snapshot_sequence = incoming_sequence
    var first_state_packet := last_state_received_ms == 0
    last_state_received_ms = Time.get_ticks_msec()
    if first_state_packet:
        _set_status("LAN: CONNECTED")

    host_hp = clampi(snapshot[1], 0, MAX_HP)
    client_hp = clampi(snapshot[2], 0, MAX_HP)
    host_magazine = clampi(snapshot[3], 0, MAGAZINE_SIZE)
    client_magazine = clampi(snapshot[4], 0, MAGAZINE_SIZE)
    host_reserve = clampi(snapshot[5], 0, 999)
    client_reserve = clampi(snapshot[6], 0, 999)

    var now := Time.get_ticks_msec()
    host_reload_until_ms = now + maxi(0, snapshot[7])
    client_reload_until_ms = now + maxi(0, snapshot[8])
    host_medkit_ready_ms = now + maxi(0, snapshot[9])
    client_medkit_ready_ms = now + maxi(0, snapshot[10])
    connected = true
    _emit_local_state()

func _server_action(action: String, actor_id: int) -> bool:
    if not hosting:
        return false
    if actor_id != 1 and (not connected or actor_id != client_peer_id):
        return false

    var now := Time.get_ticks_msec()
    var actor_is_host := actor_id == 1

    match action:
        "fire":
            if actor_is_host:
                if host_magazine <= 0 or host_reload_until_ms > now:
                    return false
                if host_last_fire_ms > 0 and now - host_last_fire_ms < FIRE_COOLDOWN_MS:
                    return false
                host_last_fire_ms = now
                host_magazine -= 1
                if connected:
                    client_hp = maxi(0, client_hp - DAMAGE_PER_HIT)
            else:
                if client_magazine <= 0 or client_reload_until_ms > now:
                    return false
                if client_last_fire_ms > 0 and now - client_last_fire_ms < FIRE_COOLDOWN_MS:
                    return false
                client_last_fire_ms = now
                client_magazine -= 1
                host_hp = maxi(0, host_hp - DAMAGE_PER_HIT)

        "reload":
            if actor_is_host:
                if host_reload_until_ms > now or host_magazine >= MAGAZINE_SIZE or host_reserve <= 0:
                    return false
                host_reload_until_ms = now + RELOAD_DURATION_MS
            else:
                if client_reload_until_ms > now or client_magazine >= MAGAZINE_SIZE or client_reserve <= 0:
                    return false
                client_reload_until_ms = now + RELOAD_DURATION_MS

        "heal":
            if actor_is_host:
                if host_hp >= MAX_HP or host_medkit_ready_ms > now:
                    return false
                host_hp = mini(MAX_HP, host_hp + MEDKIT_AMOUNT)
                host_medkit_ready_ms = now + MEDKIT_COOLDOWN_MS
            else:
                if client_hp >= MAX_HP or client_medkit_ready_ms > now:
                    return false
                client_hp = mini(MAX_HP, client_hp + MEDKIT_AMOUNT)
                client_medkit_ready_ms = now + MEDKIT_COOLDOWN_MS

        _:
            return false

    _emit_local_state()
    if connected:
        _send_state_snapshot()
    return true

func _finish_server_reloads(now: int) -> bool:
    var changed := false
    if host_reload_until_ms > 0 and now >= host_reload_until_ms:
        var transfer := mini(MAGAZINE_SIZE - host_magazine, host_reserve)
        host_magazine += transfer
        host_reserve -= transfer
        host_reload_until_ms = 0
        changed = true

    if connected and client_reload_until_ms > 0 and now >= client_reload_until_ms:
        var transfer := mini(MAGAZINE_SIZE - client_magazine, client_reserve)
        client_magazine += transfer
        client_reserve -= transfer
        client_reload_until_ms = 0
        changed = true
    return changed

func _practice_action(action: String) -> bool:
    var now := Time.get_ticks_msec()
    match action:
        "fire":
            if practice_magazine <= 0 or practice_reload_until_ms > now:
                return false
            if practice_last_fire_ms > 0 and now - practice_last_fire_ms < FIRE_COOLDOWN_MS:
                return false
            practice_last_fire_ms = now
            practice_magazine -= 1

        "reload":
            if practice_reload_until_ms > now or practice_magazine >= MAGAZINE_SIZE or practice_reserve <= 0:
                return false
            practice_reload_until_ms = now + RELOAD_DURATION_MS

        "heal":
            if practice_hp >= MAX_HP or practice_medkit_ready_ms > now:
                return false
            practice_hp = mini(MAX_HP, practice_hp + MEDKIT_AMOUNT)
            practice_medkit_ready_ms = now + MEDKIT_COOLDOWN_MS

        _:
            return false

    _emit_local_state()
    return true

func _finish_practice_reload() -> void:
    var transfer := mini(MAGAZINE_SIZE - practice_magazine, practice_reserve)
    practice_magazine += transfer
    practice_reserve -= transfer
    practice_reload_until_ms = 0

func _send_state_snapshot() -> void:
    if not hosting or not connected or client_peer_id <= 0:
        return

    var now := Time.get_ticks_msec()
    snapshot_sequence += 1
    var snapshot := PackedInt32Array([
        snapshot_sequence,
        host_hp,
        client_hp,
        host_magazine,
        client_magazine,
        host_reserve,
        client_reserve,
        maxi(0, host_reload_until_ms - now),
        maxi(0, client_reload_until_ms - now),
        maxi(0, host_medkit_ready_ms - now),
        maxi(0, client_medkit_ready_ms - now)
    ])
    _rpc_receive_state.rpc_id(client_peer_id, snapshot)

func _emit_local_state() -> void:
    var now := Time.get_ticks_msec()
    if hosting:
        health_updated.emit(host_hp, client_hp, connected)
        ammo_updated.emit(host_magazine, host_reserve, host_reload_until_ms > now,
            maxf(0.0, float(host_reload_until_ms - now) / 1000.0))
        var heal_left := maxf(0.0, float(host_medkit_ready_ms - now) / 1000.0)
        medkit_updated.emit(host_hp < MAX_HP and heal_left <= 0.0, heal_left)
    elif connected:
        health_updated.emit(client_hp, host_hp, true)
        ammo_updated.emit(client_magazine, client_reserve, client_reload_until_ms > now,
            maxf(0.0, float(client_reload_until_ms - now) / 1000.0))
        var heal_left := maxf(0.0, float(client_medkit_ready_ms - now) / 1000.0)
        medkit_updated.emit(client_hp < MAX_HP and heal_left <= 0.0, heal_left)
    else:
        health_updated.emit(practice_hp, -1, false)
        ammo_updated.emit(practice_magazine, practice_reserve, practice_reload_until_ms > now,
            maxf(0.0, float(practice_reload_until_ms - now) / 1000.0))
        var heal_left := maxf(0.0, float(practice_medkit_ready_ms - now) / 1000.0)
        medkit_updated.emit(practice_hp < MAX_HP and heal_left <= 0.0, heal_left)

func _set_status(message: String) -> void:
    status = message
    status_updated.emit(status)

func _exit_tree() -> void:
    _reset_transport()
