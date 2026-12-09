class_name CafeFloor
extends Node2D

var _rain_offset: float = 0.0
var _sun_phase: float = 0.0


func _process(delta: float) -> void:
	_rain_offset = fmod(_rain_offset + delta * 260.0, 140.0)
	_sun_phase += delta * 1.4
	queue_redraw()


func _draw() -> void:
	# Warm wood floor base
	draw_rect(Rect2(0, 0, 1280, 720), Color(0.28, 0.20, 0.15), true)

	# Horizontal wooden floor planks
	for y in range(160, 720, 36):
		draw_line(Vector2(0, y), Vector2(1280, y), Color(0.22, 0.15, 0.11, 0.65), 2.0)

	# Back cafe wall
	draw_rect(Rect2(0, 56, 1280, 124), Color(0.36, 0.27, 0.22), true)
	draw_rect(Rect2(0, 174, 1280, 8), Color(0.21, 0.14, 0.10), true)

	# Cozy cafe window (center-left wall) showing weather
	var win_rect := Rect2(470, 74, 340, 86)
	var sky_col: Color = Color(0.58, 0.78, 0.90)
	if GameState.weather == "rainy":
		sky_col = Color(0.30, 0.40, 0.50)
	elif GameState.weather == "rush":
		sky_col = Color(0.92, 0.64, 0.42)
	draw_rect(win_rect, sky_col, true)

	# Weather animation inside window
	if GameState.weather == "rainy":
		for i in range(16):
			var rx: float = win_rect.position.x + 12.0 + float(i) * 21.0
			var ry: float = win_rect.position.y + fmod(_rain_offset + float(i) * 19.0, win_rect.size.y - 12.0)
			draw_line(Vector2(rx, ry), Vector2(rx - 4.0, ry + 12.0), Color(0.80, 0.90, 0.98, 0.75), 1.8)
	else:
		# Warm sunbeam diagonal
		var alpha: float = 0.16 + sin(_sun_phase) * 0.04
		var beam := PackedVector2Array([
			Vector2(win_rect.position.x + 30, win_rect.position.y),
			Vector2(win_rect.position.x + 120, win_rect.position.y),
			Vector2(win_rect.position.x + 50, win_rect.end.y),
			Vector2(win_rect.position.x - 10, win_rect.end.y),
		])
		draw_colored_polygon(beam, Color(1.0, 0.95, 0.75, alpha))

	# Window mullions & frame
	draw_line(Vector2(win_rect.position.x + win_rect.size.x * 0.5, win_rect.position.y), Vector2(win_rect.position.x + win_rect.size.x * 0.5, win_rect.end.y), Color(0.24, 0.16, 0.12), 4.0)
	draw_rect(win_rect, Color(0.24, 0.16, 0.12), false, 5.0)

	# Barista workspace rug behind counters
	draw_rect(Rect2(105, 196, 1070, 148), Color(0.24, 0.17, 0.13, 0.75), true)
	draw_rect(Rect2(105, 196, 1070, 148), Color(0.45, 0.33, 0.24, 0.55), false, 2.0)

	# Entrance mat (bottom-left)
	draw_rect(Rect2(80, 595, 130, 56), Color(0.52, 0.31, 0.23), true)
	draw_rect(Rect2(86, 601, 118, 44), Color(0.70, 0.48, 0.34), false, 2.0)
	draw_string(ThemeDB.fallback_font, Vector2(104, 628), "WELCOME", HORIZONTAL_ALIGNMENT_LEFT, 100, 14, Color(0.95, 0.89, 0.78))

	# Decorative potted plants (more appear as Cozy Decor is upgraded!)
	_draw_plant(Vector2(62, 225))
	_draw_plant(Vector2(1218, 225))
	if GameState.get_upgrade_level("cozy_decor") >= 1:
		_draw_plant(Vector2(62, 470))
	if GameState.get_upgrade_level("cozy_decor") >= 2:
		_draw_plant(Vector2(1218, 470))

	# Queue floor markers leading up to the register (right side)
	for i in range(GameState.get_max_queue_size()):
		var slot_pos := Vector2(960.0, 420.0 + float(i) * 58.0)
		if slot_pos.y < 650.0:
			draw_circle(slot_pos, 16.0, Color(0.95, 0.88, 0.75, 0.10))
			draw_arc(slot_pos, 16.0, 0.0, TAU, 16, Color(0.95, 0.88, 0.75, 0.22), 1.5)


func _draw_plant(pos: Vector2) -> void:
	# Terracotta pot
	draw_rect(Rect2(pos + Vector2(-14, 4), Vector2(28, 22)), Color(0.72, 0.38, 0.26), true)
	draw_rect(Rect2(pos + Vector2(-17, 0), Vector2(34, 7)), Color(0.80, 0.44, 0.30), true)
	# Leaves
	draw_circle(pos + Vector2(-9, -8), 11.0, Color(0.30, 0.54, 0.34))
	draw_circle(pos + Vector2(9, -6), 10.0, Color(0.36, 0.62, 0.38))
	draw_circle(pos + Vector2(0, -15), 12.0, Color(0.42, 0.68, 0.42))
