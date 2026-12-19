extends Control

const NetworkBattleScript = preload("res://scripts/network_battle.gd")
const CombatWorldScript = preload("res://scripts/combat_world.gd")
const WeaponViewScript = preload("res://scripts/weapon_view.gd")
const CameraFeedScript = preload("res://scripts/camera_feed.gd")
const FIRE_SOUND_STREAM = preload("res://sound/mp5-sound.mp3")
const RELOAD_SOUND_STREAM = preload("res://sound/reload-gun-sound_CpHCnmK.mp3")

var crosshair_h: ColorRect
var crosshair_v: ColorRect
var ammo_label: Label
var health_label: Label
var health_bar: ProgressBar
var health_color_state := 0
var enemy_label: Label
var lan_status_label: Label
var ip_input: LineEdit
var weapon_view: Control
var camera_feed_controller: TextureRect
var ar_camera_feed_id := -1
var ar_status_label: Label
var motion_aim_button: Button
var range_profile_button: Button
var motion_aim_enabled := false
var ar_range_profile := "HOME"
var combat_world: Node3D
var menu_button: Button
var menu_panel: PanelContainer
var lan_panel: PanelContainer
var network: Node

var fire_button: Button
var reload_button: Button
var heal_button: Button
var grenade_button: Button
var move_pad: Panel
var move_knob: Panel
var move_touch_index := -1
var grenade_feedback_label: Label
var fire_held := false
var custom_done_button: Button
var custom_hint: Label
var custom_settings_panel: PanelContainer
var custom_selected_label: Label
var custom_scale_slider: HSlider
var custom_scale_value_label: Label
var custom_opacity_slider: HSlider
var custom_opacity_value_label: Label
var custom_color_picker: ColorPickerButton
var selected_custom_button: Button
var custom_buttons: Array[Control] = []
var custom_mode := false
var dragged_control: Control
var last_custom_touch := Vector2.ZERO

var fire_cooldown := 0.0
var recoil := 0.0
var aim_offset := Vector2.ZERO
var dragging_aim := false
var last_aim_touch := Vector2.ZERO
var zoom_button: Button
var zoom_scope_panel: Panel
var zoom_scope_plus: Label
var zoom_enabled := false
var fire_audio: AudioStreamPlayer
var reload_audio: AudioStreamPlayer
var weapon_settings_panel: PanelContainer
var weapon_settings_sliders: Dictionary = {}
var weapon_settings_value_labels: Dictionary = {}
var weapon_settings_status: Label
var startup_fallback: CanvasLayer
var startup_status: Label
var pending_optional_components := 0

func _ready() -> void:
    Engine.max_fps = 60
    motion_aim_enabled = OS.has_feature("android") or OS.has_feature("ios")
    startup_fallback = get_node_or_null("StartupFallback") as CanvasLayer
    if is_instance_valid(startup_fallback):
        startup_status = startup_fallback.get_node_or_null("Background/Status") as Label
        _set_startup_status("BUILDING GAME INTERFACE...")

    _build_interface()
    _attach_camera_feed()
    _setup_audio()

    network = NetworkBattleScript.new()
    network.name = "NetworkBattle"
    add_child(network)
    network.status_updated.connect(_on_status_updated)
    network.health_updated.connect(_on_health_updated)
    network.ammo_updated.connect(_on_ammo_updated)
    network.medkit_updated.connect(_on_medkit_updated)
    network.grenade_updated.connect(_on_grenade_updated)
    network.action_confirmed.connect(_on_network_action_confirmed)
    network.shot_feedback.connect(_on_shot_feedback)
    if is_instance_valid(combat_world):
        network.call("set_combat_world", combat_world)
    network.grenade_launched.connect(_on_grenade_launched)
    network.grenade_exploded.connect(_on_grenade_exploded)

    _load_custom_layout()
    _on_status_updated("LAN: OFFLINE")
    _on_health_updated(100, 100, false)
    _on_ammo_updated(30, 120, false, 0.0)
    _on_medkit_updated(false, 0.0)
    _on_grenade_updated(true, 0.0)

    # Use a real 3D aiming camera and physics hitboxes instead of the rear-camera overlay.
    pending_optional_components = 2
    call_deferred("_attach_combat_world")
    call_deferred("_attach_weapon_view")

func _attach_camera_feed() -> void:
    camera_feed_controller = CameraFeedScript.new() as TextureRect
    if not is_instance_valid(camera_feed_controller):
        _on_ar_camera_status("CAMERA ERROR: controller could not be created")
        return
    camera_feed_controller.name = "ARCameraFeedController"
    camera_feed_controller.visible = false
    camera_feed_controller.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(camera_feed_controller)
    camera_feed_controller.connect("feed_ready", Callable(self, "_on_ar_camera_feed_ready"))
    camera_feed_controller.connect("camera_status_changed", Callable(self, "_on_ar_camera_status"))

func _on_ar_camera_feed_ready(feed_id: int) -> void:
    ar_camera_feed_id = feed_id
    if is_instance_valid(combat_world):
        combat_world.call("set_ar_camera_feed_id", feed_id)

func _on_ar_camera_status(message: String) -> void:
    if is_instance_valid(ar_status_label):
        ar_status_label.text = "AR // " + message
        ar_status_label.add_theme_color_override(
            "font_color",
            Color("ff8f82") if message.contains("ERROR") else Color("8dffd2")
        )

func _toggle_motion_aim() -> void:
    motion_aim_enabled = not motion_aim_enabled
    if is_instance_valid(motion_aim_button):
        motion_aim_button.text = "MOTION AIM: ON" if motion_aim_enabled else "MOTION AIM: OFF"

func _cycle_ar_range_profile() -> void:
    ar_range_profile = "OUTDOOR" if ar_range_profile == "HOME" else "HOME"
    if is_instance_valid(range_profile_button):
        range_profile_button.text = "RANGE: " + ar_range_profile
    if is_instance_valid(combat_world):
        combat_world.call("set_ar_range_profile", ar_range_profile)

func _set_startup_status(message: String) -> void:
    if is_instance_valid(startup_status):
        startup_status.text = message

func _optional_component_ready() -> void:
    pending_optional_components -= 1
    if pending_optional_components <= 0 and is_instance_valid(startup_fallback):
        startup_fallback.queue_free()
        startup_fallback = null
        startup_status = null

func _attach_combat_world() -> void:
    if is_instance_valid(combat_world):
        return
    _set_startup_status("BUILDING 3D ARENA AND PLAYER HITBOXES...")
    combat_world = CombatWorldScript.new()
    combat_world.name = "CombatWorld3D"
    add_child(combat_world)
    if is_instance_valid(network):
        network.call("set_combat_world", combat_world)
    combat_world.call("set_ar_range_profile", ar_range_profile)
    if ar_camera_feed_id >= 0:
        combat_world.call("set_ar_camera_feed_id", ar_camera_feed_id)
    _optional_component_ready()

