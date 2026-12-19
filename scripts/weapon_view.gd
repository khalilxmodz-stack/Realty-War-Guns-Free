extends Control

var weapon_viewport: SubViewport
var rifle_root: Node3D
var bob_clock := 0.0

func _ready() -> void:
    mouse_filter = Control.MOUSE_FILTER_IGNORE
    clip_contents = true
    _build_3d_weapon()

func _build_3d_weapon() -> void:
    # This is a real 3D first-person weapon: every part below is a 3D mesh rendered
    # by its own camera into a transparent SubViewport (not a 2D weapon sprite).
    weapon_viewport = SubViewport.new()
    weapon_viewport.name = "Weapon3DViewport"
    weapon_viewport.size = Vector2i(560, 360)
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
    world.name = "WeaponWorld"
    weapon_viewport.add_child(world)

    var camera := Camera3D.new()
    camera.position = Vector3(0.0, 0.0, 7.4)
    camera.fov = 42.0
    world.add_child(camera)
    camera.look_at(Vector3(0.0, 0.0, 0.0))

    var key_light := DirectionalLight3D.new()
    key_light.rotation_degrees = Vector3(-35.0, -25.0, 0.0)
    key_light.light_energy = 1.45
    world.add_child(key_light)

    var fill := OmniLight3D.new()
    fill.position = Vector3(-1.0, 1.4, 2.1)
    fill.light_color = Color("25eaff")
    fill.light_energy = 1.1
    fill.omni_range = 6.0
    world.add_child(fill)

    rifle_root = Node3D.new()
    rifle_root.name = "Rifle3D"
    rifle_root.position = Vector3(0.10, -0.22, 0.0)
    rifle_root.rotation_degrees = Vector3(-8.0, -8.0, -5.0)
    world.add_child(rifle_root)

    # Main weapon body, stock, and hand grip.
    _box("Receiver", Vector3(0.0, 0.0, 0.0), Vector3(2.55, 0.48, 0.58), Color("172431"), Color("07131e"))
    _box("Receiver side armor", Vector3(-0.38, 0.02, 0.34), Vector3(1.0, 0.34, 0.12), Color("26394a"))
    _box("Receiver side inset", Vector3(-0.38, 0.02, 0.415), Vector3(0.68, 0.20, 0.035), Color("526c82"))
    _box("Rear stock", Vector3(-1.72, -0.02, 0.0), Vector3(0.76, 0.38, 0.46), Color("111c2a"))
    _box("Stock end plate", Vector3(-2.12, -0.02, 0.0), Vector3(0.15, 0.48, 0.54), Color("64798a"))
    _box("Stock cheek rest", Vector3(-1.75, 0.22, 0.0), Vector3(0.62, 0.12, 0.43), Color("263748"))
    _box("Pistol grip", Vector3(-0.30, -0.55, 0.0), Vector3(0.40, 0.78, 0.42), Color("172333"))
    _box("Grip foot", Vector3(-0.30, -0.96, 0.0), Vector3(0.48, 0.12, 0.48), Color("607488"))
    _box("Trigger guard", Vector3(0.36, -0.32, 0.0), Vector3(0.55, 0.08, 0.30), Color("8193a4"))

    # Three-dimensional barrel, muzzle brake, and front shroud.
    _box("Front shroud", Vector3(1.45, 0.28, 0.0), Vector3(1.05, 0.18, 0.46), Color("40566b"))
    _cylinder("Outer barrel", Vector3(1.83, 0.10, 0.0), 0.13, 0.13, 1.80, Color("26394a"), Vector3(0.0, 0.0, -90.0))
    _cylinder("Muzzle brake", Vector3(2.73, 0.10, 0.0), 0.22, 0.18, 0.34, Color("0d1b2b"), Vector3(0.0, 0.0, -90.0), Color("22eaff"))
    _cylinder("Muzzle inner ring", Vector3(2.91, 0.10, 0.0), 0.12, 0.12, 0.035, Color("91a7b7"), Vector3(0.0, 0.0, -90.0))
    _box("Barrel top rail", Vector3(1.52, 0.43, 0.0), Vector3(1.45, 0.10, 0.40), Color("526579"))

    # Power-cell chamber with raised metal edges.
    _box("Energy chamber", Vector3(0.05, -0.02, 0.35), Vector3(1.14, 0.28, 0.13), Color("263e52"))
    _box("Cyan power cell", Vector3(0.08, -0.02, 0.44), Vector3(0.72, 0.14, 0.045), Color("35f4ff"), Color("16dfff", 2.2))
    _box("Power cell cap", Vector3(-0.36, -0.02, 0.44), Vector3(0.12, 0.22, 0.05), Color("a6c6d6"))

    # Raised 3D optic and circular glass lens.
    _box("Optic mount", Vector3(-0.34, 0.49, 0.0), Vector3(0.62, 0.12, 0.34), Color("111d2b"))
    _cylinder("Holographic optic", Vector3(-0.34, 0.72, 0.0), 0.17, 0.17, 0.50, Color("263c50"))
    _cylinder("Optic front glass", Vector3(-0.34, 0.72, 0.265), 0.125, 0.125, 0.025, Color("39eaff", 0.55), Vector3(90.0, 0.0, 0.0), Color("39eaff", 1.5))
    _cylinder("Optic rear glass", Vector3(-0.34, 0.72, -0.265), 0.125, 0.125, 0.025, Color("183747"), Vector3(90.0, 0.0, 0.0))

    # Cooling ports and top Picatinny rail: small real mesh parts.
    for i in range(5):
        _box("Cooling vent %d" % i, Vector3(0.68 + i * 0.19, 0.12, 0.31), Vector3(0.075, 0.20, 0.045), Color("14d9ec"), Color("14d9ec", 0.9))
    for i in range(5):
        _box("Top rail tooth %d" % i, Vector3(-0.02 + i * 0.25, 0.51, 0.0), Vector3(0.13, 0.07, 0.48), Color("8498a9"))
    for i in range(3):
        _box("Side screw %d" % i, Vector3(-0.75 + i * 0.28, 0.02, 0.43), Vector3(0.07, 0.07, 0.025), Color("a3b6c3"))

