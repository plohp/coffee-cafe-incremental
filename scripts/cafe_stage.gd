extends Control
class_name CafeStage

signal brew_tapped(local_pos: Vector2, earned: float)

var _time: float = 0.0
var _cup_scale: float = 1.0
var _cup_wobble: float = 0.0
var _ripples: Array[Dictionary] = []
var _popups: Array[Dictionary] = []
var _steam_seeds: Array[float] = [0.0, 2.1, 4.3, 1.2]


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP


func _process(delta: float) -> void:
	_time += delta
	_cup_scale = lerpf(_cup_scale, 1.0, minf(1.0, delta * 14.0))
	_cup_wobble = lerpf(_cup_wobble, 0.0, minf(1.0, delta * 12.0))

	# Update ripples
	for i in range(_ripples.size() - 1, -1, -1):
		var r := _ripples[i]
		r["t"] = float(r["t"]) + delta * 2.4
		if float(r["t"]) >= 1.0:
			_ripples.remove_at(i)

	# Update floating coin popups
	for i in range(_popups.size() - 1, -1, -1):
		var p := _popups[i]
		p["t"] = float(p["t"]) + delta * 1.15
		p["pos"] = Vector2(p["pos"]) + Vector2(float(p["vx"]), -95.0) * delta
		if float(p["t"]) >= 1.0:
			_popups.remove_at(i)

	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	# InputEventScreenTouch handles Android multi-touch natively AND desktop mouse
	# via input_devices/pointing/emulate_touch_from_mouse=true without double-firing.
	if event is InputEventScreenTouch:
		var touch_event := event as InputEventScreenTouch
		if touch_event.pressed:
			_trigger_brew_at(touch_event.position)
			accept_event()


func _trigger_brew_at(local_pos: Vector2) -> void:
	var earned := GameState.brew_tap()
	_cup_scale = 1.12
	_cup_wobble = randf_range(-0.08, 0.08)

	_ripples.append({
		"pos": local_pos,
		"t": 0.0,
		"color": GameState.get_active_recipe().get("accent", Color(0.95, 0.78, 0.50)),
	})

	_popups.append({
		"pos": local_pos + Vector2(randf_range(-18.0, 18.0), -14.0),
		"vx": randf_range(-24.0, 24.0),
		"text": "+" + GameState.format_coins(earned),
		"t": 0.0,
	})

	brew_tapped.emit(local_pos, earned)


