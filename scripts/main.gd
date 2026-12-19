extends Control

const CameraFeedScript = preload("res://scripts/camera_feed.gd")
const NetworkBattleScript = preload("res://scripts/network_battle.gd")
const WeaponViewScript = preload("res://scripts/weapon_view.gd")
const FIRE_SOUND_STREAM = preload("res://sound/pistol-sound-effect_zejYI9w.mp3")
const RELOAD_SOUND_STREAM = preload("res://sound/reload-gun-sound_CpHCnmK.mp3")

var camera_view: TextureRect
var crosshair_h: ColorRect
var crosshair_v: ColorRect
var ammo_label: Label
var health_label: Label
var health_bar: ProgressBar
var enemy_label: Label
var lan_status_label: Label
var ip_input: LineEdit
var weapon_view: Control
var menu_button: Button
var menu_panel: PanelContainer
var lan_panel: PanelContainer
var network: Node

var fire_button: Button
var reload_button: Button
var heal_button: Button
var custom_done_button: Button
var custom_hint: Label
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
var startup_fallback: CanvasLayer
var startup_status: Label
var pending_optional_components := 0

func _ready() -> void:
    Engine.max_fps = 60
    startup_fallback = get_node_or_null("StartupFallback") as CanvasLayer
    if is_instance_valid(startup_fallback):
        startup_status = startup_fallback.get_node_or_null("Background/Status") as Label
        _set_startup_status("BUILDING GAME INTERFACE...")

    _build_interface()
    _setup_audio()

    network = NetworkBattleScript.new()
    network.name = "NetworkBattle"
    add_child(network)
    network.status_updated.connect(_on_status_updated)
    network.health_updated.connect(_on_health_updated)
    network.ammo_updated.connect(_on_ammo_updated)
    network.medkit_updated.connect(_on_medkit_updated)

    _load_custom_layout()
    _on_status_updated("LAN: OFFLINE")
    _on_health_updated(100, -1, false)
    _on_ammo_updated(30, 120, false, 0.0)
    _on_medkit_updated(false, 0.0)

    # Camera startup and 3D view-model construction must not block HUD creation.
    pending_optional_components = 2
    call_deferred("_attach_camera_feed")
    call_deferred("_attach_weapon_view")

func _set_startup_status(message: String) -> void:
    if is_instance_valid(startup_status):
        startup_status.text = message

func _optional_component_ready() -> void:
    pending_optional_components -= 1
    if pending_optional_components <= 0 and is_instance_valid(startup_fallback):
        startup_fallback.queue_free()
        startup_fallback = null
        startup_status = null

func _attach_camera_feed() -> void:
    if is_instance_valid(camera_view):
        return
    _set_startup_status("STARTING REAR CAMERA...")
    camera_view = CameraFeedScript.new()
    camera_view.name = "CameraFeed"
    camera_view.z_index = -100
    add_child(camera_view)
    _optional_component_ready()

func _attach_weapon_view() -> void:
    if is_instance_valid(weapon_view):
        return
    _set_startup_status("LOADING 3D FIRST-PERSON WEAPON...")
    weapon_view = WeaponViewScript.new()
    weapon_view.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
    weapon_view.offset_left = -510
    weapon_view.offset_top = -440
    weapon_view.offset_right = 18
    weapon_view.offset_bottom = 20
    weapon_view.z_index = 15
    add_child(weapon_view)
    _optional_component_ready()

func _build_interface() -> void:
    var fallback_background := ColorRect.new()
    fallback_background.color = Color("101923")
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
    fire_button.pressed.connect(_fire)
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

    custom_buttons = [fire_button, reload_button, heal_button, zoom_button]
    _build_menu()
    _build_lan_panel()
    _build_custom_controls_ui()
    _build_zoom_scope()
    _update_crosshair_position()

func _setup_audio() -> void:
    fire_audio = AudioStreamPlayer.new()
    fire_audio.name = "FireSound"
    fire_audio.stream = FIRE_SOUND_STREAM
    fire_audio.volume_db = -4.0
    add_child(fire_audio)

    reload_audio = AudioStreamPlayer.new()
    reload_audio.name = "ReloadSound"
    reload_audio.stream = RELOAD_SOUND_STREAM
    reload_audio.volume_db = -3.0
    add_child(reload_audio)

func _play_sound(player: AudioStreamPlayer) -> void:
    if not is_instance_valid(player):
        return
    player.stop()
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
    scope_style.bg_color = Color(0.0, 0.0, 0.0, 0.78)
    scope_style.border_color = Color("d9fbff")
    scope_style.set_border_width_all(4)
    scope_style.set_corner_radius_all(5)
    scope_style.shadow_color = Color(0.0, 0.0, 0.0, 0.65)
    scope_style.shadow_size = 12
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
    if is_instance_valid(camera_view):
        camera_view.pivot_offset = camera_view.size * 0.5
        var magnification := 1.7 if zoom_enabled else 1.0
        camera_view.scale = Vector2(magnification, magnification)

    if is_instance_valid(zoom_scope_panel):
        zoom_scope_panel.visible = zoom_enabled
    if is_instance_valid(crosshair_h):
        crosshair_h.visible = not zoom_enabled
    if is_instance_valid(crosshair_v):
        crosshair_v.visible = not zoom_enabled
    if is_instance_valid(zoom_button):
        zoom_button.text = "ZOOM ON" if zoom_enabled else "ZOOM x2"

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
    menu_panel.offset_bottom = 230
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

    var custom := _button("CUSTOM CONTROLS", Vector2.ZERO, Vector2(240, 44))
    custom.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    custom.pressed.connect(_begin_custom_controls)
    content.add_child(custom)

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