func _attach_weapon_view() -> void:
    if is_instance_valid(weapon_view):
        return
    _set_startup_status("LOADING 3D FIRST-PERSON WEAPON...")
    weapon_view = WeaponViewScript.new()
    weapon_view.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
    weapon_view.offset_left = -690
    weapon_view.offset_top = -500
    weapon_view.offset_right = -18
    weapon_view.offset_bottom = 20
    weapon_view.z_index = 15
    add_child(weapon_view)
    _optional_component_ready()

func _build_interface() -> void:
    var fallback_background := ColorRect.new()
    # Keep the CanvasItem layer transparent so the 3D world remains visible behind the HUD.
    fallback_background.color = Color(0.0, 0.0, 0.0, 0.0)
    fallback_background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    fallback_background.mouse_filter = Control.MOUSE_FILTER_IGNORE
    fallback_background.z_index = -200
    add_child(fallback_background)

    var shade := ColorRect.new()
    shade.color = Color(0.01, 0.025, 0.045, 0.08)
    shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
    shade.z_index = -90
    add_child(shade)

    var title := _label("REALTY // WAR GUNS", 21, Color("66f5ff"))
    title.position = Vector2(18, 14)
    title.size = Vector2(340, 32)
    title.z_index = 10
    add_child(title)

    health_label = _label("HEALTH 100", 16, Color("eafff6"))
    health_label.position = Vector2(18, 48)
    health_label.size = Vector2(170, 25)
    health_label.z_index = 10
    add_child(health_label)

    health_bar = ProgressBar.new()
    health_bar.position = Vector2(18, 76)
    health_bar.size = Vector2(190, 16)
    health_bar.min_value = 0
    health_bar.max_value = 100
    health_bar.value = 100
    health_bar.show_percentage = false
    health_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
    health_bar.z_index = 10
    var health_bg := StyleBoxFlat.new()
    health_bg.bg_color = Color(0.05, 0.07, 0.08, 0.85)
    health_bg.set_corner_radius_all(5)
    var health_fill := StyleBoxFlat.new()
    health_fill.bg_color = Color("38e78c")
    health_fill.set_corner_radius_all(5)
    health_bar.add_theme_stylebox_override("background", health_bg)
    health_bar.add_theme_stylebox_override("fill", health_fill)
    add_child(health_bar)

    enemy_label = _label("ENEMY --", 15, Color("ffb0a8"))
    enemy_label.position = Vector2(18, 98)
    enemy_label.size = Vector2(210, 24)
    enemy_label.z_index = 10
    add_child(enemy_label)

    ar_status_label = _label("AR // CAMERA STARTING...", 12, Color("8dffd2"))
    ar_status_label.position = Vector2(18, 122)
    ar_status_label.size = Vector2(380, 20)
    ar_status_label.z_index = 10
    add_child(ar_status_label)

    crosshair_h = ColorRect.new()
    crosshair_h.color = Color("b4ffff")
    crosshair_h.size = Vector2(28, 2)
    crosshair_h.mouse_filter = Control.MOUSE_FILTER_IGNORE
    crosshair_h.z_index = 30
    add_child(crosshair_h)

    crosshair_v = ColorRect.new()
    crosshair_v.color = Color("b4ffff")
    crosshair_v.size = Vector2(2, 28)
    crosshair_v.mouse_filter = Control.MOUSE_FILTER_IGNORE
    crosshair_v.z_index = 30
    add_child(crosshair_v)

    ammo_label = _label("AMMO 30 / 120", 16, Color("7fffff"))
    ammo_label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
    ammo_label.offset_left = 18
    ammo_label.offset_top = -42
    ammo_label.offset_right = 240
    ammo_label.offset_bottom = -12
    ammo_label.z_index = 20
    add_child(ammo_label)

    fire_button = _button("FIRE", Vector2(-164, -190), Vector2(142, 82), true)
    fire_button.z_index = 25
    fire_button.button_down.connect(_on_fire_button_down)
    fire_button.button_up.connect(_on_fire_button_up)
    add_child(fire_button)

    reload_button = _button("RELOAD", Vector2(-164, -96), Vector2(142, 58), true)
    reload_button.z_index = 25
    reload_button.pressed.connect(_reload)
    add_child(reload_button)

    heal_button = _button("HEAL +35", Vector2(-322, -96), Vector2(146, 58), true)
    heal_button.z_index = 25
    heal_button.pressed.connect(_heal)
    add_child(heal_button)

    zoom_button = _button("ZOOM x2", Vector2(-322, -166), Vector2(146, 58), true)
    zoom_button.z_index = 25
    zoom_button.pressed.connect(_toggle_zoom)
    add_child(zoom_button)

    grenade_button = _button("GRENADE", Vector2(-322, -246), Vector2(146, 58), true)
    grenade_button.z_index = 25
    grenade_button.pressed.connect(_throw_grenade)
    add_child(grenade_button)

    custom_buttons = [fire_button, reload_button, heal_button, zoom_button, grenade_button]
    _build_movement_ui()
    _build_grenade_feedback_ui()
    _build_menu()
    _build_lan_panel()
    _build_weapon_settings_panel()
    _build_custom_controls_ui()
    _build_zoom_scope()
    _update_crosshair_position()

func _setup_audio() -> void:
    fire_audio = AudioStreamPlayer.new()
    fire_audio.name = "FireSound"
    fire_audio.stream = FIRE_SOUND_STREAM
    fire_audio.volume_db = -4.0
    fire_audio.max_polyphony = 8
    add_child(fire_audio)

    reload_audio = AudioStreamPlayer.new()
    reload_audio.name = "ReloadSound"
    reload_audio.stream = RELOAD_SOUND_STREAM
    reload_audio.volume_db = -3.0
    add_child(reload_audio)

func _play_sound(player: AudioStreamPlayer) -> void:
    if not is_instance_valid(player):
        return
    player.play()

func _build_zoom_scope() -> void:
    zoom_scope_panel = Panel.new()
    zoom_scope_panel.name = "ZoomScope"
    zoom_scope_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
    zoom_scope_panel.offset_left = -142
    zoom_scope_panel.offset_top = -142
    zoom_scope_panel.offset_right = 142
    zoom_scope_panel.offset_bottom = 142
    zoom_scope_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
    zoom_scope_panel.z_index = 70

    var scope_style := StyleBoxFlat.new()
    # Transparent fill: the live camera remains visible inside the scope frame.
    scope_style.bg_color = Color(0.0, 0.0, 0.0, 0.0)
    scope_style.border_color = Color(0.82, 0.98, 1.0, 0.62)
    scope_style.set_border_width_all(3)
    scope_style.set_corner_radius_all(5)
    scope_style.shadow_color = Color(0.0, 0.0, 0.0, 0.18)
    scope_style.shadow_size = 4
    zoom_scope_panel.add_theme_stylebox_override("panel", scope_style)
    add_child(zoom_scope_panel)

    zoom_scope_plus = Label.new()
    zoom_scope_plus.text = "+"
    zoom_scope_plus.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    zoom_scope_plus.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    zoom_scope_plus.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    zoom_scope_plus.add_theme_font_size_override("font_size", 76)
    zoom_scope_plus.add_theme_color_override("font_color", Color("ffffff"))
    zoom_scope_plus.add_theme_color_override("font_shadow_color", Color("000000"))
    zoom_scope_plus.add_theme_constant_override("shadow_offset_x", 2)
    zoom_scope_plus.add_theme_constant_override("shadow_offset_y", 2)
    zoom_scope_plus.mouse_filter = Control.MOUSE_FILTER_IGNORE
    zoom_scope_panel.add_child(zoom_scope_plus)

    zoom_scope_panel.visible = false

