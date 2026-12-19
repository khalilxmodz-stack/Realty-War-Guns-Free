extends Control

const CameraFeedScript = preload("res://scripts/camera_feed.gd")
const NetworkBattleScript = preload("res://scripts/network_battle.gd")
const WeaponViewScript = preload("res://scripts/weapon_view.gd")

var camera_view: TextureRect
var crosshair_h: ColorRect
var crosshair_v: ColorRect
var ammo_label: Label
var health_label: Label
var enemy_label: Label
var lan_status_label: Label
var ip_input: LineEdit
var weapon_view: Control
var menu_button: Button
var menu_panel: PanelContainer
var lan_panel: PanelContainer
var network: Node

var magazine := 30
var reserve_cells := 120
var fire_cooldown := 0.0
var reloading := false
var reload_left := 0.0
var recoil := 0.0
var aim_offset := Vector2.ZERO
var dragging := false
var last_touch := Vector2.ZERO

func _ready() -> void:
    Engine.max_fps = 60
    _build_interface()
    network = NetworkBattleScript.new()
    add_child(network)
    network.status_updated.connect(_on_status_updated)
    network.health_updated.connect(_on_health_updated)
    _update_ammo()
    _on_status_updated("LAN: OFFLINE")
    _on_health_updated(100, 100, false)
    _update_crosshair_position()

func _build_interface() -> void:
    camera_view = CameraFeedScript.new()
    camera_view.name = "CameraFeed"
    camera_view.z_index = -100
    add_child(camera_view)

    var shade := ColorRect.new()
    shade.color = Color(0.01, 0.025, 0.045, 0.10)
    shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
    shade.z_index = -90
    add_child(shade)

    var title := _label("REALTY // WAR GUNS", 22, Color("66f5ff"))
    title.position = Vector2(18, 18)
    title.size = Vector2(340, 34)
    title.z_index = 10
    add_child(title)

    health_label = _label("YOU HP 100", 18, Color("8cffbd"))
    health_label.position = Vector2(18, 58)
    health_label.size = Vector2(190, 30)
    health_label.z_index = 10
    add_child(health_label)

    enemy_label = _label("ENEMY --", 18, Color("ffb0a8"))
    enemy_label.position = Vector2(18, 91)
    enemy_label.size = Vector2(220, 30)
    enemy_label.z_index = 10
    add_child(enemy_label)

    crosshair_h = ColorRect.new()
    crosshair_h.color = Color("7fffff")
    crosshair_h.size = Vector2(30, 3)
    crosshair_h.mouse_filter = Control.MOUSE_FILTER_IGNORE
    crosshair_h.z_index = 30
    add_child(crosshair_h)

    crosshair_v = ColorRect.new()
    crosshair_v.color = Color("7fffff")
    crosshair_v.size = Vector2(3, 30)
    crosshair_v.mouse_filter = Control.MOUSE_FILTER_IGNORE
    crosshair_v.z_index = 30
    add_child(crosshair_v)

    weapon_view = WeaponViewScript.new()
    weapon_view.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
    weapon_view.offset_left = -430
    weapon_view.offset_top = -315
    weapon_view.offset_right = -12
    weapon_view.offset_bottom = -12
    weapon_view.z_index = 15
    add_child(weapon_view)

    ammo_label = _label("", 17, Color("7fffff"))
    ammo_label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
    ammo_label.offset_left = 18
    ammo_label.offset_top = -52
    ammo_label.offset_right = 250
    ammo_label.offset_bottom = -18
    ammo_label.z_index = 20
    add_child(ammo_label)

    var fire := _button("FIRE", Vector2(-164, -182), Vector2(142, 82), true)
    fire.z_index = 25
    fire.pressed.connect(_fire)
    add_child(fire)

    var reload := _button("RELOAD", Vector2(-164, -88), Vector2(142, 58), true)
    reload.z_index = 25
    reload.pressed.connect(_reload)
    add_child(reload)

    _build_menu()
    _build_lan_panel()

func _build_menu() -> void:
    menu_button = _button("MENU", Vector2.ZERO, Vector2(132, 48))
    menu_button.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
    menu_button.offset_left = -150
    menu_button.offset_top = 16
    menu_button.offset_right = -18
    menu_button.offset_bottom = 64
    menu_button.z_index = 90
    menu_button.pressed.connect(_toggle_menu)
    add_child(menu_button)

    menu_panel = PanelContainer.new()
    menu_panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
    menu_panel.offset_left = -292
    menu_panel.offset_top = 72
    menu_panel.offset_right = -18
    menu_panel.offset_bottom = 180
    menu_panel.add_theme_stylebox_override("panel", _panel_style())
    menu_panel.z_index = 100
    menu_panel.mouse_filter = Control.MOUSE_FILTER_STOP
    menu_panel.visible = false
    add_child(menu_panel)

    var content := VBoxContainer.new()
    content.add_theme_constant_override("separation", 10)
    menu_panel.add_child(content)

    var heading := _label("GAME MENU", 17, Color("66f5ff"))
    content.add_child(heading)

    var multiplayer := _button("LAN MULTIPLAYER", Vector2.ZERO, Vector2(240, 46))
    multiplayer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    multiplayer.pressed.connect(_open_lan_panel)
    content.add_child(multiplayer)

    var close := _button("CLOSE", Vector2.ZERO, Vector2(240, 40))
    close.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    close.pressed.connect(func(): menu_panel.visible = false)
    content.add_child(close)

