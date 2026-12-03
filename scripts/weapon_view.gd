extends Control

var weapon_viewport: SubViewport
var rifle_root: Node3D

func _ready() -> void:
    mouse_filter = Control.MOUSE_FILTER_IGNORE
    _build_3d_weapon()

func _build_3d_weapon() -> void:
    weapon_viewport = SubViewport.new()
    weapon_viewport.name = "WeaponViewport"
    weapon_viewport.size = Vector2i(700, 440)
    weapon_viewport.transparent_bg = true
    weapon_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
    weapon_viewport.world_3d = World3D.new()

    var container := SubViewportContainer.new()
    container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    container.stretch = true
    container.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(container)
    container.add_child(weapon_viewport)

    var world := Node3D.new()
    weapon_viewport.add_child(world)

    var camera := Camera3D.new()
    camera.position = Vector3(0.0, 0.0, 8.5)
    camera.fov = 42.0
    world.add_child(camera)
    camera.look_at(Vector3(0.0, 0.0, 0.0))

    var key_light := DirectionalLight3D.new()
    key_light.rotation_degrees = Vector3(-35.0, -25.0, 0.0)
    key_light.light_energy = 1.7
    world.add_child(key_light)

    var fill := OmniLight3D.new()
    fill.position = Vector3(-1.5, 1.8, 2.0)
    fill.light_color = Color("25eaff")
    fill.light_energy = 2.0
    fill.omni_range = 7.0
    world.add_child(fill)

    var glow := OmniLight3D.new()
    glow.position = Vector3(1.8, 0.0, 1.2)
    glow.light_color = Color("a52bff")
    glow.light_energy = 1.3
    glow.omni_range = 5.0
    world.add_child(glow)

    rifle_root = Node3D.new()
    rifle_root.position = Vector3(0.15, -0.25, 0.0)
    rifle_root.rotation_degrees = Vector3(-8.0, -8.0, -5.0)
    world.add_child(rifle_root)

    _box("Main receiver", Vector3(0.0, 0.0, 0.0), Vector3(2.65, 0.48, 0.58), Color("172431"), Color("07131e"))
    _box("Upper rail", Vector3(-0.05, 0.31, 0.0), Vector3(1.95, 0.12, 0.42), Color("526579"))
    _box("Barrel", Vector3(1.72, 0.12, 0.0), Vector3(1.55, 0.19, 0.22), Color("26394a"))
    _box("Muzzle", Vector3(2.52, 0.12, 0.0), Vector3(0.22, 0.34, 0.42), Color("0d1b2b"), Color("22eaff"))
    _box("Front shroud", Vector3(1.48, 0.30, 0.0), Vector3(1.0, 0.12, 0.36), Color("40566b"))
    _box("Energy chamber", Vector3(0.05, 0.0, 0.34), Vector3(1.18, 0.27, 0.12), Color("263e52"))
    _box("Cyan power cell", Vector3(0.08, 0.0, 0.415), Vector3(0.72, 0.13, 0.035), Color("35f4ff"), Color("16dfff", 2.8))
    _box("Side armor", Vector3(-0.55, 0.02, 0.34), Vector3(0.62, 0.34, 0.12), Color("101a29"))
    _box("Side plate", Vector3(-0.55, 0.02, 0.415), Vector3(0.42, 0.19, 0.035), Color("526c82"))
    _box("Rear stock", Vector3(-1.72, -0.02, 0.0), Vector3(0.75, 0.37, 0.46), Color("111c2a"))
    _box("Stock end", Vector3(-2.10, -0.02, 0.0), Vector3(0.16, 0.48, 0.54), Color("64798a"))
    _box("Grip", Vector3(-0.28, -0.55, 0.0), Vector3(0.38, 0.78, 0.42), Color("172333"))
    _box("Grip base", Vector3(-0.28, -0.94, 0.0), Vector3(0.48, 0.12, 0.48), Color("607488"))
    _box("Trigger guard", Vector3(0.36, -0.32, 0.0), Vector3(0.55, 0.08, 0.30), Color("8193a4"))
    _box("Optic mount", Vector3(-0.30, 0.49, 0.0), Vector3(0.58, 0.12, 0.34), Color("111d2b"))
    _box("Holographic sight", Vector3(-0.30, 0.70, 0.0), Vector3(0.43, 0.28, 0.30), Color("263c50"), Color("27eaff"))
    _box("Sight glass", Vector3(-0.30, 0.71, 0.17), Vector3(0.28, 0.16, 0.025), Color("39eaff", 0.65), Color("39eaff", 2.0))
    for i in range(5):
        _box("Cooling vent %d" % i, Vector3(0.72 + i * 0.18, -0.04, 0.31), Vector3(0.07, 0.22, 0.035), Color("14d9ec"), Color("14d9ec", 1.2))
    for i in range(3):
        _box("Top rail segment %d" % i, Vector3(0.25 + i * 0.28, 0.40, 0.0), Vector3(0.16, 0.06, 0.5), Color("8498a9"))

func _box(part_name: String, at: Vector3, dimensions: Vector3, color: Color, emission: Color = Color.BLACK) -> void:
    var mesh_instance := MeshInstance3D.new()
    mesh_instance.name = part_name
    var mesh := BoxMesh.new()
    mesh.size = dimensions
    mesh_instance.mesh = mesh
    mesh_instance.position = at
    var material := StandardMaterial3D.new()
    material.albedo_color = color
    material.metallic = 0.72
    material.roughness = 0.28
    if emission != Color.BLACK:
        material.emission_enabled = true
        material.emission = emission
        material.emission_energy_multiplier = 1.6
    mesh_instance.material_override = material
    rifle_root.add_child(mesh_instance)

func _process(delta: float) -> void:
    if rifle_root != null:
        rifle_root.position.y = -0.25 + sin(Time.get_ticks_msec() * 0.0018) * 0.018

func play_recoil() -> void:
    if rifle_root != null:
        var tween := create_tween()
        tween.tween_property(rifle_root, "position:x", -0.05, 0.045)
        tween.tween_property(rifle_root, "position:x", 0.15, 0.12)
