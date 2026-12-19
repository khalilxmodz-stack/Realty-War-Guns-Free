extends Node

signal status_updated(message: String)
signal health_updated(local_hp: int, enemy_hp: int, online: bool)
signal ammo_updated(magazine: int, reserve: int, reloading: bool, reload_seconds: float)
signal medkit_updated(ready: bool, cooldown_seconds: float)
signal grenade_updated(ready: bool, cooldown_seconds: float)
signal action_confirmed(action: String, accepted: bool)
signal shot_feedback(hit: bool, zone: String, damage: int)
signal grenade_launched(origin: Vector2, landing: Vector2, flight_seconds: float, is_local_thrower: bool)
signal grenade_exploded(landing: Vector2, damage: int, enemy_hit: bool)

const PORT := 47777
const MAX_CLIENTS := 1
# Leave max_channels at Godot's default (0): in Godot 4.7.2 an explicit
# positive create_server channel count can be passed into ENet's bandwidth slot.
# Default channel 0 separates reliable, unreliable and unreliable_ordered streams.
const ENET_CHANNELS := 0
const MOVE_CHANNEL := 2
const MAX_HP := 100
const MAGAZINE_SIZE := 30
const START_RESERVE := 120
const DAMAGE_PER_HIT := 12
const FIRE_COOLDOWN_MS := 110
const RELOAD_DURATION_MS := 1250
const MEDKIT_AMOUNT := 35
const MEDKIT_COOLDOWN_MS := 12000
const GRENADE_COOLDOWN_MS := 8000
const GRENADE_FLIGHT_MS := 1150
const GRENADE_RADIUS := 2.4
const GRENADE_DAMAGE := 55
const GRENADE_RANGE := 8.0
const PLAYER_MOVE_SPEED := 4.2
const POSITION_SCALE := 1000.0
const STATE_INTERVAL := 0.05
const MOVE_KEEPALIVE_INTERVAL := 0.10
const CONNECT_TIMEOUT_MS := 12000

var peer: ENetMultiplayerPeer
var hosting := false
var connected := false
var client_peer_id := 0
var status := "LAN: OFFLINE"
var combat_world: Node3D
var state_clock := 0.0
var snapshot_sequence := 0
var last_snapshot_sequence := -1
var next_request_id := 0
var last_client_request_id := 0
var connect_started_ms := 0
var last_state_received_ms := 0
var move_send_clock := 0.0
var move_input_dirty := false
var move_sequence := 0
var last_remote_move_sequence := 0
var local_move_direction := Vector2.ZERO
var host_move_direction := Vector2.ZERO
var remote_move_direction := Vector2.ZERO
var practice_move_direction := Vector2.ZERO
var host_position := Vector2(-3.0, 0.0)
var client_position := Vector2(3.0, 0.0)
var practice_position := Vector2.ZERO
var pending_grenades: Array[Dictionary] = []

# Host-authoritative combat state.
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
var host_grenade_ready_ms := 0
var client_grenade_ready_ms := 0

# Offline practice state.
var practice_hp := MAX_HP
var practice_target_hp := MAX_HP
var practice_magazine := MAGAZINE_SIZE
var practice_reserve := START_RESERVE
var practice_last_fire_ms := 0
var practice_reload_until_ms := 0
var practice_medkit_ready_ms := 0
var practice_grenade_ready_ms := 0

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

func set_combat_world(world: Node3D) -> void:
    combat_world = world

func request_fire(aim_direction: Vector3 = Vector3.ZERO) -> bool:
    return _request_action("fire", 0.0, aim_direction)

func request_reload() -> bool:
    return _request_action("reload")

func request_medkit() -> bool:
    return _request_action("heal")

func request_grenade(aim_bias: float = 0.0) -> bool:
    return _request_action("grenade", clampf(aim_bias, -1.0, 1.0))

func request_move(direction: Vector2) -> void:
    var safe_direction := direction.limit_length(1.0)
    if hosting:
        host_move_direction = safe_direction
    elif connected:
        if not local_move_direction.is_equal_approx(safe_direction):
            local_move_direction = safe_direction
            move_input_dirty = true
    else:
        practice_move_direction = safe_direction

