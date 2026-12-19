extends Control

var weapon_viewport: SubViewport
var rifle_root: Node3D
var sway_clock := 0.0
var imported_model_loaded := false
const DEFAULT_WEAPON_POSITION := Vector3(-0.28, -0.48, -0.48)
const DEFAULT_WEAPON_ROTATION := Vector3(-2.0, 0.0, 0.0)
const DEFAULT_WEAPON_SCALE := 1.0
var weapon_base_position: Vector3 = DEFAULT_WEAPON_POSITION
var weapon_base_rotation: Vector3 = DEFAULT_WEAPON_ROTATION
var weapon_scale := DEFAULT_WEAPON_SCALE
const WEAPON_CONFIG_PATH := "user://weapon_view.cfg"

func _ready() -> void:
    mouse_filter = Control.MOUSE_FILTER_IGNORE
    clip_contents = true
    _load_weapon_settings()
    _build_first_person_weapon()

func _build_first_person_weapon() -> void:
    weapon_viewport = SubViewport.new()
    weapon_viewport.name = "FirstPersonWeaponViewport"
    weapon_viewport.size = Vector2i(720, 480)
    weapon_viewport.transparent_bg = true
    weapon_viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
    weapon_viewport.world_3d = World3D.new()

    var container := SubViewportContainer.new()
    container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    container.stretch = true
    container.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(container)
    container.add_child(weapon_viewport)

    var world := Node3D.new()
    world.name = "ViewModelWorld"
    weapon_viewport.add_child(world)

    var camera := Camera3D.new()
    camera.name = "ViewModelCamera"
    camera.position = Vector3(0.0, 0.0, 4.6)
    camera.fov = 48.0
    world.add_child(camera)
    camera.look_at(Vector3(0.0, -0.12, -1.0))

    var key_light := DirectionalLight3D.new()
    key_light.rotation_degrees = Vector3(-35.0, -25.0, 0.0)
    key_light.light_energy = 1.25
    world.add_child(key_light)

    var fill := OmniLight3D.new()
    fill.position = Vector3(1.4, 1.1, 2.0)
    fill.light_color = Color("a8c5d4")
    fill.light_energy = 0.75
    fill.omni_range = 5.0
    world.add_child(fill)

    rifle_root = Node3D.new()
    rifle_root.name = "FirstPersonRifleAndArms"
    rifle_root.position = weapon_base_position
    rifle_root.rotation_degrees = weapon_base_rotation
    rifle_root.scale = Vector3.ONE * weapon_scale
    world.add_child(rifle_root)

    _build_rifle()

func _build_rifle() -> void:
    # Prefer the user's imported, fully textured XM8 glTF model.
    var imported_scene := load("res://models/scene.gltf") as PackedScene
    if imported_scene != null:
        var model_instance := imported_scene.instantiate() as Node3D
        if model_instance != null:
            model_instance.name = "TexturedXM8FortuneStar"
            model_instance.scale = Vector3.ONE * 0.082
            # The glTF's long axis points toward +Z after its source transform.
            # Rotate 180 degrees so the barrel points forward, away from the player.
            model_instance.rotation_degrees = Vector3(2.0, 180.0, -2.0)
            model_instance.position = Vector3(-0.16, 0.10, -0.18)
            rifle_root.add_child(model_instance)

            for mesh_node in model_instance.find_children("*", "MeshInstance3D", true, false):
                var mesh_instance := mesh_node as MeshInstance3D
                if mesh_instance != null:
                    mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

            imported_model_loaded = true
            return

    push_warning("Could not load res://models/scene.gltf; using the low-poly fallback rifle.")
    _build_fallback_rifle()