func _toggle_zoom() -> void:
    zoom_enabled = not zoom_enabled
    _update_zoom_state()

func _update_zoom_state() -> void:
    if is_instance_valid(combat_world):
        combat_world.call("set_zoom_enabled", zoom_enabled)

    if is_instance_valid(zoom_scope_panel):
        zoom_scope_panel.visible = zoom_enabled
    if is_instance_valid(crosshair_h):
        crosshair_h.visible = not zoom_enabled
    if is_instance_valid(crosshair_v):
        crosshair_v.visible = not zoom_enabled
    if is_instance_valid(zoom_button):
        zoom_button.text = "ZOOM ON" if zoom_enabled else "ZOOM x2"

func _build_movement_ui() -> void:
    move_pad = Panel.new()
    move_pad.name = "MovementJoystick"
    move_pad.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
    move_pad.offset_left = 22
    move_pad.offset_top = -190
    move_pad.offset_right = 152
    move_pad.offset_bottom = -60
    move_pad.z_index = 26
    move_pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
    var pad_style := StyleBoxFlat.new()
    pad_style.bg_color = Color(0.02, 0.06, 0.09, 0.32)
    pad_style.border_color = Color(0.35, 0.92, 1.0, 0.65)
    pad_style.set_border_width_all(2)
    pad_style.set_corner_radius_all(65)
    move_pad.add_theme_stylebox_override("panel", pad_style)
    add_child(move_pad)

    move_knob = Panel.new()
    move_knob.name = "JoystickKnob"
    move_knob.size = Vector2(48, 48)
    move_knob.position = Vector2(41, 41)
    move_knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
    var knob_style := StyleBoxFlat.new()
    knob_style.bg_color = Color(0.08, 0.75, 0.88, 0.72)
    knob_style.border_color = Color("b4ffff")
    knob_style.set_border_width_all(2)
    knob_style.set_corner_radius_all(24)
    move_knob.add_theme_stylebox_override("panel", knob_style)
    move_pad.add_child(move_knob)

    var move_label := _label("MOVE", 10, Color(0.86, 0.98, 1.0, 0.8))
    move_label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
    move_label.offset_top = -20
    move_label.offset_bottom = -2
    move_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    move_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
    move_pad.add_child(move_label)

func _build_grenade_feedback_ui() -> void:
    grenade_feedback_label = _label("", 16, Color("ffe7ae"))
    grenade_feedback_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
    grenade_feedback_label.offset_left = -180
    grenade_feedback_label.offset_top = 58
    grenade_feedback_label.offset_right = 180
    grenade_feedback_label.offset_bottom = 88
    grenade_feedback_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    grenade_feedback_label.z_index = 80
    grenade_feedback_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(grenade_feedback_label)

func _on_fire_button_down() -> void:
    if custom_mode or (is_instance_valid(menu_panel) and menu_panel.visible) or (is_instance_valid(lan_panel) and lan_panel.visible):
        return
    fire_held = true
    fire_cooldown = 0.0
    _fire()

func _on_fire_button_up() -> void:
    fire_held = false

func _throw_grenade() -> void:
    if not is_instance_valid(network):
        return
    var aim_bias := clampf(aim_offset.x / maxf(1.0, size.x * 0.5), -1.0, 1.0)
    var accepted: bool = bool(network.call("request_grenade", aim_bias))
    if not accepted and is_instance_valid(grenade_feedback_label):
        grenade_feedback_label.text = "GRENADE RECHARGING"

func _on_grenade_updated(ready: bool, cooldown_seconds: float) -> void:
    if not is_instance_valid(grenade_button):
        return
    grenade_button.disabled = not ready
    grenade_button.text = "GRENADE" if ready else "GREN %.1fs" % cooldown_seconds

func _update_movement_joystick(screen_position: Vector2) -> void:
    if not is_instance_valid(move_pad) or not is_instance_valid(move_knob):
        return
    var pad_center := move_pad.global_position + move_pad.size * 0.5
    var drag_offset := screen_position - pad_center
    var radius := move_pad.size.x * 0.36
    var clamped_offset := drag_offset.limit_length(radius)
    move_knob.position = (move_pad.size - move_knob.size) * 0.5 + clamped_offset
    if is_instance_valid(network):
        var movement_input: Vector2 = clamped_offset / radius
        if is_instance_valid(combat_world):
            movement_input = combat_world.call("movement_to_world", movement_input)
        network.call("request_move", movement_input)

func _reset_movement_joystick() -> void:
    if is_instance_valid(move_knob) and is_instance_valid(move_pad):
        move_knob.position = (move_pad.size - move_knob.size) * 0.5
    if is_instance_valid(network):
        network.call("request_move", Vector2.ZERO)

func _on_grenade_launched(origin: Vector2, landing: Vector2, flight_seconds: float, is_local_thrower: bool) -> void:
    var projectile := Panel.new()
    projectile.name = "GrenadeProjectile"
    projectile.size = Vector2(30, 30)
    projectile.z_index = 75
    projectile.mouse_filter = Control.MOUSE_FILTER_IGNORE
    var projectile_style := StyleBoxFlat.new()
    projectile_style.bg_color = Color("42563b")
    projectile_style.border_color = Color("d9efb4")
    projectile_style.set_border_width_all(2)
    projectile_style.set_corner_radius_all(15)
    projectile.add_theme_stylebox_override("panel", projectile_style)
    add_child(projectile)

    var glyph := _label("G", 15, Color("ffffff"))
    glyph.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    glyph.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    glyph.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
    projectile.add_child(glyph)

    var start := Vector2(size.x * 0.76, size.y * 0.78) if is_local_thrower else Vector2(size.x * 0.5, size.y * 0.12)
    var target := size * 0.5
    if is_local_thrower:
        target += aim_offset * 0.45
    projectile.position = start

    var peak := start.lerp(target, 0.5) + Vector2(0.0, -105.0)
    var tween := create_tween()
    tween.tween_property(projectile, "position", peak, flight_seconds * 0.48).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
    tween.tween_property(projectile, "position", target, flight_seconds * 0.52).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
    tween.finished.connect(func():
        if is_instance_valid(projectile):
            projectile.queue_free()
    )
    if is_instance_valid(grenade_feedback_label):
        grenade_feedback_label.text = "GRENADE IN AIR"
        grenade_feedback_label.modulate.a = 1.0