func get_local_player_position() -> Vector2:
    if hosting:
        return host_position
    if connected:
        return client_position
    return practice_position

func get_enemy_player_position() -> Vector2:
    if hosting:
        return client_position
    if connected:
        return host_position
    return Vector2.ZERO

func get_host_player_position() -> Vector2:
    return host_position

func get_client_player_position() -> Vector2:
    return client_position

func is_online_match() -> bool:
    return hosting or connected

func is_local_host() -> bool:
    return hosting

func _request_action(action: String, aim_bias: float = 0.0, aim_direction: Vector3 = Vector3.ZERO) -> bool:
    if hosting:
        var host_accepted := _server_action(action, 1, aim_bias, aim_direction)
        action_confirmed.emit(action, host_accepted)
        return host_accepted

    if connected:
        var now := Time.get_ticks_msec()
        if action == "fire" and (client_magazine <= 0 or client_reload_until_ms > now):
            action_confirmed.emit(action, false)
            return false
        next_request_id += 1
        _rpc_request_action.rpc_id(1, action, next_request_id, aim_bias, aim_direction)
        return true

    var practice_accepted := _practice_action(action, aim_direction)
    action_confirmed.emit(action, practice_accepted)
    return practice_accepted

func _process(delta: float) -> void:
    var now := Time.get_ticks_msec()

    if not hosting and not connected and connect_started_ms > 0 and now - connect_started_ms > CONNECT_TIMEOUT_MS:
        leave_game(false)
        _set_status("LAN: CONNECTION TIMED OUT")
        return

    if hosting:
        host_position = _clamp_arena_position(host_position + host_move_direction * PLAYER_MOVE_SPEED * delta)
        if connected:
            client_position = _clamp_arena_position(client_position + remote_move_direction * PLAYER_MOVE_SPEED * delta)
            _process_pending_grenades(now)
        var reload_changed := _finish_server_reloads(now)
        state_clock += delta
        if connected and (reload_changed or state_clock >= STATE_INTERVAL):
            state_clock = 0.0
            _emit_local_state()
            _send_state_snapshot()
        elif not connected and (reload_changed or state_clock >= STATE_INTERVAL):
            state_clock = 0.0
            _emit_local_state()
    elif connected:
        client_position = _clamp_arena_position(client_position + local_move_direction * PLAYER_MOVE_SPEED * delta)
        move_send_clock += delta
        if move_input_dirty or (local_move_direction.length_squared() > 0.001 and move_send_clock >= MOVE_KEEPALIVE_INTERVAL):
            move_sequence += 1
            _rpc_submit_move_input.rpc_id(1, move_sequence, local_move_direction)
            move_input_dirty = false
            move_send_clock = 0.0
    else:
        practice_position = _clamp_arena_position(practice_position + practice_move_direction * PLAYER_MOVE_SPEED * delta)
        if practice_reload_until_ms > 0 and now >= practice_reload_until_ms:
            _finish_practice_reload()
            _emit_local_state()
        _process_practice_grenades(now)

func _clamp_arena_position(value: Vector2) -> Vector2:
    return Vector2(clampf(value.x, -9.0, 9.0), clampf(value.y, -6.0, 6.0))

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
    move_send_clock = 0.0
    move_input_dirty = false
    move_sequence = 0
    last_remote_move_sequence = 0
    local_move_direction = Vector2.ZERO
    host_move_direction = Vector2.ZERO
    remote_move_direction = Vector2.ZERO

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
    host_grenade_ready_ms = 0
    client_grenade_ready_ms = 0
    host_position = Vector2(-3.0, 0.0)
    client_position = Vector2(3.0, 0.0)
    host_move_direction = Vector2.ZERO
    remote_move_direction = Vector2.ZERO
    pending_grenades.clear()

