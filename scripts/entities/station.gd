class_name CafeStation
extends Node2D

signal action_completed(station: CafeStation)

enum StationKind { BREWER, REGISTER }

@export var kind: StationKind = StationKind.BREWER
@export var item_id: String = "drip"
@export var station_title: String = "Coffee Brewer"
@export var body_color: Color = Color(0.38, 0.25, 0.19)
@export var accent_color: Color = Color(0.86, 0.62, 0.36)
@export var box_size: Vector2 = Vector2(128, 92)

var progress: float = 0.0
var is_hovered: bool = false
var input_blocked: bool = false
var has_customer_waiting: bool = false

var _active_touches: Dictionary = {} # touch_index -> Vector2 (screen pos)
var _is_touch_device: bool = false
var _pulse_time: float = 0.0
var _steam_phase: float = 0.0
var _bounce_scale: float = 1.0


func _ready() -> void:
	_is_touch_device = DisplayServer.is_touchscreen_available()
	queue_redraw()


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var st: InputEventScreenTouch = event
		if st.pressed:
			_active_touches[st.index] = st.position
		else:
			_active_touches.erase(st.index)
	elif event is InputEventScreenDrag:
		var sd: InputEventScreenDrag = event
		_active_touches[sd.index] = sd.position


func _process(delta: float) -> void:
	if not visible:
		return

	var hit_rect := Rect2(-box_size * 0.5, box_size)
	if input_blocked:
		is_hovered = false
	else:
		var hover_hit: bool = (not _is_touch_device) and hit_rect.has_point(get_local_mouse_position())
		var touch_hit: bool = false
		if not _active_touches.is_empty():
			var xform_inv: Transform2D = get_global_transform_with_canvas().affine_inverse()
			for screen_pos in _active_touches.values():
				var local_pt: Vector2 = xform_inv * (screen_pos as Vector2)
				if hit_rect.has_point(local_pt):
					touch_hit = true
					break
		is_hovered = hover_hit or touch_hit

	var is_working: bool = false
	var speed_rate: float = 0.0

	if kind == StationKind.BREWER:
		if GameState.is_item_unlocked(item_id) and GameState.can_add_stock():
			var item: MenuItemData = GameState.menu_items[item_id]
			var base_rate: float = GameState.get_brew_speed_mult() / maxf(0.25, item.brew_time)
			var active_factor: float = GameState.get_auto_barista_rate()
			if is_hovered:
				active_factor += GameState.get_hover_power()
			speed_rate = base_rate * active_factor
			is_working = speed_rate > 0.0
	else:
		if has_customer_waiting:
			var base_reg_rate: float = GameState.get_register_speed_mult() / 1.85
			var active_factor: float = GameState.get_auto_cashier_rate()
			if is_hovered:
				active_factor += GameState.get_hover_power()
			speed_rate = base_reg_rate * active_factor
			is_working = speed_rate > 0.0
		else:
			progress = maxf(0.0, progress - delta * 2.5)

	if is_working:
		progress += speed_rate * delta
		_steam_phase += delta * (4.0 if is_hovered else 2.2)
		if progress >= 1.0:
			progress -= 1.0
			_on_cycle_complete()
	else:
		_steam_phase += delta * 0.6

	_pulse_time += delta * 5.0
	_bounce_scale = lerpf(_bounce_scale, 1.0, clampf(delta * 10.0, 0.0, 1.0))
	scale = Vector2(_bounce_scale, _bounce_scale)
	queue_redraw()


func _on_cycle_complete() -> void:
	_bounce_scale = 1.12
	if kind == StationKind.BREWER:
		if GameState.add_stock(item_id, 1):
			action_completed.emit(self)
	else:
		action_completed.emit(self)