func _on_grenade_exploded(landing: Vector2, damage: int, enemy_hit: bool) -> void:
    var flash := ColorRect.new()
    flash.name = "GrenadeExplosionFlash"
    flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    flash.color = Color(1.0, 0.48, 0.08, 0.22)
    flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
    flash.z_index = 79
    add_child(flash)
    var fade := create_tween()
    fade.tween_property(flash, "color:a", 0.0, 0.28)
    fade.finished.connect(func():
        if is_instance_valid(flash):
            flash.queue_free()
    )

    if is_instance_valid(grenade_feedback_label):
        grenade_feedback_label.modulate.a = 1.0
        grenade_feedback_label.text = ("GRENADE HIT  -%d HP" % damage) if enemy_hit else "GRENADE EXPLOSION"
        var label_fade := create_tween()
        label_fade.tween_interval(1.0)
        label_fade.tween_property(grenade_feedback_label, "modulate:a", 0.0, 0.35)
        label_fade.finished.connect(func():
            if is_instance_valid(grenade_feedback_label):
                grenade_feedback_label.text = ""
                grenade_feedback_label.modulate.a = 1.0
        )

func _build_menu() -> void:
    menu_button = _button("MENU", Vector2.ZERO, Vector2(124, 46))
    menu_button.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
    menu_button.offset_left = -142
    menu_button.offset_top = 14
    menu_button.offset_right = -18
    menu_button.offset_bottom = 60
    menu_button.z_index = 90
    menu_button.pressed.connect(_toggle_menu)
    add_child(menu_button)

    menu_panel = PanelContainer.new()
    menu_panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
    menu_panel.offset_left = -292
    menu_panel.offset_top = 68
    menu_panel.offset_right = -18
    menu_panel.offset_bottom = 432
    menu_panel.add_theme_stylebox_override("panel", _panel_style())
    menu_panel.z_index = 100
    menu_panel.mouse_filter = Control.MOUSE_FILTER_STOP
    menu_panel.visible = false
    add_child(menu_panel)

    var content := VBoxContainer.new()
    content.add_theme_constant_override("separation", 9)
    menu_panel.add_child(content)

    content.add_child(_label("GAME MENU", 17, Color("66f5ff")))

    var multiplayer := _button("LAN MULTIPLAYER", Vector2.ZERO, Vector2(240, 44))
    multiplayer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    multiplayer.pressed.connect(_open_lan_panel)
    content.add_child(multiplayer)

    motion_aim_button = _button(
        "MOTION AIM: ON" if motion_aim_enabled else "MOTION AIM: OFF",
        Vector2.ZERO,
        Vector2(240, 42)
    )
    motion_aim_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    motion_aim_button.pressed.connect(_toggle_motion_aim)
    content.add_child(motion_aim_button)

    range_profile_button = _button("RANGE: " + ar_range_profile, Vector2.ZERO, Vector2(240, 42))
    range_profile_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    range_profile_button.pressed.connect(_cycle_ar_range_profile)
    content.add_child(range_profile_button)

    var custom := _button("CUSTOM CONTROLS", Vector2.ZERO, Vector2(240, 44))
    custom.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    custom.pressed.connect(_begin_custom_controls)
    content.add_child(custom)

    var weapon_settings := _button("WEAPON SETTINGS", Vector2.ZERO, Vector2(240, 44))
    weapon_settings.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    weapon_settings.pressed.connect(_open_weapon_settings)
    content.add_child(weapon_settings)

    var close := _button("CLOSE", Vector2.ZERO, Vector2(240, 38))
    close.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    close.pressed.connect(func(): menu_panel.visible = false)
    content.add_child(close)

func _build_lan_panel() -> void:
    lan_panel = PanelContainer.new()
    lan_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
    lan_panel.offset_left = -225
    lan_panel.offset_top = -155
    lan_panel.offset_right = 225
    lan_panel.offset_bottom = 155
    lan_panel.add_theme_stylebox_override("panel", _panel_style())
    lan_panel.z_index = 110
    lan_panel.mouse_filter = Control.MOUSE_FILTER_STOP
    lan_panel.visible = false
    add_child(lan_panel)

    var content := VBoxContainer.new()
    content.add_theme_constant_override("separation", 10)
    lan_panel.add_child(content)

    content.add_child(_label("LAN MULTIPLAYER", 21, Color("66f5ff")))
    lan_status_label = _label("LAN: OFFLINE", 15, Color("d9faff"))
    content.add_child(lan_status_label)

    ip_input = LineEdit.new()
    ip_input.placeholder_text = "Host IPv4 (e.g. 192.168.1.5)"
    ip_input.custom_minimum_size = Vector2(0, 44)
    ip_input.add_theme_font_size_override("font_size", 16)
    content.add_child(ip_input)

    var actions := HBoxContainer.new()
    actions.add_theme_constant_override("separation", 7)
    content.add_child(actions)

    var host := _button("HOST", Vector2.ZERO, Vector2(112, 46))
    host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    host.pressed.connect(func(): network.call("start_host"))
    actions.add_child(host)

    var join := _button("JOIN", Vector2.ZERO, Vector2(112, 46))
    join.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    join.pressed.connect(func(): network.call("join_host", ip_input.text))
    actions.add_child(join)

    var leave := _button("LEAVE", Vector2.ZERO, Vector2(112, 46))
    leave.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    leave.pressed.connect(func(): network.call("leave_game"))
    actions.add_child(leave)

    var back := _button("BACK TO GAME", Vector2.ZERO, Vector2(180, 40))
    back.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    back.pressed.connect(func(): lan_panel.visible = false)
    content.add_child(back)