func _reset_practice_state() -> void:
    practice_hp = MAX_HP
    practice_target_hp = MAX_HP
    practice_magazine = MAGAZINE_SIZE
    practice_reserve = START_RESERVE
    practice_last_fire_ms = 0
    practice_reload_until_ms = 0
    practice_medkit_ready_ms = 0
    practice_grenade_ready_ms = 0
    practice_position = Vector2.ZERO
    practice_move_direction = Vector2.ZERO
    pending_grenades.clear()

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
    client_grenade_ready_ms = 0
    client_position = Vector2(3.0, 0.0)
    remote_move_direction = Vector2.ZERO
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
        client_grenade_ready_ms = 0
        client_position = Vector2(3.0, 0.0)
        remote_move_direction = Vector2.ZERO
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

@rpc("any_peer", "call_remote", "unreliable", 0)
func _rpc_submit_move_input(sequence: int, direction: Vector2) -> void:
    if not hosting or not connected:
        return
    var sender := multiplayer.get_remote_sender_id()
    if sender != client_peer_id or sequence <= last_remote_move_sequence:
        return
    last_remote_move_sequence = sequence
    remote_move_direction = direction.limit_length(1.0)

@rpc("any_peer", "call_remote", "reliable", 0)
func _rpc_request_action(action: String, request_id: int, aim_bias: float, aim_direction: Vector3) -> void:
    if not hosting or not connected:
        return
    var sender := multiplayer.get_remote_sender_id()
    if sender != client_peer_id or request_id <= 0:
        return
    if request_id <= last_client_request_id:
        _rpc_action_result.rpc_id(sender, request_id, action, false)
        return

    last_client_request_id = request_id
    var accepted := _server_action(action, sender, aim_bias, aim_direction)
    _rpc_action_result.rpc_id(sender, request_id, action, accepted)

@rpc("authority", "call_remote", "reliable", 0)
func _rpc_action_result(request_id: int, action: String, accepted: bool) -> void:
    if hosting or request_id <= 0:
        return
    action_confirmed.emit(action, accepted)

@rpc("authority", "call_remote", "reliable", 0)
func _rpc_shot_feedback(hit: bool, zone: String, damage: int) -> void:
    shot_feedback.emit(hit, zone, damage)

@rpc("authority", "call_remote", "unreliable_ordered", 0)
func _rpc_receive_state(snapshot: PackedInt32Array) -> void:
    if hosting or snapshot.size() != 17:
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
    host_position = _clamp_arena_position(Vector2(float(snapshot[11]) / POSITION_SCALE, float(snapshot[12]) / POSITION_SCALE))
    client_position = _clamp_arena_position(Vector2(float(snapshot[13]) / POSITION_SCALE, float(snapshot[14]) / POSITION_SCALE))
    host_grenade_ready_ms = now + maxi(0, snapshot[15])
    client_grenade_ready_ms = now + maxi(0, snapshot[16])
    _emit_local_state()

func _server_action(action: String, actor_id: int, aim_bias: float = 0.0, aim_direction: Vector3 = Vector3.ZERO) -> bool:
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
            else:
                if client_magazine <= 0 or client_reload_until_ms > now:
                    return false
                if client_last_fire_ms > 0 and now - client_last_fire_ms < FIRE_COOLDOWN_MS:
                    return false
                client_last_fire_ms = now
                client_magazine -= 1

            var shooter_slot := "host" if actor_is_host else "client"
            var target_slot := "client" if actor_is_host else "host"
            var hit := false
            var hit_zone := ""
            var hit_damage := 0
            if connected and is_instance_valid(combat_world):
                var hit_result: Dictionary = combat_world.call("raycast_player", shooter_slot, target_slot, aim_direction)
                hit = bool(hit_result.get("hit", false))
                hit_zone = str(hit_result.get("zone", ""))
                if hit:
                    hit_damage = 30 if hit_zone == "head" else DAMAGE_PER_HIT
                    if actor_is_host:
                        client_hp = maxi(0, client_hp - hit_damage)
                    else:
                        host_hp = maxi(0, host_hp - hit_damage)
            if actor_is_host:
                shot_feedback.emit(hit, hit_zone, hit_damage)
            elif connected:
                _rpc_shot_feedback.rpc_id(actor_id, hit, hit_zone, hit_damage)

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

        "grenade":
            if actor_is_host:
                if host_grenade_ready_ms > now:
                    return false
                host_grenade_ready_ms = now + GRENADE_COOLDOWN_MS
            else:
                if client_grenade_ready_ms > now:
                    return false
                client_grenade_ready_ms = now + GRENADE_COOLDOWN_MS
            _launch_server_grenade(actor_id, clampf(aim_bias, -1.0, 1.0), now)

        _:
            return false

    _emit_local_state()
    if connected:
        _send_state_snapshot()
    return true