func _build_lan_panel() -> void:
    lan_panel = PanelContainer.new()
    lan_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
    lan_panel.offset_left = -218
    lan_panel.offset_top = -145
    lan_panel.offset_right = 218
    lan_panel.offset_bottom = 145
    lan_panel.add_theme_stylebox_override("panel", _panel_style())
    lan_panel.z_index = 110
    lan_panel.mouse_filter = Control.MOUSE_FILTER_STOP
    lan_panel.visible = false
    add_child(lan_panel)

    var content := VBoxContainer.new()
    content.add_theme_constant_override("separation", 12)
    lan_panel.add_child(content)

    var heading := _label("LAN MULTIPLAYER", 21, Color("66f5ff"))
    content.add_child(heading)

    lan_status_label = _label("LAN: OFFLINE", 15, Color("d9faff"))
    content.add_child(lan_status_label)

    ip_input = LineEdit.new()
    ip_input.placeholder_text = "Host IPv4 (e.g. 192.168.1.5)"
    ip_input.custom_minimum_size = Vector2(0, 46)
    ip_input.add_theme_font_size_override("font_size", 16)
    content.add_child(ip_input)

    var actions := HBoxContainer.new()
    actions.add_theme_constant_override("separation", 8)
    content.add_child(actions)

    var host := _button("HOST", Vector2.ZERO, Vector2(112, 48))
    host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    host.pressed.connect(func(): network.call("start_host"))
    actions.add_child(host)

    var join := _button("JOIN", Vector2.ZERO, Vector2(112, 48))
    join.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    join.pressed.connect(func(): network.call("join_host", ip_input.text))
    actions.add_child(join)

    var leave := _button("LEAVE", Vector2.ZERO, Vector2(112, 48))
    leave.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    leave.pressed.connect(func(): network.call("leave_game"))
    actions.add_child(leave)

    var back := _button("BACK TO GAME", Vector2.ZERO, Vector2(180, 42))
    back.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    back.pressed.connect(func(): lan_panel.visible = false)
    content.add_child(back)

func _panel_style() -> StyleBoxFlat:
    var style := StyleBoxFlat.new()
    style.bg_color = Color(0.012, 0.035, 0.055, 0.96)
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
    normal.bg_color = Color(0.015, 0.045, 0.075, 0.90)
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

    if reloading:
        reload_left -= delta
        if reload_left <= 0.0:
            var needed := 30 - magazine
            var transfer := mini(needed, reserve_cells)
            magazine += transfer
            reserve_cells -= transfer
            reloading = false
            _update_ammo()

    if recoil > 0.0:
        recoil = move_toward(recoil, 0.0, delta * 5.0)
        _update_crosshair_position(Vector2(0.0, -recoil * 8.0))
        weapon_view.offset_top = -315.0 + recoil * 10.0
        weapon_view.offset_bottom = -12.0 + recoil * 10.0

func _unhandled_input(event: InputEvent) -> void:
    if event is InputEventScreenTouch:
        if event.pressed and event.position.x < size.x * 0.78:
            dragging = true
            last_touch = event.position
        elif not event.pressed:
            dragging = false
    elif event is InputEventScreenDrag and dragging:
        var drag_delta: Vector2 = event.position - last_touch
        last_touch = event.position
        aim_offset += drag_delta * 0.65
        aim_offset.x = clampf(aim_offset.x, -size.x * 0.3, size.x * 0.3)
        aim_offset.y = clampf(aim_offset.y, -size.y * 0.25, size.y * 0.25)
        _update_crosshair_position()
        weapon_view.offset_left = -430.0 + aim_offset.x * 0.12

func _update_crosshair_position(extra_offset: Vector2 = Vector2.ZERO) -> void:
    if not is_instance_valid(crosshair_h) or not is_instance_valid(crosshair_v):
        return
    var center := size * 0.5 + aim_offset + extra_offset
    crosshair_h.position = center - Vector2(15.0, 1.5)
    crosshair_v.position = center - Vector2(1.5, 15.0)

func _fire() -> void:
    if reloading or fire_cooldown > 0.0:
        return
    if magazine <= 0:
        ammo_label.text = "EMPTY // RELOAD"
        return
    magazine -= 1
    fire_cooldown = 0.14
    recoil = minf(recoil + 1.0, 3.0)
    weapon_view.call("play_recoil")
    network.call("register_local_shot")
    _update_ammo()

func _reload() -> void:
    if reloading or magazine >= 30 or reserve_cells <= 0:
        return
    reloading = true
    reload_left = 1.15
    ammo_label.text = "RELOADING..."

func _update_ammo() -> void:
    ammo_label.text = "ENERGY  %02d / %03d" % [magazine, reserve_cells]

func _on_status_updated(message: String) -> void:
    if is_instance_valid(lan_status_label):
        lan_status_label.text = message

func _on_health_updated(local_value: int, enemy_value: int, online: bool) -> void:
    if is_instance_valid(health_label):
        health_label.text = "YOU HP %03d" % local_value
    if is_instance_valid(enemy_label):
        enemy_label.text = ("ENEMY HP %03d" % enemy_value) if online else "ENEMY --"

func _notification(what: int) -> void:
    if what == NOTIFICATION_RESIZED:
        _update_crosshair_position()
    if what == NOTIFICATION_WM_GO_BACK_REQUEST:
        if network != null:
            network.call("leave_game")
        if is_instance_valid(lan_panel):
            lan_panel.visible = false
        if is_instance_valid(menu_panel):
            menu_panel.visible = false