func _build_weapon_settings_panel() -> void:
    weapon_settings_panel = PanelContainer.new()
    weapon_settings_panel.name = "WeaponSettings"
    weapon_settings_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
    weapon_settings_panel.offset_left = -245
    weapon_settings_panel.offset_top = -310
    weapon_settings_panel.offset_right = 245
    weapon_settings_panel.offset_bottom = 310
    weapon_settings_panel.z_index = 130
    weapon_settings_panel.mouse_filter = Control.MOUSE_FILTER_STOP
    weapon_settings_panel.visible = false
    weapon_settings_panel.add_theme_stylebox_override("panel", _panel_style())
    add_child(weapon_settings_panel)

    var content := VBoxContainer.new()
    content.add_theme_constant_override("separation", 8)
    weapon_settings_panel.add_child(content)

    content.add_child(_label("WEAPON SETTINGS", 20, Color("66f5ff")))
    content.add_child(_label("Adjust the rifle position, angle and size in real time.", 12, Color("c7dce5")))

    var scroll := ScrollContainer.new()
    scroll.custom_minimum_size = Vector2(0, 430)
    scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
    content.add_child(scroll)

    var rows := VBoxContainer.new()
    rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    rows.add_theme_constant_override("separation", 7)
    scroll.add_child(rows)

    _add_weapon_slider(rows, "POSITION X", "position_x", -2.0, 2.0, 0.01)
    _add_weapon_slider(rows, "POSITION Y", "position_y", -2.0, 2.0, 0.01)
    _add_weapon_slider(rows, "POSITION Z", "position_z", -2.0, 2.0, 0.01)
    _add_weapon_slider(rows, "ROTATION X", "rotation_x", -180.0, 180.0, 1.0)
    _add_weapon_slider(rows, "ROTATION Y", "rotation_y", -180.0, 180.0, 1.0)
    _add_weapon_slider(rows, "ROTATION Z", "rotation_z", -180.0, 180.0, 1.0)
    _add_weapon_slider(rows, "WEAPON SCALE", "scale", 0.45, 2.5, 0.05)

    weapon_settings_status = _label("Changes are previewed instantly.", 12, Color("c7dce5"))
    content.add_child(weapon_settings_status)

    var actions := HBoxContainer.new()
    actions.add_theme_constant_override("separation", 7)
    content.add_child(actions)

    var reset := _button("RESET", Vector2.ZERO, Vector2(105, 42))
    reset.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    reset.pressed.connect(_reset_weapon_settings)
    actions.add_child(reset)

    var save := _button("SAVE", Vector2.ZERO, Vector2(105, 42))
    save.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    save.pressed.connect(_save_weapon_settings)
    actions.add_child(save)

    var close := _button("BACK", Vector2.ZERO, Vector2(105, 42))
    close.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    close.pressed.connect(func(): weapon_settings_panel.visible = false)
    actions.add_child(close)

func _add_weapon_slider(parent: VBoxContainer, title: String, setting_key: String, minimum: float, maximum: float, step_value: float) -> void:
    var row := HBoxContainer.new()
    row.custom_minimum_size = Vector2(0, 37)
    row.add_theme_constant_override("separation", 7)
    parent.add_child(row)

    var name_label := _label(title, 11, Color("eaffff"))
    name_label.custom_minimum_size = Vector2(96, 0)
    row.add_child(name_label)

    var slider := HSlider.new()
    slider.min_value = minimum
    slider.max_value = maximum
    slider.step = step_value
    slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    slider.custom_minimum_size = Vector2(130, 28)
    slider.value = 0.0
    slider.value_changed.connect(_on_weapon_setting_changed.bind(setting_key))
    row.add_child(slider)
    weapon_settings_sliders[setting_key] = slider

    var value_label := _label("0.00", 11, Color("66f5ff"))
    value_label.custom_minimum_size = Vector2(46, 0)
    value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
    row.add_child(value_label)
    weapon_settings_value_labels[setting_key] = value_label

func _open_weapon_settings() -> void:
    menu_panel.visible = false
    lan_panel.visible = false
    weapon_settings_panel.visible = true
    _sync_weapon_settings()

func _get_weapon_settings() -> Dictionary:
    if is_instance_valid(weapon_view):
        return weapon_view.call("get_weapon_settings")
    return {
        "position": Vector3(-0.28, -0.48, -0.48),
        "rotation": Vector3(-2.0, 0.0, 0.0),
        "scale": 1.0
    }

func _sync_weapon_settings() -> void:
    var settings := _get_weapon_settings()
    var position_value: Vector3 = settings.get("position", Vector3(-0.28, -0.48, -0.48))
    var rotation_value: Vector3 = settings.get("rotation", Vector3(-2.0, 0.0, 0.0))
    var scale_value := float(settings.get("scale", 1.0))
    var values := {
        "position_x": position_value.x,
        "position_y": position_value.y,
        "position_z": position_value.z,
        "rotation_x": rotation_value.x,
        "rotation_y": rotation_value.y,
        "rotation_z": rotation_value.z,
        "scale": scale_value
    }
    for key in values:
        var slider := weapon_settings_sliders.get(key) as HSlider
        var value_label := weapon_settings_value_labels.get(key) as Label
        if is_instance_valid(slider):
            slider.set_value_no_signal(float(values[key]))
        if is_instance_valid(value_label):
            value_label.text = "%.2f" % float(values[key])

func _on_weapon_setting_changed(value: float, setting_key: String) -> void:
    if not is_instance_valid(weapon_view):
        return
    var settings := _get_weapon_settings()
    var position_value: Vector3 = settings.get("position", Vector3(-0.28, -0.48, -0.48))
    var rotation_value: Vector3 = settings.get("rotation", Vector3(-2.0, 0.0, 0.0))
    var scale_value := float(settings.get("scale", 1.0))

    match setting_key:
        "position_x": position_value.x = value
        "position_y": position_value.y = value
        "position_z": position_value.z = value
        "rotation_x": rotation_value.x = value
        "rotation_y": rotation_value.y = value
        "rotation_z": rotation_value.z = value
        "scale": scale_value = value

    weapon_view.call("set_weapon_transform", position_value, rotation_value, scale_value)
    var value_label := weapon_settings_value_labels.get(setting_key) as Label
    if is_instance_valid(value_label):
        value_label.text = "%.2f" % value
    if is_instance_valid(weapon_settings_status):
        weapon_settings_status.text = "Preview updated. Press SAVE to keep it."

func _save_weapon_settings() -> void:
    if is_instance_valid(weapon_view) and bool(weapon_view.call("save_weapon_settings")):
        weapon_settings_status.text = "WEAPON SETTINGS SAVED"

func _reset_weapon_settings() -> void:
    if is_instance_valid(weapon_view):
        weapon_view.call("reset_weapon_settings")
        _sync_weapon_settings()
        weapon_settings_status.text = "DEFAULT WEAPON VIEW RESTORED"