func _draw() -> void:
	var rect := Rect2(Vector2.ZERO, size)
	var center := Vector2(size.x * 0.5, size.y * 0.54)
	var recipe := GameState.get_active_recipe()
	var accent: Color = recipe.get("accent", Color(0.76, 0.52, 0.30))

	# Cozy cafe wall backdrop
	draw_rect(rect, Color(0.17, 0.11, 0.08, 1.0))

	# Subtle warm pendant glow behind the cup
	var glow_radius := minf(size.x, size.y) * 0.44
	var flow_boost := GameState.flow_meter * 0.18
	draw_circle(center + Vector2(0, -16), glow_radius, Color(accent.r, accent.g, accent.b, 0.14 + flow_boost))
	draw_circle(center + Vector2(0, -16), glow_radius * 0.65, Color(1.0, 0.85, 0.62, 0.10 + flow_boost * 0.6))

	# Wooden cafe counter
	var counter_y := size.y * 0.73
	draw_rect(Rect2(0.0, counter_y, size.x, size.y - counter_y), Color(0.28, 0.17, 0.11, 1.0))
	draw_rect(Rect2(0.0, counter_y, size.x, 8.0), Color(0.42, 0.27, 0.17, 1.0))

	# Steam wisps rising from the cup
	for i in range(_steam_seeds.size()):
		var phase := fmod(_time * 0.65 + _steam_seeds[i] * 0.3, 1.0)
		var x_offset := (float(i) - 1.5) * 26.0 + sin(_time * 2.5 + _steam_seeds[i]) * 10.0
		var y_start := center.y - 78.0 - phase * 76.0
		var alpha := sin(phase * PI) * (0.45 + GameState.flow_meter * 0.35)
		var radius := 8.0 + phase * 14.0
		draw_circle(Vector2(center.x + x_offset, y_start), radius, Color(1.0, 0.95, 0.88, alpha))

	# Draw coffee cup with tap squash/stretch
	draw_set_transform(center, _cup_wobble, Vector2(_cup_scale, 2.0 - _cup_scale))

	# Saucer shadow & saucer
	draw_colored_polygon(_ellipse_points(Vector2(0, 74), 98.0, 18.0, 28), Color(0.08, 0.04, 0.02, 0.45))
	draw_colored_polygon(_ellipse_points(Vector2(0, 68), 92.0, 16.0, 28), Color(0.86, 0.76, 0.64, 1.0))
	draw_colored_polygon(_ellipse_points(Vector2(0, 66), 64.0, 10.0, 24), Color(0.75, 0.63, 0.50, 1.0))

	# Cup handle
	draw_arc(Vector2(66, 8), 28.0, -PI * 0.45, PI * 0.45, 20, Color(0.95, 0.90, 0.83, 1.0), 13.0, true)

	# Cup body
	var cup_poly := PackedVector2Array([
		Vector2(-70, -44),
		Vector2(70, -44),
		Vector2(54, 52),
		Vector2(36, 66),
		Vector2(-36, 66),
		Vector2(-54, 52),
	])
	draw_colored_polygon(cup_poly, Color(0.98, 0.94, 0.88, 1.0))

	# Cup sleeve band matching active recipe color
	var sleeve_poly := PackedVector2Array([
		Vector2(-64, -8),
		Vector2(64, -8),
		Vector2(57, 30),
		Vector2(-57, 30),
	])
	draw_colored_polygon(sleeve_poly, accent)

	# Emblem circle on sleeve
	draw_circle(Vector2(0, 11), 16.0, Color(0.98, 0.94, 0.88, 0.92))
	draw_circle(Vector2(0, 11), 9.0, Color(0.28, 0.16, 0.09, 0.95))

	# Coffee rim & surface
	draw_colored_polygon(_ellipse_points(Vector2(0, -44), 70.0, 16.0, 28), Color(0.95, 0.90, 0.83, 1.0))
	draw_colored_polygon(_ellipse_points(Vector2(0, -44), 61.0, 12.0, 28), Color(0.32, 0.17, 0.09, 1.0))
	draw_colored_polygon(_ellipse_points(Vector2(0, -44), 40.0, 7.0, 24), Color(accent.r, accent.g, accent.b, 0.72))

	# Reset transform for screen-space overlays
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# Tap ripples
	for r in _ripples:
		var t: float = float(r["t"])
		var pos: Vector2 = r["pos"]
		var col: Color = r["color"]
		var rad := 16.0 + t * 88.0
		draw_arc(pos, rad, 0.0, TAU, 28, Color(col.r, col.g, col.b, (1.0 - t) * 0.85), 4.0, true)

	# Floating coin popups
	var font := ThemeDB.fallback_font
	for p in _popups:
		var t: float = float(p["t"])
		var pos: Vector2 = p["pos"]
		var txt: String = str(p["text"])
		var alpha := 1.0 - pow(t, 1.8)
		draw_string(font, pos + Vector2(2, 2), txt, HORIZONTAL_ALIGNMENT_CENTER, -1, 28, Color(0.08, 0.04, 0.02, alpha))
		draw_string(font, pos, txt, HORIZONTAL_ALIGNMENT_CENTER, -1, 28, Color(1.0, 0.89, 0.54, alpha))

	# Hint pill at bottom of counter
	var recipe_name := str(recipe.get("name", "Coffee"))
	var hint := "TAP TO BREW %s  (%s/tap)" % [recipe_name.to_upper(), GameState.format_coins(GameState.get_tap_value())]
	draw_string(font, Vector2(0, size.y - 18.0), hint, HORIZONTAL_ALIGNMENT_CENTER, size.x, 19, Color(0.95, 0.88, 0.78, 0.90))


func _ellipse_points(origin: Vector2, rx: float, ry: float, segments: int) -> PackedVector2Array:
	var pts := PackedVector2Array()
	pts.resize(segments)
	for i in range(segments):
		var a := (float(i) / float(segments)) * TAU
		pts[i] = origin + Vector2(cos(a) * rx, sin(a) * ry)
	return pts