func _draw() -> void:
	var half: Vector2 = box_size * 0.5
	var rect := Rect2(-half, box_size)

	# Drop shadow
	draw_rect(Rect2(-half + Vector2(5, 7), box_size), Color(0.08, 0.05, 0.04, 0.45), true)

	# Hover glow outline
	if is_hovered:
		var glow_pad: float = 4.0 + sin(_pulse_time) * 1.5
		var glow_rect := Rect2(-half - Vector2(glow_pad, glow_pad), box_size + Vector2(glow_pad * 2.0, glow_pad * 2.0))
		draw_rect(glow_rect, Color(1.0, 0.88, 0.52, 0.85), false, 3.0)

	# Main counter/machine body
	draw_rect(rect, body_color, true)
	draw_rect(rect, Color(0.95, 0.88, 0.78, 0.85) if is_hovered else Color(0.20, 0.13, 0.10), false, 2.5)

	# Top trim
	draw_rect(Rect2(-half, Vector2(box_size.x, 18.0)), accent_color, true)

	# Station-specific pixel icon
	if kind == StationKind.BREWER:
		_draw_brewer_icon()
	else:
		_draw_register_icon()

	# Progress bar at bottom
	var bar_margin: float = 12.0
	var bar_w: float = box_size.x - bar_margin * 2.0
	var bar_h: float = 10.0
	var bar_pos := Vector2(-half.x + bar_margin, half.y - 18.0)
	draw_rect(Rect2(bar_pos, Vector2(bar_w, bar_h)), Color(0.12, 0.09, 0.08), true)
	var fill_color: Color = Color(0.98, 0.82, 0.38) if is_hovered else Color(0.55, 0.80, 0.52)
	draw_rect(Rect2(bar_pos + Vector2(1, 1), Vector2((bar_w - 2.0) * clampf(progress, 0.0, 1.0), bar_h - 2.0)), fill_color, true)

	# Station label
	var font: Font = ThemeDB.fallback_font
	var font_size: int = 13
	var text_pos := Vector2(-half.x + 8.0, -half.y + 13.5)
	draw_string(font, text_pos, station_title, HORIZONTAL_ALIGNMENT_LEFT, box_size.x - 16.0, font_size, Color(0.14, 0.09, 0.07))

	# Status badge
	var status_text: String = ""
	var status_col: Color = Color(0.95, 0.90, 0.82)
	if kind == StationKind.BREWER:
		if not GameState.can_add_stock():
			status_text = "COUNTER FULL"
			status_col = Color(0.96, 0.52, 0.42)
		elif is_hovered:
			status_text = "BOOSTING!"
			status_col = Color(1.0, 0.88, 0.48)
		elif GameState.get_auto_barista_rate() > 0.0:
			status_text = "AUTO"
			status_col = Color(0.68, 0.90, 0.65)
		else:
			status_text = "HOLD TO BREW" if _is_touch_device else "HOVER TO BREW"
	else:
		if has_customer_waiting:
			var idle_prompt: String = "HOLD TO SERVE" if _is_touch_device else "HOVER TO SERVE"
			status_text = "SERVING!" if is_hovered else ("AUTO" if GameState.get_auto_cashier_rate() > 0.0 else idle_prompt)
			status_col = Color(1.0, 0.88, 0.48) if is_hovered else Color(0.95, 0.90, 0.82)
		else:
			status_text = "READY"
			status_col = Color(0.72, 0.66, 0.60)

	draw_string(font, Vector2(-half.x + 8.0, half.y - 23.0), status_text, HORIZONTAL_ALIGNMENT_LEFT, box_size.x - 16.0, 11, status_col)


func _draw_brewer_icon() -> void:
	# Cute coffee carafe / espresso head
	var item: MenuItemData = GameState.menu_items.get(item_id)
	var liquid_col: Color = item.cup_color if item != null else Color(0.4, 0.25, 0.15)
	draw_rect(Rect2(Vector2(-18, -14), Vector2(36, 26)), Color(0.22, 0.18, 0.17), true)
	draw_rect(Rect2(Vector2(-12, -4), Vector2(24, 14)), liquid_col, true)
	draw_rect(Rect2(Vector2(-12, -10), Vector2(24, 5)), Color(0.85, 0.82, 0.78), true)

	# Steam wisps when active
	if progress > 0.02:
		for i in range(3):
			var offset_x: float = -10.0 + float(i) * 10.0
			var lift: float = fmod(_steam_phase + float(i) * 0.7, 1.0)
			var y: float = -16.0 - lift * 16.0
			var alpha: float = (1.0 - lift) * 0.65
			draw_circle(Vector2(offset_x + sin(_steam_phase * 2.0 + float(i)) * 2.5, y), 3.0, Color(1.0, 0.98, 0.94, alpha))


func _draw_register_icon() -> void:
	# Cash register screen + keys
	draw_rect(Rect2(Vector2(-22, -14), Vector2(44, 24)), Color(0.24, 0.28, 0.30), true)
	draw_rect(Rect2(Vector2(-16, -10), Vector2(32, 9)), Color(0.54, 0.86, 0.62) if has_customer_waiting else Color(0.32, 0.44, 0.38), true)
	for i in range(4):
		draw_rect(Rect2(Vector2(-15.0 + float(i) * 8.0, 3.0), Vector2(5, 4)), Color(0.86, 0.82, 0.75), true)