func _build_fallback_rifle() -> void:
    # The weapon points away from the camera along -Z, as a first-person view model.
    _box("Upper receiver", Vector3(0.0, 0.02, -0.08), Vector3(0.48, 0.34, 1.20), Color("29343b"))
    _box("Lower receiver", Vector3(0.0, -0.22, 0.12), Vector3(0.43, 0.22, 0.72), Color("1b252c"))
    _box("Receiver bevel", Vector3(0.0, -0.03, 0.12), Vector3(0.51, 0.08, 0.58), Color("52616a"))
    _box("Stock", Vector3(0.0, -0.01, 0.72), Vector3(0.40, 0.32, 0.62), Color("202a30"))
    _box("Stock cheek rest", Vector3(0.0, 0.18, 0.72), Vector3(0.37, 0.12, 0.48), Color("3c4a52"))
    _box("Shoulder pad", Vector3(0.0, -0.02, 1.04), Vector3(0.43, 0.36, 0.12), Color("11191e"))

    _box("Handguard", Vector3(0.0, 0.02, -0.76), Vector3(0.43, 0.34, 0.78), Color("303d45"))
    _box("Handguard top rail", Vector3(0.0, 0.25, -0.68), Vector3(0.32, 0.075, 0.92), Color("65747c"))
    _cylinder("Long barrel", Vector3(0.0, 0.01, -1.34), 0.075, 0.075, 0.88, Color("151e24"))
    _cylinder("Muzzle ring", Vector3(0.0, 0.01, -1.80), 0.12, 0.12, 0.13, Color("687780"))
    _cylinder("Muzzle opening", Vector3(0.0, 0.01, -1.88), 0.085, 0.085, 0.035, Color("090e12"))

    _box("Magazine", Vector3(0.0, -0.49, -0.02), Vector3(0.27, 0.55, 0.34), Color("131b20"))
    _box("Magazine base", Vector3(0.0, -0.78, -0.02), Vector3(0.31, 0.08, 0.38), Color("65727a"))
    _box("Pistol grip", Vector3(0.0, -0.48, 0.36), Vector3(0.25, 0.51, 0.30), Color("182127"))
    _box("Trigger guard", Vector3(0.0, -0.34, -0.04), Vector3(0.30, 0.08, 0.28), Color("7a8b94"))

    _box("Optic base", Vector3(0.0, 0.27, -0.16), Vector3(0.32, 0.10, 0.34), Color("10191f"))
    _cylinder("Optic body", Vector3(0.0, 0.47, -0.16), 0.14, 0.14, 0.32, Color("263943"))
    _cylinder("Optic lens", Vector3(0.0, 0.47, -0.345), 0.105, 0.105, 0.025, Color("426b79", 0.65), Color("37eaff", 0.7))
    _box("Optic side mount", Vector3(0.18, 0.40, -0.16), Vector3(0.08, 0.10, 0.28), Color("73828a"))

    # Low-poly top and side details give the rifle depth without expensive textures.
    for i in range(5):
        _box("Rail notch %d" % i, Vector3(0.0, 0.32, -0.98 + i * 0.15), Vector3(0.36, 0.06, 0.055), Color("8b989e"))
    for i in range(4):
        _box("Handguard vent %d" % i, Vector3(0.225, 0.0, -1.05 + i * 0.17), Vector3(0.025, 0.12, 0.09), Color("11191e"))
    _box("Left receiver panel", Vector3(-0.25, 0.0, 0.06), Vector3(0.035, 0.20, 0.48), Color("64727a"))
    _box("Right receiver panel", Vector3(0.25, 0.0, 0.06), Vector3(0.035, 0.20, 0.48), Color("64727a"))

func _material(color: Color, emission: Color = Color.BLACK) -> StandardMaterial3D:
    var material := StandardMaterial3D.new()
    material.albedo_color = color
    material.metallic = 0.42
    material.roughness = 0.48
    if emission != Color.BLACK:
        material.emission_enabled = true
        material.emission = emission
        material.emission_energy_multiplier = 1.15
    return material

func _box(part_name: String, at: Vector3, dimensions: Vector3, color: Color, rotation: Vector3 = Vector3.ZERO) -> void:
    var item := MeshInstance3D.new()
    item.name = part_name
    var mesh := BoxMesh.new()
    mesh.size = dimensions
    item.mesh = mesh
    item.position = at
    item.rotation_degrees = rotation
    item.material_override = _material(color)
    item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    rifle_root.add_child(item)

