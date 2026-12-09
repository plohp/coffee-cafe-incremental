class_name CafeCustomer
extends Node2D

signal reached_pickup(customer: CafeCustomer)
signal entered_queue(customer: CafeCustomer)
signal exited_cafe(customer: CafeCustomer)

enum State { WALK_TO_PICKUP, WAIT_FOR_DRINK, WALK_TO_QUEUE, IN_QUEUE, LEAVING }

var state: State = State.WALK_TO_PICKUP
var desired_item_id: String = "drip"
var is_critic: bool = false
var has_drink: bool = false
var move_speed: float = 155.0

var target_pos: Vector2 = Vector2.ZERO
var exit_pos: Vector2 = Vector2.ZERO

var _shirt_color: Color = Color(0.4, 0.55, 0.72)
var _hair_color: Color = Color(0.24, 0.17, 0.12)
var _bob_phase: float = 0.0


func setup(item_id: String, critic: bool, pickup_spot: Vector2, door_spot: Vector2) -> void:
	desired_item_id = item_id
	is_critic = critic
	target_pos = pickup_spot
	exit_pos = door_spot
	move_speed = 170.0 if critic else randf_range(135.0, 165.0)

	if is_critic:
		_shirt_color = Color(0.58, 0.26, 0.52)
		_hair_color = Color(0.18, 0.15, 0.22)
	else:
		var palette: Array[Color] = [
			Color(0.36, 0.55, 0.70),
			Color(0.75, 0.44, 0.36),
			Color(0.44, 0.64, 0.48),
			Color(0.76, 0.62, 0.34),
			Color(0.54, 0.46, 0.68),
		]
		_shirt_color = palette[randi() % palette.size()]
		var hairs: Array[Color] = [
			Color(0.22, 0.15, 0.11),
			Color(0.45, 0.30, 0.16),
			Color(0.15, 0.14, 0.16),
			Color(0.68, 0.50, 0.24),
		]
		_hair_color = hairs[randi() % hairs.size()]


func _process(delta: float) -> void:
	var moving: bool = false
	match state:
		State.WALK_TO_PICKUP:
			moving = _move_toward_target(delta)
			if not moving:
				state = State.WAIT_FOR_DRINK
				reached_pickup.emit(self)
		State.WAIT_FOR_DRINK:
			# Try to grab desired drink from the pickup counter
			if GameState.take_stock(desired_item_id):
				has_drink = true
				state = State.WALK_TO_QUEUE
				entered_queue.emit(self)
		State.WALK_TO_QUEUE:
			moving = _move_toward_target(delta)
			if not moving:
				state = State.IN_QUEUE
		State.IN_QUEUE:
			moving = _move_toward_target(delta)
		State.LEAVING:
			moving = _move_toward_target(delta)
			if not moving:
				exited_cafe.emit(self)
				queue_free()
				return

	if moving:
		_bob_phase += delta * 12.0
	else:
		_bob_phase = lerpf(_bob_phase, 0.0, clampf(delta * 8.0, 0.0, 1.0))

	queue_redraw()


func assign_queue_slot(slot_pos: Vector2) -> void:
	target_pos = slot_pos
	if state != State.IN_QUEUE:
		state = State.WALK_TO_QUEUE


func finish_and_leave() -> void:
	state = State.LEAVING
	target_pos = exit_pos


func _move_toward_target(delta: float) -> bool:
	var dist: float = position.distance_to(target_pos)
	if dist <= 4.0:
		position = target_pos
		return false
	position = position.move_toward(target_pos, move_speed * delta)
	return true


func _draw() -> void:
	var bob_y: float = absf(sin(_bob_phase)) * -5.0

	# Shadow
	draw_circle(Vector2(0, 18), 13.0, Color(0.08, 0.05, 0.04, 0.35))

	# Body
	draw_rect(Rect2(Vector2(-12, -4 + bob_y), Vector2(24, 22)), _shirt_color, true)
	draw_rect(Rect2(Vector2(-12, -4 + bob_y), Vector2(24, 22)), Color(0.15, 0.10, 0.08), false, 2.0)

	# Head
	draw_circle(Vector2(0, -14 + bob_y), 11.0, Color(0.95, 0.80, 0.67))
	draw_arc(Vector2(0, -14 + bob_y), 11.0, 0.0, TAU, 20, Color(0.15, 0.10, 0.08), 1.8)

	# Hair / Critic beret
	if is_critic:
		draw_rect(Rect2(Vector2(-12, -28 + bob_y), Vector2(24, 7)), Color(0.88, 0.72, 0.24), true)
		draw_circle(Vector2(0, -29 + bob_y), 3.0, Color(0.98, 0.86, 0.38))
	else:
		draw_rect(Rect2(Vector2(-10, -25 + bob_y), Vector2(20, 7)), _hair_color, true)

	# Eyes
	draw_circle(Vector2(-4, -14 + bob_y), 1.6, Color(0.12, 0.09, 0.08))
	draw_circle(Vector2(4, -14 + bob_y), 1.6, Color(0.12, 0.09, 0.08))

	var item: MenuItemData = GameState.menu_items.get(desired_item_id)
	if item == null:
		return

	# If holding drink, draw cup in hand
	if has_drink:
		draw_rect(Rect2(Vector2(10, 0 + bob_y), Vector2(9, 11)), item.cup_color, true)
		draw_rect(Rect2(Vector2(9, -2 + bob_y), Vector2(11, 3)), item.accent_color, true)
	elif state != State.LEAVING:
		# Speech bubble showing desired drink
		var bubble_pos := Vector2(-14, -56 + bob_y)
		draw_rect(Rect2(bubble_pos, Vector2(28, 22)), Color(0.98, 0.96, 0.92, 0.95), true)
		draw_rect(Rect2(bubble_pos, Vector2(28, 22)), Color(0.25, 0.18, 0.14), false, 1.5)
		draw_rect(Rect2(bubble_pos + Vector2(8, 5), Vector2(12, 12)), item.cup_color, true)
		draw_rect(Rect2(bubble_pos + Vector2(7, 3), Vector2(14, 3)), item.accent_color, true)
