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
    # Use the supplied MP5 model and its corrected texture directory.
    var imported_scene := load("res://models/mp5/scene.gltf") as PackedScene
    if imported_scene != null:
        var model_instance := imported_scene.instantiate() as Node3D
        if model_instance != null:
            model_instance.name = "TexturedMP5"
            model_instance.scale = Vector3.ONE * 0.014
            model_instance.rotation_degrees = Vector3(0.0, 90.0, 0.0)
            model_instance.position = Vector3(-0.04, 0.08, -0.42)
            rifle_root.add_child(model_instance)

            for mesh_node in model_instance.find_children("*", "MeshInstance3D", true, false):
                var mesh_instance := mesh_node as MeshInstance3D
                if mesh_instance != null:
                    mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

            imported_model_loaded = true
            return

    push_warning("Could not load res://models/mp5/scene.gltf; using the low-poly MP5 fallback.")
    _build_fallback_rifle()

func _build_fallback_rifle() -> void:
    _box("MP5 receiver", Vector3(0.0, 0.02, -0.12), Vector3(0.42, 0.34, 0.72), Color("303c44"))
    _box("MP5 upper rail", Vector3(0.0, 0.23, -0.16), Vector3(0.28, 0.07, 0.76), Color("66747b"))
    _box("MP5 handguard", Vector3(0.0, 0.02, -0.72), Vector3(0.38, 0.30, 0.48), Color("252f36"))
    _cylinder("MP5 barrel", Vector3(0.0, 0.02, -1.13), 0.055, 0.055, 0.43, Color("151d23"))
    _cylinder("MP5 muzzle", Vector3(0.0, 0.02, -1.36), 0.085, 0.085, 0.10, Color("69777e"))
    _box("MP5 magazine", Vector3(0.0, -0.42, -0.04), Vector3(0.22, 0.55, 0.26), Color("161f25"))
    _box("MP5 pistol grip", Vector3(0.0, -0.43, 0.25), Vector3(0.22, 0.42, 0.22), Color("1b252c"))
    _box("MP5 stock", Vector3(0.0, 0.0, 0.43), Vector3(0.38, 0.27, 0.38), Color("202a30"))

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
