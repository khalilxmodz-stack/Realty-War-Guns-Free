extends Node

signal status_updated(message: String)
signal health_updated(local_hp: int, enemy_hp: int, online: bool)
signal ammo_updated(magazine: int, reserve: int, reloading: bool, reload_seconds: float)
signal medkit_updated(ready: bool, cooldown_seconds: float)

const PORT := 47777
const MAX_CLIENTS := 1
const MAX_HP := 100
const MAGAZINE_SIZE := 30
const START_RESERVE := 120
const DAMAGE_PER_HIT := 12
const FIRE_COOLDOWN_MS := 180
const RELOAD_DURATION_MS := 1250
const MEDKIT_AMOUNT := 35
const MEDKIT_COOLDOWN_MS := 12000
const STATE_INTERVAL := 0.25

var peer: ENetMultiplayerPeer
var hosting := false
var connected := false
var client_peer_id := 0
var status := "LAN: OFFLINE"

# Host-authoritative match state.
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
var state_clock := 0.0

# Local practice values when no LAN session is active.
var practice_hp := MAX_HP
var practice_magazine := MAGAZINE_SIZE
var practice_reserve := START_RESERVE
var practice_last_fire_ms := 0
var practice_reload_until_ms := 0
var practice_medkit_ready_ms := 0

func _ready() -> void:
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
    _emit_local_state()

func start_host() -> void:
    _reset_transport()
    var candidate := ENetMultiplayerPeer.new()
    var error := candidate.create_server(PORT, MAX_CLIENTS)
    if error != OK:
        _set_status("HOST ERROR: PORT %d UNAVAILABLE" % PORT)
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

    _reset_transport()
    var candidate := ENetMultiplayerPeer.new()
    var error := candidate.create_client(ip, PORT)
    if error != OK:
        _set_status("JOIN ERROR: COULD NOT START CLIENT")
        return

    peer = candidate
    multiplayer.multiplayer_peer = peer
    hosting = false
    connected = false
    client_peer_id = 0
    _set_status("CONNECTING TO " + ip)
    _emit_local_state()

func leave_game() -> void:
    _reset_transport()
    hosting = false
    connected = false
    client_peer_id = 0
    _reset_match_state()
    practice_hp = MAX_HP
    practice_magazine = MAGAZINE_SIZE
    practice_reserve = START_RESERVE
    practice_last_fire_ms = 0
    practice_reload_until_ms = 0
    practice_medkit_ready_ms = 0
    _set_status("LAN: OFFLINE")
    _emit_local_state()

func request_fire() -> bool:
    if hosting:
        return _server_action("fire", 1)
    if connected:
        _rpc_request_action.rpc_id(1, "fire")
        return true
    return _practice_action("fire")

func request_reload() -> bool:
    if hosting:
        return _server_action("reload", 1)
    if connected:
        _rpc_request_action.rpc_id(1, "reload")
        return true
    return _practice_action("reload")

func request_medkit() -> bool:
    if hosting:
        return _server_action("heal", 1)
    if connected:
        _rpc_request_action.rpc_id(1, "heal")
        return true
    return _practice_action("heal")

func _process(delta: float) -> void:
    var now := Time.get_ticks_msec()

    if hosting:
        var changed := _finish_server_reloads(now)
        state_clock += delta
        if connected and (changed or state_clock >= STATE_INTERVAL):
            state_clock = 0.0
            _broadcast_state()
        elif not connected and (changed or state_clock >= STATE_INTERVAL):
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
    multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
    peer = null
    hosting = false
    connected = false
    client_peer_id = 0
    state_clock = 0.0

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
    state_clock = 0.0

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
    _set_status("LAN: PLAYER CONNECTED")
    _broadcast_state()

func _on_peer_disconnected(id: int) -> void:
    if hosting and id == client_peer_id:
        connected = false
        client_peer_id = 0
        client_hp = MAX_HP
        client_magazine = MAGAZINE_SIZE
        client_reserve = START_RESERVE
        client_reload_until_ms = 0
        _set_status("HOST: PLAYER LEFT")
        _emit_local_state()

func _on_connected_to_server() -> void:
    connected = true
    _set_status("LAN: CONNECTED")
    _rpc_request_snapshot.rpc_id(1)

