extends Control

var weapon_viewport: SubViewport
var rifle_root: Node3D
var sway_clock := 0.0
var imported_model_loaded := false

func _ready() -> void:
    mouse_filter = Control.MOUSE_FILTER_IGNORE
    clip_contents = true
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
    rifle_root.position = Vector3(0.42, -0.60, -0.62)
    rifle_root.rotation_degrees = Vector3(-4.0, -5.0, 0.0)
    world.add_child(rifle_root)

    _build_rifle()
    _build_gloved_arms()

func _build_rifle() -> void:
    # Prefer the user's imported, fully textured XM8 glTF model.
    var imported_scene := load("res://models/scene.gltf") as PackedScene
    if imported_scene != null:
        var model_instance := imported_scene.instantiate() as Node3D
        if model_instance != null:
            model_instance.name = "TexturedXM8FortuneStar"
            model_instance.scale = Vector3.ONE * 0.065
            # Turn the source model into a side-visible FPS view-model, angled slightly toward the aim point.
            model_instance.rotation_degrees = Vector3(5.0, 105.0, 0.0)
            model_instance.position = Vector3(0.02, 0.12, -0.08)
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

func _build_gloved_arms() -> void:
    var sleeve := Color("34434b")
    var sleeve_light := Color("56656b")
    var glove := Color("171e22")
    var glove_trim := Color("4a555b")

    # Left/support arm rises from the bottom-left and holds the fore-end.
    _capsule("Left forearm sleeve", Vector3(-0.48, -0.93, 0.03), 0.19, 1.18, sleeve, Vector3(0.0, 0.0, -28.0))
    _box("Left sleeve cuff", Vector3(-0.14, -0.43, -0.06), Vector3(0.28, 0.18, 0.30), sleeve_light, Vector3(0.0, 0.0, -28.0))
    _box("Left glove palm", Vector3(-0.13, -0.31, -0.46), Vector3(0.36, 0.20, 0.40), glove, Vector3(0.0, 0.0, -12.0))
    _box("Left glove thumb", Vector3(0.04, -0.25, -0.43), Vector3(0.13, 0.13, 0.30), glove_trim, Vector3(0.0, 0.0, -35.0))

    # Right arm reaches the pistol grip from the lower-right of the screen.
    _capsule("Right forearm sleeve", Vector3(0.72, -0.96, 0.35), 0.20, 1.16, sleeve, Vector3(0.0, 0.0, 24.0))
    _box("Right sleeve cuff", Vector3(0.38, -0.42, 0.30), Vector3(0.30, 0.18, 0.32), sleeve_light, Vector3(0.0, 0.0, 24.0))
    _box("Right glove palm", Vector3(0.18, -0.38, 0.26), Vector3(0.35, 0.22, 0.38), glove, Vector3(0.0, 0.0, 8.0))
    _box("Right glove thumb", Vector3(0.38, -0.29, 0.22), Vector3(0.15, 0.13, 0.28), glove_trim, Vector3(0.0, 0.0, -22.0))
    for i in range(3):
        _box("Right glove finger %d" % i, Vector3(0.08 + i * 0.09, -0.51, 0.16), Vector3(0.075, 0.13, 0.23), glove_trim)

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

func _capsule(part_name: String, at: Vector3, radius: float, height: float, color: Color, rotation: Vector3) -> void:
    var item := MeshInstance3D.new()
    item.name = part_name
    var mesh := CapsuleMesh.new()
    mesh.radius = radius
    mesh.height = height
    mesh.radial_segments = 12
    mesh.rings = 4
    item.mesh = mesh
    item.position = at
    item.rotation_degrees = rotation
    item.material_override = _material(color)
    item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    rifle_root.add_child(item)

func _process(delta: float) -> void:
    if rifle_root == null:
        return
    sway_clock += delta
    if sway_clock < 1.0 / 30.0:
        return
    sway_clock = fmod(sway_clock, 1.0 / 30.0)
    rifle_root.position.y = -0.60 + sin(Time.get_ticks_msec() * 0.0018) * 0.012

func play_recoil() -> void:
    if rifle_root == null:
        return
    var tween := create_tween()
    tween.tween_property(rifle_root, "position:z", -0.40, 0.045)
    tween.tween_property(rifle_root, "position:z", -0.62, 0.13)
    tween.parallel().tween_property(rifle_root, "rotation_degrees:x", -8.0, 0.045)
    tween.tween_property(rifle_root, "rotation_degrees:x", -4.0, 0.13)

func play_reload() -> void:
    if rifle_root == null:
        return
    var tween := create_tween()
    tween.tween_property(rifle_root, "rotation_degrees:z", 11.0, 0.18)
    tween.tween_interval(0.32)
    tween.tween_property(rifle_root, "rotation_degrees:z", 0.0, 0.22)