func _cylinder(part_name: String, at: Vector3, top_radius: float, bottom_radius: float, height: float, color: Color, emission: Color = Color.BLACK) -> void:
    var item := MeshInstance3D.new()
    item.name = part_name
    var mesh := CylinderMesh.new()
    mesh.top_radius = top_radius
    mesh.bottom_radius = bottom_radius
    mesh.height = height
    mesh.radial_segments = 20
    item.mesh = mesh
    item.position = at
    item.rotation_degrees = Vector3(90.0, 0.0, 0.0)
    item.material_override = _material(color, emission)
    item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    rifle_root.add_child(item)

func _process(delta: float) -> void:
    if rifle_root == null:
        return
    sway_clock += delta
    if sway_clock < 1.0 / 30.0:
        return
    sway_clock = fmod(sway_clock, 1.0 / 30.0)
    rifle_root.position.y = weapon_base_position.y + sin(Time.get_ticks_msec() * 0.0018) * 0.012

func get_weapon_settings() -> Dictionary:
    return {
        "position": weapon_base_position,
        "rotation": weapon_base_rotation,
        "scale": weapon_scale
    }

func set_weapon_transform(position_value: Vector3, rotation_value: Vector3, scale_value: float) -> void:
    weapon_base_position = position_value
    weapon_base_rotation = rotation_value
    weapon_scale = clampf(scale_value, 0.45, 2.5)
    _apply_weapon_transform()

func _apply_weapon_transform() -> void:
    if rifle_root == null:
        return
    rifle_root.position = weapon_base_position
    rifle_root.rotation_degrees = weapon_base_rotation
    rifle_root.scale = Vector3.ONE * weapon_scale

func save_weapon_settings() -> bool:
    var config := ConfigFile.new()
    config.set_value("weapon", "position", weapon_base_position)
    config.set_value("weapon", "rotation", weapon_base_rotation)
    config.set_value("weapon", "scale", weapon_scale)
    var error := config.save(WEAPON_CONFIG_PATH)
    if error != OK:
        push_warning("Could not save weapon settings: " + str(error))
        return false
    return true

func reset_weapon_settings() -> void:
    set_weapon_transform(DEFAULT_WEAPON_POSITION, DEFAULT_WEAPON_ROTATION, DEFAULT_WEAPON_SCALE)
    save_weapon_settings()

func _load_weapon_settings() -> void:
    var config := ConfigFile.new()
    if config.load(WEAPON_CONFIG_PATH) != OK:
        return
    var loaded_position: Vector3 = config.get_value("weapon", "position", DEFAULT_WEAPON_POSITION)
    var loaded_rotation: Vector3 = config.get_value("weapon", "rotation", DEFAULT_WEAPON_ROTATION)
    var loaded_scale := float(config.get_value("weapon", "scale", DEFAULT_WEAPON_SCALE))
    weapon_base_position = loaded_position
    weapon_base_rotation = loaded_rotation
    weapon_scale = clampf(loaded_scale, 0.45, 2.5)

func play_recoil() -> void:
    if rifle_root == null:
        return
    var tween := create_tween()
    tween.tween_property(rifle_root, "position:z", weapon_base_position.z - 0.16, 0.045)
    tween.tween_property(rifle_root, "position:z", weapon_base_position.z, 0.13)
    tween.parallel().tween_property(rifle_root, "rotation_degrees:x", weapon_base_rotation.x - 6.0, 0.045)
    tween.tween_property(rifle_root, "rotation_degrees:x", weapon_base_rotation.x, 0.13)

func play_reload() -> void:
    if rifle_root == null:
        return
    var tween := create_tween()
    tween.tween_property(rifle_root, "rotation_degrees:z", weapon_base_rotation.z + 9.0, 0.18)
    tween.tween_interval(0.32)
    tween.tween_property(rifle_root, "rotation_degrees:z", weapon_base_rotation.z, 0.22)
