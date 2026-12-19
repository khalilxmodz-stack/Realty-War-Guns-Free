extends Node3D

const ARENA_COLLISION_LAYER := 2
const DEFAULT_CAMERA_PITCH := -4.3

var host_avatar: CharacterBody3D
var client_avatar: CharacterBody3D
var practice_avatar: CharacterBody3D
var practice_target: CharacterBody3D
var aim_camera: Camera3D
var shot_ray: RayCast3D
var world_environment: WorldEnvironment
var ar_camera_feed_id := -1
var active_camera_slot := ""
var zoom_enabled := false
var camera_yaw := 0.0
var camera_pitch := deg_to_rad(DEFAULT_CAMERA_PITCH)
var online_orientations_ready := false

func _ready() -> void:
    _build_environment()
    host_avatar = _build_avatar("host", Color("258ca5"))
    client_avatar = _build_avatar("client", Color("b56f43"))
    practice_avatar = _build_avatar("practice_player", Color("258ca5"))
    practice_target = _build_avatar("practice_target", Color("bd9850"))
    practice_target.position = Vector3(0.0, 0.0, -5.0)
    practice_target.rotation.y = PI
    _attach_camera(practice_avatar, "practice_player")
    shot_ray = RayCast3D.new()
    shot_ray.name = "AuthoritativeShotRay"
    shot_ray.enabled = true
    shot_ray.collision_mask = ARENA_COLLISION_LAYER
    shot_ray.collide_with_areas = true
    shot_ray.collide_with_bodies = true
    shot_ray.hit_from_inside = false
    shot_ray.target_position = Vector3(0.0, 0.0, -80.0)
    add_child(shot_ray)
    _apply_zoom()

func _build_environment() -> void:
    world_environment = WorldEnvironment.new()
    var environment := Environment.new()
    environment.background_mode = Environment.BG_COLOR
    environment.background_color = Color("111b26")
    environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    environment.ambient_light_color = Color("9bb9ce")
    environment.ambient_light_energy = 0.55
    world_environment.environment = environment
    add_child(world_environment)

    var sun := DirectionalLight3D.new()
    sun.rotation_degrees = Vector3(-52.0, -32.0, 0.0)
    sun.light_energy = 1.25
    sun.shadow_enabled = true
    add_child(sun)

    # AR mode deliberately has no artificial floor, walls or fixed arena map.
    # The live rear-camera image is rendered by Environment.BG_CAMERA_FEED.

func set_ar_camera_feed_id(feed_id: int) -> void:
    ar_camera_feed_id = feed_id
    if not is_instance_valid(world_environment) or world_environment.environment == null:
        return
    world_environment.environment.background_camera_feed_id = feed_id
    world_environment.environment.background_mode = Environment.BG_CAMERA_FEED

func set_ar_range_profile(profile: String) -> void:
    var outdoor := profile.to_upper() == "OUTDOOR"
    var distance := 11.0 if outdoor else 5.0
    if is_instance_valid(practice_target):
        practice_target.position = Vector3(0.0, 0.0, -distance)
        practice_target.rotation.y = PI

func apply_gyro_aim(rotation_rate: Vector3, delta: float) -> void:
    if not is_instance_valid(aim_camera) or delta <= 0.0:
        return
    camera_yaw = wrapf(camera_yaw - rotation_rate.y * delta, -PI, PI)
    camera_pitch = clampf(camera_pitch + rotation_rate.x * delta, deg_to_rad(-48.0), deg_to_rad(42.0))
    aim_camera.rotation = Vector3(camera_pitch, camera_yaw, 0.0)

func _add_arena_box(box_name: String, at: Vector3, dimensions: Vector3, color: Color) -> void:
    var body := StaticBody3D.new()
    body.name = box_name + "Collision"
    body.collision_layer = ARENA_COLLISION_LAYER
    body.collision_mask = 0
    body.position = at
    add_child(body)

    var collision := CollisionShape3D.new()
    var shape := BoxShape3D.new()
    shape.size = dimensions
    collision.shape = shape
    body.add_child(collision)

    var visual := MeshInstance3D.new()
    visual.name = box_name
    var mesh := BoxMesh.new()
    mesh.size = dimensions
    visual.mesh = mesh
    visual.material_override = _material(color, 0.0)
    visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    body.add_child(visual)