func _build_custom_controls_ui() -> void:
    custom_hint = _label("DRAG FIRE / RELOAD / HEAL TO MOVE THEM", 15, Color("ffffff"))
    custom_hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
    custom_hint.offset_left = -220
    custom_hint.offset_top = 16
    custom_hint.offset_right = 220
    custom_hint.offset_bottom = 44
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
    custom_done_button.z_index = 160
    custom_done_button.visible = false
    custom_done_button.pressed.connect(_finish_custom_controls)
    add_child(custom_done_button)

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
    menu_panel.visible = not menu_panel.visible
    if menu_panel.visible:
        lan_panel.visible = false

func _open_lan_panel() -> void:
    menu_panel.visible = false
    lan_panel.visible = true

func _begin_custom_controls() -> void:
    menu_panel.visible = false
    lan_panel.visible = false
    custom_mode = true
    menu_button.visible = false
    custom_done_button.visible = true
    custom_hint.visible = true

func _finish_custom_controls() -> void:
    _save_custom_layout()
    custom_mode = false
    dragged_control = null
    custom_done_button.visible = false
    custom_hint.visible = false
    menu_button.visible = true

func _input(event: InputEvent) -> void:
    if not custom_mode:
        return

    if event is InputEventScreenTouch:
        if event.pressed:
            for control in custom_buttons:
                if control.get_global_rect().has_point(event.position):
                    dragged_control = control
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

func _load_custom_layout() -> void:
    var config := ConfigFile.new()
    if config.load("user://custom_controls.cfg") != OK:
        return
    var buttons := {"fire": fire_button, "reload": reload_button, "heal": heal_button}
    buttons["zoom"] = zoom_button
    for key in buttons:
        var control: Control = buttons[key]
        control.offset_left = float(config.get_value(key, "left", control.offset_left))
        control.offset_top = float(config.get_value(key, "top", control.offset_top))
        control.offset_right = float(config.get_value(key, "right", control.offset_right))
        control.offset_bottom = float(config.get_value(key, "bottom", control.offset_bottom))

func _save_custom_layout() -> void:
    var config := ConfigFile.new()
    var buttons := {"fire": fire_button, "reload": reload_button, "heal": heal_button}
    buttons["zoom"] = zoom_button
    for key in buttons:
        var control: Control = buttons[key]
        config.set_value(key, "left", control.offset_left)
        config.set_value(key, "top", control.offset_top)
        config.set_value(key, "right", control.offset_right)
        config.set_value(key, "bottom", control.offset_bottom)
    var error := config.save("user://custom_controls.cfg")
    if error != OK:
        push_warning("Could not save custom touch controls: " + str(error))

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

    if recoil > 0.0:
        recoil = move_toward(recoil, 0.0, delta * 5.0)
        if is_instance_valid(weapon_view):
            weapon_view.offset_top = -440.0 + recoil * 10.0
            weapon_view.offset_bottom = 20.0 + recoil * 10.0
        _update_crosshair_position(Vector2(0.0, -recoil * 6.0))

func _unhandled_input(event: InputEvent) -> void:
    if custom_mode or (lan_panel != null and lan_panel.visible) or (menu_panel != null and menu_panel.visible):
        return

    if event is InputEventScreenTouch:
        if event.pressed and event.position.x < size.x * 0.76:
            dragging_aim = true
            last_aim_touch = event.position
        elif not event.pressed:
            dragging_aim = false

    elif event is InputEventScreenDrag and dragging_aim:
        var drag_delta: Vector2 = event.position - last_aim_touch
        last_aim_touch = event.position
        aim_offset += drag_delta * 0.55
        aim_offset.x = clampf(aim_offset.x, -size.x * 0.3, size.x * 0.3)
        aim_offset.y = clampf(aim_offset.y, -size.y * 0.25, size.y * 0.25)
        _update_crosshair_position()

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
    var accepted: bool = bool(network.call("request_fire"))
    if not accepted:
        return
    fire_cooldown = 0.12
    recoil = minf(recoil + 1.0, 3.0)
    _play_sound(fire_audio)
    if is_instance_valid(weapon_view):
        weapon_view.call("play_recoil")

func _reload() -> void:
    if not is_instance_valid(network):
        return
    var accepted: bool = bool(network.call("request_reload"))
    if accepted:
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
        var fill := StyleBoxFlat.new()
        fill.bg_color = Color("38e78c") if local_value > 50 else (Color("ffca55") if local_value > 25 else Color("ff5d68"))
        fill.set_corner_radius_all(5)
        health_bar.add_theme_stylebox_override("fill", fill)
    if is_instance_valid(enemy_label):
        enemy_label.text = ("ENEMY HP %03d" % enemy_value) if online else "LAN PRACTICE"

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
        if network != null:
            network.call("leave_game")
        if is_instance_valid(lan_panel):
            lan_panel.visible = false
        if is_instance_valid(menu_panel):
            menu_panel.visible = false
        if custom_mode:
            _finish_custom_controls()