func _on_connection_failed() -> void:
    _reset_transport()
    _set_status("LAN: CONNECTION FAILED")
    _emit_local_state()

func _on_server_disconnected() -> void:
    _reset_transport()
    _set_status("LAN: HOST DISCONNECTED")
    _emit_local_state()

@rpc("any_peer", "call_remote", "reliable")
func _rpc_request_snapshot() -> void:
    if not hosting:
        return
    var sender := multiplayer.get_remote_sender_id()
    if sender == client_peer_id and connected:
        _send_state_to_client()

@rpc("any_peer", "call_remote", "reliable")
func _rpc_request_action(action: String) -> void:
    if not hosting or not connected:
        return
    var sender := multiplayer.get_remote_sender_id()
    if sender != client_peer_id:
        return
    _server_action(action, sender)

@rpc("authority", "call_remote", "reliable")
func _rpc_receive_state(state: Dictionary) -> void:
    if hosting:
        return
    host_hp = clampi(int(state.get("host_hp", MAX_HP)), 0, MAX_HP)
    client_hp = clampi(int(state.get("client_hp", MAX_HP)), 0, MAX_HP)
    host_magazine = clampi(int(state.get("host_magazine", MAGAZINE_SIZE)), 0, MAGAZINE_SIZE)
    client_magazine = clampi(int(state.get("client_magazine", MAGAZINE_SIZE)), 0, MAGAZINE_SIZE)
    host_reserve = clampi(int(state.get("host_reserve", START_RESERVE)), 0, 999)
    client_reserve = clampi(int(state.get("client_reserve", START_RESERVE)), 0, 999)
    host_reload_until_ms = Time.get_ticks_msec() + int(float(state.get("host_reload_seconds", 0.0)) * 1000.0)
    client_reload_until_ms = Time.get_ticks_msec() + int(float(state.get("client_reload_seconds", 0.0)) * 1000.0)
    host_medkit_ready_ms = Time.get_ticks_msec() + int(float(state.get("host_medkit_seconds", 0.0)) * 1000.0)
    client_medkit_ready_ms = Time.get_ticks_msec() + int(float(state.get("client_medkit_seconds", 0.0)) * 1000.0)
    connected = true
    _emit_local_state()

func _server_action(action: String, actor_id: int) -> bool:
    if not hosting:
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
                if actor_id != client_peer_id or client_magazine <= 0 or client_reload_until_ms > now:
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
                if actor_id != client_peer_id or client_reload_until_ms > now or client_magazine >= MAGAZINE_SIZE or client_reserve <= 0:
                    return false
                client_reload_until_ms = now + RELOAD_DURATION_MS

        "heal":
            if actor_is_host:
                if host_hp >= MAX_HP or host_medkit_ready_ms > now:
                    return false
                host_hp = mini(MAX_HP, host_hp + MEDKIT_AMOUNT)
                host_medkit_ready_ms = now + MEDKIT_COOLDOWN_MS
            else:
                if actor_id != client_peer_id or client_hp >= MAX_HP or client_medkit_ready_ms > now:
                    return false
                client_hp = mini(MAX_HP, client_hp + MEDKIT_AMOUNT)
                client_medkit_ready_ms = now + MEDKIT_COOLDOWN_MS

        _:
            return false

    _broadcast_state()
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

func _broadcast_state() -> void:
    _emit_local_state()
    if connected and client_peer_id > 0:
        _send_state_to_client()

func _send_state_to_client() -> void:
    var now := Time.get_ticks_msec()
    var state := {
        "host_hp": host_hp,
        "client_hp": client_hp,
        "host_magazine": host_magazine,
        "client_magazine": client_magazine,
        "host_reserve": host_reserve,
        "client_reserve": client_reserve,
        "host_reload_seconds": maxf(0.0, float(host_reload_until_ms - now) / 1000.0),
        "client_reload_seconds": maxf(0.0, float(client_reload_until_ms - now) / 1000.0),
        "host_medkit_seconds": maxf(0.0, float(host_medkit_ready_ms - now) / 1000.0),
        "client_medkit_seconds": maxf(0.0, float(client_medkit_ready_ms - now) / 1000.0)
    }
    _rpc_receive_state.rpc_id(client_peer_id, state)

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
