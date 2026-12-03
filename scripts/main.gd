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
var status_label: Label
var ip_input: LineEdit
var weapon_view: Control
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
	_build_interface()
	network = NetworkBattleScript.new()
	add_child(network)
	network.status_updated.connect(_on_status_updated)
	network.health_updated.connect(_on_health_updated)
	_update_ammo()
	_on_status_updated("LAN: OFFLINE")
	_on_health_updated(100, 100, false)

func _build_interface() -> void:
	camera_view = CameraFeedScript.new()
	camera_view.name = "CameraFeed"
	add_child(camera_view)
	camera_view.z_index = -10

	var shade := ColorRect.new()
	shade.color = Color(0.01, 0.03, 0.06, 0.18)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)

	var title := _label("REALTY // WAR GUNS", 22, Color("66f5ff"))
	title.position = Vector2(18, 18)
	title.size = Vector2(340, 34)
	add_child(title)

	status_label = _label("LAN: OFFLINE", 15, Color("d9faff"))
	status_label.position = Vector2(18, 55)
	status_label.size = Vector2(340, 28)
	add_child(status_label)

	health_label = _label("YOU HP 100", 18, Color("8cffbd"))
	health_label.position = Vector2(18, 95)
	health_label.size = Vector2(190, 30)
	add_child(health_label)
	enemy_label = _label("ENEMY --", 18, Color("ffb0a8"))
	enemy_label.position = Vector2(18, 128)
	enemy_label.size = Vector2(220, 30)
	add_child(enemy_label)

	# Draw the crosshair from two rectangles: no font glyph or missing-character box.
	crosshair_h = ColorRect.new()
	crosshair_h.color = Color("7fffff")
	crosshair_h.size = Vector2(30, 3)
	crosshair_h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	crosshair_h.z_index = 20
	add_child(crosshair_h)

	crosshair_v = ColorRect.new()
	crosshair_v.color = Color("7fffff")
	crosshair_v.size = Vector2(3, 30)
	crosshair_v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	crosshair_v.z_index = 20
	add_child(crosshair_v)
	_update_crosshair_position()

	weapon_view = WeaponViewScript.new()
	weapon_view.position = Vector2(size.x - 350, size.y - 275)
	weapon_view.size = Vector2(350, 260)
	weapon_view.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	weapon_view.offset_left = -350
	weapon_view.offset_top = -275
	weapon_view.offset_right = 0
	weapon_view.offset_bottom = 0
	add_child(weapon_view)

	ammo_label = _label("", 17, Color("7fffff"))
	ammo_label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	ammo_label.offset_left = 18
	ammo_label.offset_top = -88
	ammo_label.offset_right = 250
	ammo_label.offset_bottom = -54
	add_child(ammo_label)

	var fire := _button("FIRE", Vector2(-164, -182), Vector2(142, 82), true)
	fire.pressed.connect(_fire)
	add_child(fire)
	var reload := _button("RELOAD", Vector2(-164, -88), Vector2(142, 58), true)
	reload.pressed.connect(_reload)
	add_child(reload)

	ip_input = LineEdit.new()
	ip_input.placeholder_text = "Host IPv4 (e.g. 192.168.1.5)"
	ip_input.position = Vector2(18, size.y - 190)
	ip_input.size = Vector2(270, 42)
	ip_input.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	ip_input.offset_left = 18
	ip_input.offset_top = -190
	ip_input.offset_right = 300
	ip_input.offset_bottom = -148
	ip_input.add_theme_font_size_override("font_size", 15)
	add_child(ip_input)

	var host := _button("HOST", Vector2(18, -140), Vector2(84, 42))
	host.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	host.offset_left = 18
	host.offset_top = -140
	host.offset_right = 102
	host.offset_bottom = -98
	host.pressed.connect(func(): network.start_host())
	add_child(host)

	var join := _button("JOIN", Vector2(110, -140), Vector2(84, 42))
	join.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	join.offset_left = 110
	join.offset_top = -140
	join.offset_right = 194
	join.offset_bottom = -98
	join.pressed.connect(func(): network.join_host(ip_input.text))
	add_child(join)

	var leave := _button("LEAVE", Vector2(202, -140), Vector2(86, 42))
	leave.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	leave.offset_left = 202
	leave.offset_top = -140
	leave.offset_right = 288
	leave.offset_bottom = -98
	leave.pressed.connect(func(): network.leave_game())
	add_child(leave)

	var copy_log := _button("COPY LOG", Vector2(18, -52), Vector2(132, 38))
	copy_log.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	copy_log.offset_left = 18
	copy_log.offset_top = -52
	copy_log.offset_right = 150
	copy_log.offset_bottom = -14
	copy_log.pressed.connect(_copy_camera_log)
	add_child(copy_log)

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
	button.add_theme_font_size_override("font_size", 19)
	button.add_theme_color_override("font_color", Color("eaffff"))
	button.add_theme_color_override("font_hover_color", Color("22e6ef"))
	button.add_theme_font_size_override("font_size", 19)

	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.015, 0.045, 0.075, 0.88)
	normal.border_color = Color("25eaff")
	normal.set_border_width_all(2)
	normal.set_corner_radius_all(9)
	normal.shadow_color = Color(0.0, 0.85, 1.0, 0.22)
	normal.shadow_size = 5
	normal.content_margin_left = 8
	normal.content_margin_right = 8
	normal.content_margin_top = 5
	normal.content_margin_bottom = 5

	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color(0.02, 0.16, 0.21, 0.96)
	hover.border_color = Color("a4fbff")
	hover.shadow_size = 9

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
		weapon_view.position.y = size.y - 275 + recoil * 12.0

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
		weapon_view.position.x = size.x - 350 + aim_offset.x * 0.12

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
	weapon_view.play_recoil()
	network.register_local_shot()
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
	if is_instance_valid(status_label):
		status_label.text = message

func _on_health_updated(local_value: int, enemy_value: int, online: bool) -> void:
	if is_instance_valid(health_label):
		health_label.text = "YOU HP %03d" % local_value
		enemy_label.text = ("ENEMY HP %03d" % enemy_value) if online else "ENEMY --"


func _copy_camera_log() -> void:
	if not is_instance_valid(camera_view):
		return
	var log_text: String = camera_view.get_diagnostic_log()
	DisplayServer.clipboard_set(log_text)
	var log_path: String = camera_view.get_diagnostic_log_path()
	if is_instance_valid(status_label):
		status_label.text = "LOG SAVED + COPIED"
	print("Camera diagnostic log saved at: ", log_path)

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if network != null:
			network.leave_game()