func _surface(color: Color, emission: Color = Color.BLACK) -> StandardMaterial3D:
    var material := StandardMaterial3D.new()
    material.albedo_color = color
    material.metallic = 0.62
    material.roughness = 0.34
    if emission != Color.BLACK:
        material.emission_enabled = true
        material.emission = emission
        material.emission_energy_multiplier = 1.4
    return material

func _box(part_name: String, at: Vector3, dimensions: Vector3, color: Color, emission: Color = Color.BLACK) -> void:
    var mesh_instance := MeshInstance3D.new()
    mesh_instance.name = part_name
    var mesh := BoxMesh.new()
    mesh.size = dimensions
    mesh_instance.mesh = mesh
    mesh_instance.position = at
    mesh_instance.material_override = _surface(color, emission)
    mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    rifle_root.add_child(mesh_instance)

func _cylinder(part_name: String, at: Vector3, top_radius: float, bottom_radius: float, height: float, color: Color, rotation: Vector3 = Vector3.ZERO, emission: Color = Color.BLACK) -> void:
    var mesh_instance := MeshInstance3D.new()
    mesh_instance.name = part_name
    var mesh := CylinderMesh.new()
    mesh.top_radius = top_radius
    mesh.bottom_radius = bottom_radius
    mesh.height = height
    mesh.radial_segments = 16
    mesh_instance.mesh = mesh
    mesh_instance.position = at
    mesh_instance.rotation_degrees = rotation
    mesh_instance.material_override = _surface(color, emission)
    mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    rifle_root.add_child(mesh_instance)

func _process(delta: float) -> void:
    if rifle_root == null:
        return
    # Update idle sway at 30 Hz; rendering and touch input remain independent.
    bob_clock += delta
    if bob_clock < 1.0 / 30.0:
        return
    bob_clock = fmod(bob_clock, 1.0 / 30.0)
    rifle_root.position.y = -0.22 + sin(Time.get_ticks_msec() * 0.0018) * 0.016

func play_recoil() -> void:
    if rifle_root == null:
        return
    var tween := create_tween()
    tween.tween_property(rifle_root, "position:x", -0.04, 0.045)
    tween.tween_property(rifle_root, "position:x", 0.10, 0.12)
    tween.parallel().tween_property(rifle_root, "rotation_degrees:x", -13.0, 0.045)
    tween.tween_property(rifle_root, "rotation_degrees:x", -8.0, 0.12)
