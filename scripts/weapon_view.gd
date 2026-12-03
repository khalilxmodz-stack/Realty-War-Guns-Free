extends Control

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _draw() -> void:
	var dark := Color("111923")
	var steel := Color("34495b")
	var light := Color("71899b")
	var cyan := Color("22e6ef")
	var shadow := Color(0.02, 0.04, 0.07, 0.9)
	# Fictional energy rifle silhouette.
	draw_colored_polygon(PackedVector2Array([Vector2(82, 105), Vector2(270, 75), Vector2(300, 112), Vector2(286, 180), Vector2(120, 192), Vector2(78, 158)]), shadow)
	draw_rect(Rect2(110, 98, 188, 66), dark)
	draw_rect(Rect2(170, 76, 125, 24), steel)
	draw_rect(Rect2(248, 58, 68, 18), light)
	draw_rect(Rect2(284, 52, 58, 12), cyan)
	draw_rect(Rect2(142, 110, 108, 38), steel)
	draw_rect(Rect2(157, 118, 78, 22), cyan)
	draw_rect(Rect2(102, 155, 58, 25), light)
	draw_colored_polygon(PackedVector2Array([Vector2(188, 158), Vector2(245, 154), Vector2(230, 236), Vector2(190, 228)]), dark)
	draw_rect(Rect2(196, 177, 31, 10), steel)
	draw_rect(Rect2(265, 114, 44, 17), light)
	draw_rect(Rect2(273, 119, 29, 7), cyan)
	draw_line(Vector2(88, 102), Vector2(270, 72), Color(0.5, 0.8, 0.9, 0.5), 2.0)