func _build_avatar(slot: String, suit_color: Color) -> CharacterBody3D:
    var avatar := CharacterBody3D.new()
    avatar.name = "Player_" + slot
    avatar.collision_layer = 1
    avatar.collision_mask = 1
    avatar.set_meta("player_slot", slot)
    add_child(avatar)

    var body_collision := CollisionShape3D.new()
    var body_capsule := CapsuleShape3D.new()
    body_capsule.radius = 0.34
    body_capsule.height = 1.82
    body_collision.shape = body_capsule
    body_collision.position = Vector3(0.0, 0.91, 0.0)
    avatar.add_child(body_collision)

    _add_capsule_mesh(avatar, "Torso", Vector3(0.0, 1.08, 0.0), 0.32, 0.86, suit_color)
    _add_box_mesh(avatar, "ChestArmor", Vector3(0.0, 1.16, -0.015), Vector3(0.52, 0.46, 0.16), suit_color.lightened(0.18))
    _add_sphere_mesh(avatar, "Head", Vector3(0.0, 1.77, 0.0), 0.205, Color("d4b69a"))
    _add_capsule_mesh(avatar, "LeftArm", Vector3(-0.40, 1.10, 0.0), 0.12, 0.76, suit_color.darkened(0.16), Vector3(0.0, 0.0, -12.0))
    _add_capsule_mesh(avatar, "RightArm", Vector3(0.40, 1.10, 0.0), 0.12, 0.76, suit_color.darkened(0.16), Vector3(0.0, 0.0, 12.0))
    _add_capsule_mesh(avatar, "LeftLeg", Vector3(-0.15, 0.42, 0.0), 0.14, 0.76, Color("202a34"))
    _add_capsule_mesh(avatar, "RightLeg", Vector3(0.15, 0.42, 0.0), 0.14, 0.76, Color("202a34"))

    _add_hitbox(avatar, slot, "body", Vector3(0.0, 1.13, 0.0), _make_capsule_shape(0.34, 0.80))
    var head_shape := SphereShape3D.new()
    head_shape.radius = 0.22
    _add_hitbox(avatar, slot, "head", Vector3(0.0, 1.77, 0.0), head_shape)
    return avatar

func _make_capsule_shape(radius_value: float, height_value: float) -> CapsuleShape3D:
    var shape := CapsuleShape3D.new()
    shape.radius = radius_value
    shape.height = height_value
    return shape

func _add_hitbox(avatar: CharacterBody3D, slot: String, zone: String, at: Vector3, shape: Shape3D) -> void:
    var hitbox := Area3D.new()
    hitbox.name = "Hitbox_" + zone.capitalize()
    hitbox.collision_layer = ARENA_COLLISION_LAYER
    hitbox.collision_mask = 0
    hitbox.monitoring = false
    hitbox.monitorable = true
    hitbox.position = at
    hitbox.set_meta("player_slot", slot)
    hitbox.set_meta("zone", zone)
    avatar.add_child(hitbox)

    var collision := CollisionShape3D.new()
    collision.shape = shape
    hitbox.add_child(collision)

func _add_capsule_mesh(parent: Node3D, mesh_name: String, at: Vector3, radius_value: float, height_value: float, color: Color, rotation_value: Vector3 = Vector3.ZERO) -> void:
    var item := MeshInstance3D.new()
    item.name = mesh_name
    var mesh := CapsuleMesh.new()
    mesh.radius = radius_value
    mesh.height = height_value
    item.mesh = mesh
    item.position = at
    item.rotation_degrees = rotation_value
    item.material_override = _material(color, 0.0)
    item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    parent.add_child(item)

func _add_box_mesh(parent: Node3D, mesh_name: String, at: Vector3, dimensions: Vector3, color: Color) -> void:
    var item := MeshInstance3D.new()
    item.name = mesh_name
    var mesh := BoxMesh.new()
    mesh.size = dimensions
    item.mesh = mesh
    item.position = at
    item.material_override = _material(color, 0.0)
    item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    parent.add_child(item)

func _add_sphere_mesh(parent: Node3D, mesh_name: String, at: Vector3, radius_value: float, color: Color) -> void:
    var item := MeshInstance3D.new()
    item.name = mesh_name
    var mesh := SphereMesh.new()
    mesh.radius = radius_value
    mesh.height = radius_value * 2.0
    item.mesh = mesh
    item.position = at
    item.material_override = _material(color, 0.0)
    item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    parent.add_child(item)

func _material(color: Color, metallic_value: float) -> StandardMaterial3D:
    var result := StandardMaterial3D.new()
    result.albedo_color = color
    result.metallic = metallic_value
    result.roughness = 0.76
    return result

func _attach_camera(avatar: CharacterBody3D, slot: String) -> void:
    if not is_instance_valid(avatar):
        return
    if aim_camera == null:
        aim_camera = Camera3D.new()
        aim_camera.name = "FirstPersonAimCamera"
        aim_camera.fov = 72.0
    elif aim_camera.get_parent() != null:
        aim_camera.get_parent().remove_child(aim_camera)

    avatar.add_child(aim_camera)
    aim_camera.position = Vector3(0.0, 1.62, 0.0)
    camera_pitch = deg_to_rad(DEFAULT_CAMERA_PITCH)
    camera_yaw = 0.0
    aim_camera.rotation = Vector3(camera_pitch, camera_yaw, 0.0)
    aim_camera.current = true
    active_camera_slot = slot
    _apply_zoom()