func _launch_server_grenade(owner_id: int, aim_bias: float, now: int) -> void:
    var origin := host_position if owner_id == 1 else client_position
    var target := client_position if owner_id == 1 else host_position
    var direction := (target - origin).normalized()
    if direction.length_squared() < 0.001:
        direction = Vector2(0.0, -1.0)
    direction = direction.rotated(aim_bias * 0.42)
    var distance_to_target := origin.distance_to(target)
    var throw_distance := minf(GRENADE_RANGE, maxf(3.0, distance_to_target * 0.88))
    var landing := _clamp_arena_position(origin + direction * throw_distance)
    var flight_seconds := float(GRENADE_FLIGHT_MS) / 1000.0
    pending_grenades.append({
        "owner_id": owner_id,
        "landing": landing,
        "explode_at": now + GRENADE_FLIGHT_MS
    })
    _emit_grenade_launch(origin, landing, flight_seconds, owner_id)

func _emit_grenade_launch(origin: Vector2, landing: Vector2, flight_seconds: float, owner_id: int) -> void:
    var local_id := 1 if hosting else multiplayer.get_unique_id()
    grenade_launched.emit(origin, landing, flight_seconds, owner_id == local_id)
    if hosting and connected and client_peer_id > 0:
        _rpc_show_grenade.rpc_id(client_peer_id, origin, landing, flight_seconds, owner_id)

@rpc("authority", "call_remote", "reliable", 0)
func _rpc_show_grenade(origin: Vector2, landing: Vector2, flight_seconds: float, owner_id: int) -> void:
    grenade_launched.emit(origin, landing, flight_seconds, owner_id == multiplayer.get_unique_id())

func _process_pending_grenades(now: int) -> void:
    for index in range(pending_grenades.size() - 1, -1, -1):
        var pending: Dictionary = pending_grenades[index]
        if now < int(pending["explode_at"]):
            continue
        var owner_id := int(pending["owner_id"])
        var landing: Vector2 = pending["landing"]
        var enemy_position := client_position if owner_id == 1 else host_position
        var distance := enemy_position.distance_to(landing)
        var damage := 0
        if distance <= GRENADE_RADIUS:
            damage = maxi(15, roundi(float(GRENADE_DAMAGE) * (1.0 - distance / GRENADE_RADIUS)))
            if owner_id == 1:
                client_hp = maxi(0, client_hp - damage)
            else:
                host_hp = maxi(0, host_hp - damage)

        pending_grenades.remove_at(index)
        _emit_local_state()
        grenade_exploded.emit(landing, damage, damage > 0)
        if connected and client_peer_id > 0:
            _rpc_show_grenade_explosion.rpc_id(client_peer_id, landing, damage)
            _send_state_snapshot()

func _process_practice_grenades(now: int) -> void:
    for index in range(pending_grenades.size() - 1, -1, -1):
        var pending: Dictionary = pending_grenades[index]
        if int(pending["owner_id"]) != 0 or now < int(pending["explode_at"]):
            continue
        var landing: Vector2 = pending["landing"]
        pending_grenades.remove_at(index)
        grenade_exploded.emit(landing, 0, false)

@rpc("authority", "call_remote", "reliable", 0)
func _rpc_show_grenade_explosion(landing: Vector2, damage: int) -> void:
    grenade_exploded.emit(landing, damage, damage > 0)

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