func _build_custom_controls_ui() -> void:
    custom_hint = _label("TAP A BUTTON TO SELECT, DRAG TO MOVE", 14, Color("ffffff"))
    custom_hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
    custom_hint.offset_left = -220
    custom_hint.offset_top = 16
    custom_hint.offset_right = 220
    custom_hint.offset_bottom = 42
    custom_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    custom_hint.z_index = 150
    custom_hint.visible = false
    add_child(custom_hint)

    custom_done_button = _button("DONE", Vector2.ZERO, Vector2(100, 42))
    custom_done_button.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
    custom_done_button.offset_left = -118
    custom_done_button.offset_top = 14
    custom_done_button.offset_right = -18
    custom_done_button.offset_bottom = 56
    custom_done_button.z_index = 170
    custom_done_button.visible = false
    custom_done_button.pressed.connect(_finish_custom_controls)
    add_child(custom_done_button)

    # Compact editor panel for the currently selected touch button.
    custom_settings_panel = PanelContainer.new()
    custom_settings_panel.name = "CustomButtonSettings"
    custom_settings_panel.position = Vector2(14.0, 138.0)
    custom_settings_panel.size = Vector2(260.0, 188.0)
    custom_settings_panel.z_index = 160
    custom_settings_panel.visible = false
    custom_settings_panel.add_theme_stylebox_override("panel", _panel_style())
    add_child(custom_settings_panel)

    var editor := VBoxContainer.new()
    editor.add_theme_constant_override("separation", 5)
    custom_settings_panel.add_child(editor)

    custom_selected_label = _label("EDITING: FIRE", 14, Color("66f5ff"))
    editor.add_child(custom_selected_label)

    var scale_row := HBoxContainer.new()
    editor.add_child(scale_row)
    scale_row.add_child(_label("SCALE", 13, Color("eaffff")))
    custom_scale_slider = HSlider.new()
    custom_scale_slider.min_value = 0.65
    custom_scale_slider.max_value = 1.8
    custom_scale_slider.step = 0.05
    custom_scale_slider.value = 1.0
    custom_scale_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    custom_scale_slider.custom_minimum_size = Vector2(118, 24)
    custom_scale_slider.value_changed.connect(_on_custom_scale_changed)
    scale_row.add_child(custom_scale_slider)
    custom_scale_value_label = _label("1.00x", 12, Color("d9faff"))
    scale_row.add_child(custom_scale_value_label)

    var opacity_row := HBoxContainer.new()
    editor.add_child(opacity_row)
    opacity_row.add_child(_label("OPACITY", 13, Color("eaffff")))
    custom_opacity_slider = HSlider.new()
    custom_opacity_slider.min_value = 0.15
    custom_opacity_slider.max_value = 1.0
    custom_opacity_slider.step = 0.05
    custom_opacity_slider.value = 1.0
    custom_opacity_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    custom_opacity_slider.custom_minimum_size = Vector2(118, 24)
    custom_opacity_slider.value_changed.connect(_on_custom_opacity_changed)
    opacity_row.add_child(custom_opacity_slider)
    custom_opacity_value_label = _label("100%", 12, Color("d9faff"))
    opacity_row.add_child(custom_opacity_value_label)

    var color_row := HBoxContainer.new()
    editor.add_child(color_row)
    color_row.add_child(_label("BUTTON COLOR", 13, Color("eaffff")))
    custom_color_picker = ColorPickerButton.new()
    custom_color_picker.color = Color("25eaff")
    custom_color_picker.custom_minimum_size = Vector2(84, 32)
    custom_color_picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    custom_color_picker.color_changed.connect(_on_custom_color_changed)
    color_row.add_child(custom_color_picker)

func _panel_style() -> StyleBoxFlat:
    var style := StyleBoxFlat.new()
    style.bg_color = Color(0.012, 0.035, 0.055, 0.97)
    style.border_color = Color("25eaff")
    style.set_border_width_all(2)
    style.set_corner_radius_all(12)
    style.content_margin_left = 16
    style.content_margin_right = 16
    style.content_margin_top = 14
    style.content_margin_bottom = 14
    style.shadow_color = Color(0.0, 0.8, 1.0, 0.22)
    style.shadow_size = 8
    return style

func _toggle_menu() -> void:
    fire_held = false
    menu_panel.visible = not menu_panel.visible
    if menu_panel.visible:
        lan_panel.visible = false
        weapon_settings_panel.visible = false

func _open_lan_panel() -> void:
    fire_held = false
    menu_panel.visible = false
    weapon_settings_panel.visible = false
    lan_panel.visible = true

func _begin_custom_controls() -> void:
    menu_panel.visible = false
    lan_panel.visible = false
    weapon_settings_panel.visible = false
    custom_mode = true
    menu_button.visible = false
    custom_done_button.visible = true
    custom_hint.visible = true
    custom_settings_panel.visible = true
    selected_custom_button = fire_button
    _sync_custom_editor()

func _finish_custom_controls() -> void:
    _save_custom_layout()
    custom_mode = false
    dragged_control = null
    custom_done_button.visible = false
    custom_hint.visible = false
    custom_settings_panel.visible = false
    selected_custom_button = null
    menu_button.visible = true

func _input(event: InputEvent) -> void:
    if custom_mode:
        if event is InputEventScreenTouch:
            if event.pressed:
                for control in custom_buttons:
                    if control.get_global_rect().has_point(event.position):
                        dragged_control = control
                        selected_custom_button = control as Button
                        _sync_custom_editor()
                        last_custom_touch = event.position
                        get_viewport().set_input_as_handled()
                        return
            elif dragged_control != null:
                dragged_control = null
                _save_custom_layout()
                get_viewport().set_input_as_handled()

        elif event is InputEventScreenDrag and dragged_control != null:
            var screen_drag := event as InputEventScreenDrag
            var drag_delta: Vector2 = screen_drag.position - last_custom_touch
            last_custom_touch = screen_drag.position
            dragged_control.offset_left += drag_delta.x
            dragged_control.offset_right += drag_delta.x
            dragged_control.offset_top += drag_delta.y
            dragged_control.offset_bottom += drag_delta.y
            get_viewport().set_input_as_handled()
        return

    if event is InputEventScreenTouch:
        if event.pressed and is_instance_valid(move_pad) and move_pad.get_global_rect().has_point(event.position):
            move_touch_index = event.index
            _update_movement_joystick(event.position)
            get_viewport().set_input_as_handled()
        elif not event.pressed and move_touch_index == event.index:
            move_touch_index = -1
            _reset_movement_joystick()
            get_viewport().set_input_as_handled()
    elif event is InputEventScreenDrag and event.index == move_touch_index:
        _update_movement_joystick(event.position)
        get_viewport().set_input_as_handled()

func _load_custom_layout() -> void:
    var config := ConfigFile.new()
    if config.load("user://custom_controls.cfg") != OK:
        return
    var buttons := {"fire": fire_button, "reload": reload_button, "heal": heal_button, "grenade": grenade_button}
    buttons["zoom"] = zoom_button
    for key in buttons:
        var control := buttons[key] as Button
        control.offset_left = float(config.get_value(key, "left", control.offset_left))
        control.offset_top = float(config.get_value(key, "top", control.offset_top))
        control.offset_right = float(config.get_value(key, "right", control.offset_right))
        control.offset_bottom = float(config.get_value(key, "bottom", control.offset_bottom))
        var saved_scale := float(config.get_value(key, "scale", 1.0))
        var saved_opacity := float(config.get_value(key, "opacity", 1.0))
        var saved_color: Color = config.get_value(key, "color", Color("25eaff"))
        _apply_custom_button_style(control, saved_color, saved_opacity, saved_scale)