func sync_match_state(host_position: Vector2, client_position: Vector2, practice_position: Vector2, online: bool, local_is_host: bool) -> void:
    if not is_instance_valid(host_avatar) or not is_instance_valid(client_avatar) or not is_instance_valid(practice_avatar) or not is_instance_valid(practice_target):
        return

    host_avatar.visible = online
    client_avatar.visible = online
    practice_avatar.visible = not online
    practice_target.visible = not online

    if online:
        host_avatar.position = Vector3(host_position.x, 0.0, host_position.y)
        client_avatar.position = Vector3(client_position.x, 0.0, client_position.y)
        if not online_orientations_ready:
            _face_avatar_towards(host_avatar, client_avatar)
            _face_avatar_towards(client_avatar, host_avatar)
            online_orientations_ready = true
        var local_slot := "host" if local_is_host else "client"
        var local_avatar := host_avatar if local_is_host else client_avatar
        if active_camera_slot != local_slot or aim_camera == null or aim_camera.get_parent() != local_avatar:
            _attach_camera(local_avatar, local_slot)
    else:
        online_orientations_ready = false
        practice_avatar.position = Vector3(practice_position.x, 0.0, practice_position.y)
        practice_avatar.rotation.y = 0.0
        if active_camera_slot != "practice_player" or aim_camera == null or aim_camera.get_parent() != practice_avatar:
            _attach_camera(practice_avatar, "practice_player")

func _face_avatar_towards(avatar: CharacterBody3D, target: CharacterBody3D) -> void:
    var direction := (target.global_position - avatar.global_position).normalized()
    if direction.length_squared() > 0.001:
        avatar.rotation.y = atan2(-direction.x, -direction.z)

func rotate_aim(screen_delta: Vector2) -> void:
    if aim_camera == null:
        return
    camera_yaw = wrapf(camera_yaw - screen_delta.x * 0.0028, -PI, PI)
    camera_pitch = clampf(camera_pitch - screen_delta.y * 0.0028, deg_to_rad(-48.0), deg_to_rad(42.0))
    aim_camera.rotation = Vector3(camera_pitch, camera_yaw, 0.0)

func get_aim_direction() -> Vector3:
    if aim_camera == null:
        return Vector3(0.0, 0.0, -1.0)
    return (-aim_camera.global_transform.basis.z).normalized()

func movement_to_world(input_direction: Vector2) -> Vector2:
    if aim_camera == null:
        return input_direction.limit_length(1.0)
    var forward := -aim_camera.global_transform.basis.z
    forward.y = 0.0
    forward = forward.normalized()
    var right := aim_camera.global_transform.basis.x
    right.y = 0.0
    right = right.normalized()
    var world_direction := right * input_direction.x + forward * -input_direction.y
    return Vector2(world_direction.x, world_direction.z).limit_length(1.0)

func set_zoom_enabled(enabled: bool) -> void:
    zoom_enabled = enabled
    _apply_zoom()

func _apply_zoom() -> void:
    if aim_camera != null:
        aim_camera.fov = 42.0 if zoom_enabled else 72.0

func _get_avatar(slot: String) -> CharacterBody3D:
    match slot:
        "host":
            return host_avatar
        "client":
            return client_avatar
        "practice_player":
            return practice_avatar
        "practice_target":
            return practice_target
    return null

func raycast_player(shooter_slot: String, target_slot: String, aim_direction: Vector3) -> Dictionary:
    var shooter := _get_avatar(shooter_slot)
    var target := _get_avatar(target_slot)
    if shooter == null or target == null or not is_instance_valid(shooter) or not is_instance_valid(target):
        return {"hit": false, "zone": "", "distance": 0.0}
    if aim_direction.length_squared() < 0.25:
        return {"hit": false, "zone": "", "distance": 0.0}

    if not is_instance_valid(shot_ray):
        return {"hit": false, "zone": "", "distance": 0.0}

    var ray_direction := aim_direction.normalized()
    var ray_origin := shooter.global_position + Vector3(0.0, 1.62, 0.0)
    shot_ray.global_transform = Transform3D(Basis.looking_at(ray_direction, Vector3.UP), ray_origin)
    shot_ray.target_position = Vector3(0.0, 0.0, -80.0)
    shot_ray.clear_exceptions()
    shot_ray.add_exception(shooter)
    for area_node in shooter.find_children("*", "Area3D", true, false):
        var own_hitbox := area_node as Area3D
        if own_hitbox != null:
            shot_ray.add_exception(own_hitbox)

    # Force an immediate refresh because fire requests can arrive between physics ticks.
    shot_ray.force_raycast_update()
    if not shot_ray.is_colliding():
        return {"hit": false, "zone": "", "distance": 0.0}

    var collider: Object = shot_ray.get_collider()
    if collider is Area3D:
        var hitbox := collider as Area3D
        if str(hitbox.get_meta("player_slot", "")) == target_slot:
            return {
                "hit": true,
                "zone": str(hitbox.get_meta("zone", "body")),
                "distance": float(ray_origin.distance_to(shot_ray.get_collision_point()))
            }
    return {"hit": false, "zone": "", "distance": 0.0}