func _practice_action(action: String, aim_direction: Vector3 = Vector3.ZERO) -> bool:
    var now := Time.get_ticks_msec()
    match action:
        "fire":
            if practice_magazine <= 0 or practice_reload_until_ms > now:
                return false
            if practice_last_fire_ms > 0 and now - practice_last_fire_ms < FIRE_COOLDOWN_MS:
                return false
            practice_last_fire_ms = now
            practice_magazine -= 1
            var practice_hit := false
            var practice_zone := ""
            var practice_damage := 0
            if is_instance_valid(combat_world):
                var practice_result: Dictionary = combat_world.call("raycast_player", "practice_player", "practice_target", aim_direction)
                practice_hit = bool(practice_result.get("hit", false))
                practice_zone = str(practice_result.get("zone", ""))
                if practice_hit:
                    practice_damage = 30 if practice_zone == "head" else DAMAGE_PER_HIT
                    practice_target_hp = maxi(0, practice_target_hp - practice_damage)
            shot_feedback.emit(practice_hit, practice_zone, practice_damage)

        "reload":
            if practice_reload_until_ms > now or practice_magazine >= MAGAZINE_SIZE or practice_reserve <= 0:
                return false
            practice_reload_until_ms = now + RELOAD_DURATION_MS

        "heal":
            if practice_hp >= MAX_HP or practice_medkit_ready_ms > now:
                return false
            practice_hp = mini(MAX_HP, practice_hp + MEDKIT_AMOUNT)
            practice_medkit_ready_ms = now + MEDKIT_COOLDOWN_MS

        "grenade":
            if practice_grenade_ready_ms > now:
                return false
            practice_grenade_ready_ms = now + GRENADE_COOLDOWN_MS
            var origin := practice_position
            var landing := _clamp_arena_position(origin + Vector2(0.0, -GRENADE_RANGE))
            pending_grenades.append({
                "owner_id": 0,
                "landing": landing,
                "explode_at": now + GRENADE_FLIGHT_MS
            })
            grenade_launched.emit(origin, landing, float(GRENADE_FLIGHT_MS) / 1000.0, true)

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
        maxi(0, client_medkit_ready_ms - now),
        roundi(host_position.x * POSITION_SCALE),
        roundi(host_position.y * POSITION_SCALE),
        roundi(client_position.x * POSITION_SCALE),
        roundi(client_position.y * POSITION_SCALE),
        maxi(0, host_grenade_ready_ms - now),
        maxi(0, client_grenade_ready_ms - now)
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
        var grenade_left := maxf(0.0, float(host_grenade_ready_ms - now) / 1000.0)
        grenade_updated.emit(grenade_left <= 0.0, grenade_left)
    elif connected:
        health_updated.emit(client_hp, host_hp, true)
        ammo_updated.emit(client_magazine, client_reserve, client_reload_until_ms > now,
            maxf(0.0, float(client_reload_until_ms - now) / 1000.0))
        var heal_left := maxf(0.0, float(client_medkit_ready_ms - now) / 1000.0)
        medkit_updated.emit(client_hp < MAX_HP and heal_left <= 0.0, heal_left)
        var grenade_left := maxf(0.0, float(client_grenade_ready_ms - now) / 1000.0)
        grenade_updated.emit(grenade_left <= 0.0, grenade_left)
    else:
        health_updated.emit(practice_hp, practice_target_hp, false)
        ammo_updated.emit(practice_magazine, practice_reserve, practice_reload_until_ms > now,
            maxf(0.0, float(practice_reload_until_ms - now) / 1000.0))
        var heal_left := maxf(0.0, float(practice_medkit_ready_ms - now) / 1000.0)
        medkit_updated.emit(practice_hp < MAX_HP and heal_left <= 0.0, heal_left)
        var grenade_left := maxf(0.0, float(practice_grenade_ready_ms - now) / 1000.0)
        grenade_updated.emit(grenade_left <= 0.0, grenade_left)

func _set_status(message: String) -> void:
    status = message
    status_updated.emit(status)

func _exit_tree() -> void:
    _reset_transport()