func _save_custom_layout() -> void:
    var config := ConfigFile.new()
    var buttons := {"fire": fire_button, "reload": reload_button, "heal": heal_button, "grenade": grenade_button}
    buttons["zoom"] = zoom_button
    for key in buttons:
        var control := buttons[key] as Button
        config.set_value(key, "left", control.offset_left)
        config.set_value(key, "top", control.offset_top)
        config.set_value(key, "right", control.offset_right)
        config.set_value(key, "bottom", control.offset_bottom)
        config.set_value(key, "scale", control.scale.x)
        config.set_value(key, "opacity", control.modulate.a)
        config.set_value(key, "color", control.get_meta("custom_button_color", Color("25eaff")))
    var error := config.save("user://custom_controls.cfg")
    if error != OK:
        push_warning("Could not save custom touch controls: " + str(error))

func _sync_custom_editor() -> void:
    if not is_instance_valid(selected_custom_button):
        return
    if is_instance_valid(custom_selected_label):
        custom_selected_label.text = "EDITING: " + selected_custom_button.text
    if is_instance_valid(custom_scale_slider):
        custom_scale_slider.set_value_no_signal(selected_custom_button.scale.x)
        custom_scale_value_label.text = "%.2fx" % selected_custom_button.scale.x
    if is_instance_valid(custom_opacity_slider):
        custom_opacity_slider.set_value_no_signal(selected_custom_button.modulate.a)
        custom_opacity_value_label.text = "%d%%" % roundi(selected_custom_button.modulate.a * 100.0)
    if is_instance_valid(custom_color_picker):
        custom_color_picker.color = selected_custom_button.get_meta("custom_button_color", Color("25eaff"))

func _apply_custom_button_style(button: Button, button_color: Color, opacity: float, scale_value: float) -> void:
    if not is_instance_valid(button):
        return
    var safe_scale := clampf(scale_value, 0.65, 1.8)
    var safe_opacity := clampf(opacity, 0.15, 1.0)
    button.set_meta("custom_button_color", button_color)
    button.pivot_offset = button.size * 0.5
    button.scale = Vector2.ONE * safe_scale
    button.modulate = Color(1.0, 1.0, 1.0, safe_opacity)

    var normal := StyleBoxFlat.new()
    normal.bg_color = button_color.darkened(0.68)
    normal.bg_color.a = 0.94
    normal.border_color = button_color
    normal.set_border_width_all(2)
    normal.set_corner_radius_all(9)
    normal.shadow_color = Color(button_color.r, button_color.g, button_color.b, 0.16)
    normal.shadow_size = 4
    normal.content_margin_left = 8
    normal.content_margin_right = 8
    normal.content_margin_top = 5
    normal.content_margin_bottom = 5

    var hover := normal.duplicate() as StyleBoxFlat
    hover.bg_color = button_color.darkened(0.38)
    hover.bg_color.a = 0.98
    hover.border_color = button_color.lightened(0.22)

    var pressed := normal.duplicate() as StyleBoxFlat
    pressed.bg_color = button_color.darkened(0.18)
    pressed.bg_color.a = 1.0
    pressed.border_color = Color("ffffff")

    button.add_theme_stylebox_override("normal", normal)
    button.add_theme_stylebox_override("hover", hover)
    button.add_theme_stylebox_override("pressed", pressed)
    button.add_theme_stylebox_override("focus", normal)

func _on_custom_scale_changed(value: float) -> void:
    if not is_instance_valid(selected_custom_button):
        return
    selected_custom_button.pivot_offset = selected_custom_button.size * 0.5
    selected_custom_button.scale = Vector2.ONE * value
    custom_scale_value_label.text = "%.2fx" % value
    _save_custom_layout()

func _on_custom_opacity_changed(value: float) -> void:
    if not is_instance_valid(selected_custom_button):
        return
    var current_color: Color = selected_custom_button.get_meta("custom_button_color", Color("25eaff"))
    _apply_custom_button_style(selected_custom_button, current_color, value, selected_custom_button.scale.x)
    custom_opacity_value_label.text = "%d%%" % roundi(value * 100.0)
    _save_custom_layout()

func _on_custom_color_changed(value: Color) -> void:
    if not is_instance_valid(selected_custom_button):
        return
    _apply_custom_button_style(selected_custom_button, value, selected_custom_button.modulate.a, selected_custom_button.scale.x)
    _save_custom_layout()

func _label(text_value: String, font_size: int, color: Color) -> Label:
    var label := Label.new()
    label.text = text_value
    label.add_theme_font_size_override("font_size", font_size)
    label.add_theme_color_override("font_color", color)
    label.add_theme_color_override("font_shadow_color", Color.BLACK)
    label.add_theme_constant_override("shadow_offset_x", 1)
    label.add_theme_constant_override("shadow_offset_y", 2)
    return label

func _button(caption: String, at: Vector2, dimensions: Vector2, bottom_right := false) -> Button:
    var button := Button.new()
    button.text = caption
    button.position = at
    button.size = dimensions
    button.pivot_offset = dimensions * 0.5
    button.set_meta("custom_button_color", Color("25eaff"))
    if bottom_right:
        button.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
        button.offset_left = at.x
        button.offset_top = at.y
        button.offset_right = at.x + dimensions.x
        button.offset_bottom = at.y + dimensions.y
    button.add_theme_font_size_override("font_size", 18)
    button.add_theme_color_override("font_color", Color("eaffff"))
    button.add_theme_color_override("font_hover_color", Color("22e6ef"))

    var normal := StyleBoxFlat.new()
    normal.bg_color = Color(0.015, 0.045, 0.075, 0.91)
    normal.border_color = Color("25eaff")
    normal.set_border_width_all(2)
    normal.set_corner_radius_all(9)
    normal.shadow_color = Color(0.0, 0.85, 1.0, 0.18)
    normal.shadow_size = 4
    normal.content_margin_left = 8
    normal.content_margin_right = 8
    normal.content_margin_top = 5
    normal.content_margin_bottom = 5

    var hover := normal.duplicate() as StyleBoxFlat
    hover.bg_color = Color(0.02, 0.16, 0.21, 0.96)
    hover.border_color = Color("a4fbff")

    var pressed := normal.duplicate() as StyleBoxFlat
    pressed.bg_color = Color(0.0, 0.28, 0.34, 1.0)
    pressed.border_color = Color("ffffff")

    button.add_theme_stylebox_override("normal", normal)
    button.add_theme_stylebox_override("hover", hover)
    button.add_theme_stylebox_override("pressed", pressed)
    button.add_theme_stylebox_override("focus", normal)
    return button

func _process(delta: float) -> void:
    if fire_cooldown > 0.0:
        fire_cooldown = maxf(0.0, fire_cooldown - delta)
    if custom_mode or (is_instance_valid(menu_panel) and menu_panel.visible) or (is_instance_valid(lan_panel) and lan_panel.visible) or (is_instance_valid(weapon_settings_panel) and weapon_settings_panel.visible):
        fire_held = false
    elif fire_held and fire_cooldown <= 0.0:
        _fire()

    if motion_aim_enabled and is_instance_valid(combat_world):
        var gyro_rate := Input.get_gyroscope()
        if gyro_rate.length_squared() > 0.000001:
            combat_world.call("apply_gyro_aim", gyro_rate, delta)

    if recoil > 0.0:
        recoil = move_toward(recoil, 0.0, delta * 5.0)
        if is_instance_valid(weapon_view):
            weapon_view.offset_top = -500.0 + recoil * 10.0
            weapon_view.offset_bottom = 20.0 + recoil * 10.0
        _update_crosshair_position(Vector2(0.0, -recoil * 6.0))

    _sync_combat_world()

func _sync_combat_world() -> void:
    if not is_instance_valid(combat_world) or not is_instance_valid(network):
        return
    var host_position: Vector2 = network.call("get_host_player_position")
    var client_position: Vector2 = network.call("get_client_player_position")
    var local_position: Vector2 = network.call("get_local_player_position")
    var online := bool(network.call("is_online_match"))
    var local_is_host := bool(network.call("is_local_host"))
    combat_world.call("sync_match_state", host_position, client_position, local_position, online, local_is_host)

func _unhandled_input(event: InputEvent) -> void:
    if custom_mode or (lan_panel != null and lan_panel.visible) or (menu_panel != null and menu_panel.visible):
        return

    if event is InputEventScreenTouch:
        if event.pressed and event.position.x < size.x * 0.76:
            var touching_move_pad := is_instance_valid(move_pad) and Rect2(move_pad.global_position, move_pad.size).has_point(event.position)
            if not touching_move_pad:
                dragging_aim = true
                last_aim_touch = event.position
        elif not event.pressed:
            dragging_aim = false

    elif event is InputEventScreenDrag and dragging_aim:
        var drag_delta: Vector2 = event.position - last_aim_touch
        last_aim_touch = event.position
        if is_instance_valid(combat_world):
            combat_world.call("rotate_aim", drag_delta)

    elif event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
        if is_instance_valid(combat_world):
            combat_world.call("rotate_aim", event.relative)

func _update_crosshair_position(extra_offset: Vector2 = Vector2.ZERO) -> void:
    if not is_instance_valid(crosshair_h) or not is_instance_valid(crosshair_v):
        return
    var center := size * 0.5 + aim_offset + extra_offset
    crosshair_h.position = center - Vector2(14.0, 1.0)
    crosshair_v.position = center - Vector2(1.0, 14.0)

func _fire() -> void:
    if fire_cooldown > 0.0:
        return
    if not is_instance_valid(network):
        return
    var aim_direction := Vector3(0.0, 0.0, -1.0)
    if is_instance_valid(combat_world):
        aim_direction = combat_world.call("get_aim_direction")
    var accepted: bool = bool(network.call("request_fire", aim_direction))
    if not accepted:
        fire_cooldown = 0.16
        return
    fire_cooldown = 0.115
    recoil = minf(recoil + 1.0, 3.0)
    if is_instance_valid(weapon_view):
        weapon_view.call("play_recoil")

func _reload() -> void:
    if not is_instance_valid(network):
        return
    network.call("request_reload")

func _on_shot_feedback(hit: bool, zone: String, damage: int) -> void:
    var marker_color := Color("ffdc67") if hit else Color("b4ffff")
    if is_instance_valid(crosshair_h):
        crosshair_h.color = marker_color
    if is_instance_valid(crosshair_v):
        crosshair_v.color = marker_color
    if is_instance_valid(grenade_feedback_label):
        if hit:
            grenade_feedback_label.text = ("HEADSHOT  -%d HP" % damage) if zone == "head" else ("HIT  -%d HP" % damage)
        else:
            grenade_feedback_label.text = "MISS"
        grenade_feedback_label.modulate.a = 1.0
        var feedback_tween := create_tween()
        feedback_tween.tween_interval(0.55)
        feedback_tween.tween_property(grenade_feedback_label, "modulate:a", 0.0, 0.25)
        feedback_tween.finished.connect(func():
            if is_instance_valid(grenade_feedback_label):
                grenade_feedback_label.text = ""
                grenade_feedback_label.modulate.a = 1.0
            if is_instance_valid(crosshair_h):
                crosshair_h.color = Color("b4ffff")
            if is_instance_valid(crosshair_v):
                crosshair_v.color = Color("b4ffff")
        )

func _on_network_action_confirmed(action: String, accepted: bool) -> void:
    if action == "fire":
        if accepted:
            _play_sound(fire_audio)
        else:
            fire_cooldown = maxf(fire_cooldown, 0.16)
        return
    if not accepted:
        return
    if action == "reload":
        _play_sound(reload_audio)
        if is_instance_valid(weapon_view):
            weapon_view.call("play_reload")

func _heal() -> void:
    if is_instance_valid(network):
        network.call("request_medkit")

func _on_status_updated(message: String) -> void:
    if is_instance_valid(lan_status_label):
        lan_status_label.text = message

func _on_health_updated(local_value: int, enemy_value: int, online: bool) -> void:
    if is_instance_valid(health_label):
        health_label.text = "HEALTH %03d" % local_value
    if is_instance_valid(health_bar):
        health_bar.value = local_value
        var next_color_state := 0 if local_value > 50 else (1 if local_value > 25 else 2)
        if next_color_state != health_color_state:
            health_color_state = next_color_state
            var fill := StyleBoxFlat.new()
            fill.bg_color = Color("38e78c") if health_color_state == 0 else (Color("ffca55") if health_color_state == 1 else Color("ff5d68"))
            fill.set_corner_radius_all(5)
            health_bar.add_theme_stylebox_override("fill", fill)
    if is_instance_valid(enemy_label):
        enemy_label.text = ("ENEMY HP %03d" % enemy_value) if online else ("TARGET HP %03d" % enemy_value)

func _on_ammo_updated(magazine: int, reserve: int, reloading: bool, reload_seconds: float) -> void:
    if not is_instance_valid(ammo_label):
        return
    if reloading:
        ammo_label.text = "RELOADING  %.1f" % reload_seconds
    else:
        ammo_label.text = "AMMO  %02d / %03d" % [magazine, reserve]

func _on_medkit_updated(ready: bool, cooldown_seconds: float) -> void:
    if not is_instance_valid(heal_button):
        return
    heal_button.disabled = not ready
    if ready:
        heal_button.text = "HEAL +35"
    elif cooldown_seconds > 0.0:
        heal_button.text = "HEAL %.0fs" % ceilf(cooldown_seconds)
    else:
        heal_button.text = "HEAL"

func _notification(what: int) -> void:
    if what == NOTIFICATION_RESIZED:
        _update_crosshair_position()
        _update_zoom_state()
    if what == NOTIFICATION_WM_GO_BACK_REQUEST:
        fire_held = false
        move_touch_index = -1
        _reset_movement_joystick()
        if network != null:
            network.call("leave_game")
        if is_instance_valid(lan_panel):
            lan_panel.visible = false
        if is_instance_valid(menu_panel):
            menu_panel.visible = false
        if is_instance_valid(weapon_settings_panel):
            weapon_settings_panel.visible = false
        if custom_mode:
            _finish_custom_controls()
